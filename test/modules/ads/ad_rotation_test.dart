import 'package:begzar/modules/ads/data/repositories/ad_rotation_repository.dart';
import 'package:begzar/modules/ads/domain/ad_rotation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/memory_keyed_storage.dart';

/// Each moment takes its own turns, and a restart does not start them over.
void main() {
  Future<List<AdTurn>> turns(
    AdRotationRepository rotation,
    AdMoment moment,
    int count,
  ) async => [for (var i = 0; i < count; i++) await rotation.next(moment)];

  test('each moment alternates on a count of its own', () async {
    final rotation = AdRotationRepository(storage: MemoryKeyedStorage());
    expect(await turns(rotation, AdMoment.launch, 3), [
      AdTurn.ad,
      AdTurn.nothing,
      AdTurn.ad,
    ]);
    expect(await turns(rotation, AdMoment.connect, 4), [
      AdTurn.ad,
      AdTurn.upsell,
      AdTurn.ad,
      AdTurn.upsell,
    ]);
    expect(await turns(rotation, AdMoment.failedConnect, 4), [
      AdTurn.nothing,
      AdTurn.upsell,
      AdTurn.nothing,
      AdTurn.upsell,
    ]);
  });

  test('a restart carries on where the last run stopped', () async {
    final storage = MemoryKeyedStorage();
    await AdRotationRepository(storage: storage).next(AdMoment.connect);
    expect(
      await AdRotationRepository(storage: storage).next(AdMoment.connect),
      AdTurn.upsell,
    );
  });

  test('two at once take two turns', () async {
    final rotation = AdRotationRepository(storage: MemoryKeyedStorage());
    expect(
      await Future.wait([
        rotation.next(AdMoment.connect),
        rotation.next(AdMoment.connect),
      ]),
      [AdTurn.ad, AdTurn.upsell],
    );
  });

  test('a store that will not answer still alternates', () async {
    final rotation = AdRotationRepository(storage: FailingKeyedStorage());
    expect(await turns(rotation, AdMoment.launch, 3), [
      AdTurn.ad,
      AdTurn.nothing,
      AdTurn.ad,
    ]);
  });
}
