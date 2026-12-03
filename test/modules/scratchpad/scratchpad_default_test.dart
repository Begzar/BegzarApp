import 'dart:convert';

import 'package:begzar/core/data/local/secure_storage/flutter_secure_storage_provider.dart';
import 'package:begzar/modules/premium/di/premium_providers.dart';
import 'package:begzar/modules/premium/domain/entities/premium_session.dart';
import 'package:begzar/modules/premium/domain/premium_account.dart';
import 'package:begzar/modules/premium/presentation/controllers/premium_notifier.dart';
import 'package:begzar/modules/scratchpad/data/dtos/scratchpad_profile_dto.dart';
import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_option.dart';
import 'package:begzar/modules/scratchpad/presentation/controllers/scratchpad_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/memory_keyed_storage.dart';
import '../premium/premium_test_doubles.dart';

PremiumSession _subscriber() => PremiumSession(
  accessKey: 'access-key',
  account: PremiumAccount(
    username: 'user',
    expireDate: DateTime.now().add(const Duration(days: 30)).toIso8601String(),
    statusLabel: 'true',
  ),
);

/// Scratchpad's default: on with MASQUE over HTTP/2, then Begzar Free, for an
/// account with no subscription; off for a subscriber; and only until the
/// user changes something.
void main() {
  Future<ProviderContainer> start({
    PremiumSession? session,
    MemoryKeyedStorage? storage,
  }) async {
    final repository = FakePremiumRepository(session: session);
    final container = ProviderContainer(
      overrides: [
        flutterSecureStorageProvider.overrideWithValue(
          storage ?? MemoryKeyedStorage(),
        ),
        premiumRepositoryProvider.overrideWithValue(repository),
      ],
    );
    addTearDown(container.dispose);
    await container.read(scratchpadProvider.notifier).ensureLoaded();
    return container;
  }

  test('no subscription: on, MASQUE over HTTP/2 then Begzar Free', () async {
    final container = await start();
    final profile = container.read(scratchpadProvider);

    expect(profile.enabled, isTrue);
    expect(profile.chains, hasLength(2));
    final masque = profile.chains[0].hops.single;
    expect(masque.kind, SourceKind.masque);
    expect(masque.choiceOf(OptionKey.transport), OptionChoice.http2);
    expect(profile.chains[1].hops.single.kind, SourceKind.begzarFree);
  });

  test('a subscriber starts with it off', () async {
    final container = await start(session: _subscriber());
    expect(container.read(premiumProvider).isEntitled, isTrue);
    expect(container.read(scratchpadProvider).enabled, isFalse);
  });

  test('the default follows a sign-out', () async {
    final container = await start(session: _subscriber());
    await container.read(premiumProvider.notifier).logout();
    expect(container.read(scratchpadProvider).enabled, isTrue);
  });

  test("the user's own choice outlasts the account changing", () async {
    final container = await start();
    expect(
      container.read(scratchpadProvider.notifier).setEnabled(false),
      isTrue,
    );
    expect(container.read(scratchpadProvider).enabled, isFalse);

    await container.read(premiumProvider.notifier).logout();
    expect(container.read(scratchpadProvider).enabled, isFalse);
  });

  test('a stored profile is kept, whatever the account', () async {
    final storage = MemoryKeyedStorage({
      'scratchpad_profile': jsonEncode(
        ScratchpadProfileDto.toJson(const ScratchpadProfile(enabled: true)),
      ),
    });
    final container = await start(session: _subscriber(), storage: storage);
    expect(container.read(scratchpadProvider).enabled, isTrue);
    expect(container.read(scratchpadProvider).chains, isEmpty);
  });
}
