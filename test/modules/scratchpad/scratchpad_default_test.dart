import 'dart:convert';

import 'package:begzar/core/data/local/secure_storage/flutter_secure_storage_provider.dart';
import 'package:begzar/modules/premium/di/premium_providers.dart';
import 'package:begzar/modules/premium/domain/entities/premium_session.dart';
import 'package:begzar/modules/premium/domain/premium_account.dart';
import 'package:begzar/modules/premium/presentation/controllers/premium_notifier.dart';
import 'package:begzar/modules/scratchpad/data/dtos/scratchpad_profile_dto.dart';
import 'package:begzar/modules/scratchpad/domain/chain_rules.dart';
import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_option.dart';
import 'package:begzar/modules/scratchpad/presentation/controllers/scratchpad_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fpdart/fpdart.dart' show right;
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

/// Scratchpad's default: on with MASQUE and a conn swap, then Begzar Free, for an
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

  test(
    'no subscription: on, MASQUE with a conn swap then Begzar Free',
    () async {
      final container = await start();
      final profile = container.read(scratchpadProvider);

      expect(profile.enabled, isTrue);
      expect(profile.chains, hasLength(2));
      final masque = profile.chains[0].hops.single;
      expect(masque.kind, SourceKind.masque);
      expect(masque.choiceOf(OptionKey.transport), OptionChoice.http3);
      expect(usesConnSwap(profile.chains[0]), isTrue);
      expect(profile.chains[1].hops.single.kind, SourceKind.begzarFree);
    },
  );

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

  // Past the default, a sign-in and a sign-out still decide it: whatever
  // the user chose, a subscriber connects to the servers they pay for, and
  // without the subscription Scratchpad is how the app connects.
  group('signing in and out', () {
    Future<void> settle() =>
        Future<void>.delayed(const Duration(milliseconds: 10));

    Future<ProviderContainer> startWith({
      PremiumSession? session,
      PremiumSession? signsInAs,
      required bool enabled,
      MemoryKeyedStorage? storage,
    }) async {
      final repository = FakePremiumRepository(
        session: session,
        signInResult: signsInAs == null ? null : right(signsInAs),
      );
      final container = ProviderContainer(
        overrides: [
          flutterSecureStorageProvider.overrideWithValue(
            storage ?? MemoryKeyedStorage(),
          ),
          premiumRepositoryProvider.overrideWithValue(repository),
        ],
      );
      addTearDown(container.dispose);
      final notifier = container.read(scratchpadProvider.notifier);
      await notifier.ensureLoaded();
      expect(notifier.setEnabled(enabled), isTrue);
      return container;
    }

    test('a sign-in with a subscription switches it off', () async {
      final container = await startWith(
        signsInAs: _subscriber(),
        enabled: true,
      );

      await container.read(premiumProvider.notifier).login('user', 'pass');
      await settle();

      expect(container.read(premiumProvider).isEntitled, isTrue);
      expect(container.read(scratchpadProvider).enabled, isFalse);
    });

    test('a sign-in without a subscription leaves it as it was', () async {
      final lapsed = PremiumSession(
        accessKey: 'access-key',
        account: PremiumAccount(
          username: 'user',
          expireDate: DateTime.now()
              .subtract(const Duration(days: 1))
              .toIso8601String(),
          statusLabel: 'true',
        ),
      );
      final container = await startWith(signsInAs: lapsed, enabled: true);

      await container.read(premiumProvider.notifier).login('user', 'pass');
      await settle();

      expect(container.read(premiumProvider).isLoggedIn, isTrue);
      expect(container.read(premiumProvider).isEntitled, isFalse);
      expect(container.read(scratchpadProvider).enabled, isTrue);
    });

    test('a sign-out switches it on', () async {
      final container = await startWith(session: _subscriber(), enabled: false);

      await container.read(premiumProvider.notifier).logout();
      await settle();

      expect(container.read(scratchpadProvider).enabled, isTrue);
    });

    test('a sign-out leaves it off when no chain could run', () async {
      final container = await startWith(session: _subscriber(), enabled: false);
      final notifier = container.read(scratchpadProvider.notifier);
      for (final chain in [...container.read(scratchpadProvider).chains]) {
        notifier.removeChain(chain.id);
      }

      await container.read(premiumProvider.notifier).logout();
      await settle();

      expect(container.read(scratchpadProvider).enabled, isFalse);
    });

    test('the switch a sign-in made is kept across a restart', () async {
      final storage = MemoryKeyedStorage();
      final first = await startWith(
        signsInAs: _subscriber(),
        enabled: true,
        storage: storage,
      );
      await first.read(premiumProvider.notifier).login('user', 'pass');
      await Future<void>.delayed(
        ScratchpadNotifier.saveDelay + const Duration(milliseconds: 50),
      );

      final second = await start(session: _subscriber(), storage: storage);
      expect(second.read(scratchpadProvider).enabled, isFalse);
    });

    // The stored session landing at launch is not a sign-in: a subscriber
    // who switched it on keeps it on.
    test('a launch with a stored subscription changes nothing', () async {
      final storage = MemoryKeyedStorage({
        'scratchpad_profile': jsonEncode(
          ScratchpadProfileDto.toJson(
            const ScratchpadProfile(
              enabled: true,
              chains: [
                ScratchpadChain(
                  id: 'c',
                  hops: [ChainHop(id: 'h', kind: SourceKind.warp)],
                ),
              ],
            ),
          ),
        ),
      });
      final container = await start(session: _subscriber(), storage: storage);
      await settle();

      expect(container.read(premiumProvider).isEntitled, isTrue);
      expect(container.read(scratchpadProvider).enabled, isTrue);
    });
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
