import 'package:begzar/modules/scratchpad/domain/chain_rules.dart';
import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_option.dart';
import 'package:begzar/modules/scratchpad/presentation/controllers/scratchpad_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:begzar/core/data/local/secure_storage/flutter_secure_storage_provider.dart';

import '../../support/memory_keyed_storage.dart';

ChainHop _hop(SourceKind kind, [Map<OptionKey, Object> values = const {}]) =>
    ChainHop(id: kind.name, kind: kind, values: values);

ScratchpadChain _chain(List<ChainHop> hops) =>
    ScratchpadChain(id: 'c', hops: hops);

void main() {
  group('chainIssues', () {
    test('should call a chain with no hops empty', () {
      expect(chainIssues(_chain([])), [ChainIssue.empty]);
    });

    test('should accept a free server exiting through WARP', () {
      final chain = _chain([
        _hop(SourceKind.begzarFree),
        _hop(SourceKind.warp),
      ]);
      expect(chainIssues(chain), isEmpty);
    });

    test('should let WARP and MASQUE go anywhere, inside each other too', () {
      final chain = _chain([
        _hop(SourceKind.warp),
        _hop(SourceKind.begzarFree),
        _hop(SourceKind.masque),
        _hop(SourceKind.warp),
      ]);
      expect(chainIssues(chain), isEmpty);
    });

    test('should refuse more tunnels than the device can run', () {
      final chain = _chain([
        _hop(SourceKind.warp),
        _hop(SourceKind.masque),
        _hop(SourceKind.warp),
      ]);
      expect(chainIssues(chain, limits: ChainLimits.apple), [
        ChainIssue.tooManyTunnels,
      ]);
      expect(chainIssues(chain), isEmpty);
    });

    test('should ask for the keys of a custom WARP profile', () {
      final hop = _hop(SourceKind.warp, {
        OptionKey.profile: OptionChoice.custom,
      });
      expect(missingFields(hop), [
        OptionKey.privateKey,
        OptionKey.peerPublicKey,
        OptionKey.localAddressV4,
      ]);
      expect(chainIssues(_chain([hop])), [ChainIssue.incompleteHop]);
    });

    test('should ask for a location only once the pick is a location', () {
      final fastest = _hop(SourceKind.begzarPremium);
      final atLocation = fastest.withValue(
        OptionKey.serverPick,
        OptionChoice.location,
      );
      expect(missingFields(fastest), isEmpty);
      expect(missingFields(atLocation), [OptionKey.location]);
      expect(
        missingFields(
          atLocation.withValue(
            OptionKey.location,
            const ServerLocation(id: '7', name: 'Germany', flagCode: 'de'),
          ),
        ),
        isEmpty,
      );
    });

    test('should ask for an endpoint only once it is set by hand', () {
      final scanned = _hop(SourceKind.masque);
      final manual = scanned.withValue(
        OptionKey.endpointMode,
        OptionChoice.manual,
      );
      expect(missingFields(scanned), isEmpty);
      expect(missingFields(manual), [OptionKey.endpoint]);
      expect(
        missingFields(manual.withValue(OptionKey.endpoint, '1.2.3.4:443')),
        isEmpty,
      );
    });
  });

  test('should leave the MTU to the engine until one is typed', () {
    final hop = _hop(SourceKind.warp);
    expect(hop.valueOf(OptionKey.mtu), isNull);
    final typed = hop.withValue(OptionKey.mtu, 1400);
    expect(typed.valueOf(OptionKey.mtu), 1400);
    expect(typed.withValue(OptionKey.mtu, null).valueOf(OptionKey.mtu), isNull);
  });

  group('addHopRefusal', () {
    test('should take any hop after a tunnel', () {
      final chain = _chain([_hop(SourceKind.masque)]);
      expect(addHopRefusal(chain, SourceKind.begzarFree), isNull);
      expect(addHopRefusal(chain, SourceKind.warp), isNull);
    });

    test('should refuse a tunnel past the device limit, not a server', () {
      final chain = _chain([_hop(SourceKind.warp), _hop(SourceKind.masque)]);
      expect(
        addHopRefusal(chain, SourceKind.warp, limits: ChainLimits.apple),
        AddHopRefusal.tooManyTunnels,
      );
      expect(
        addHopRefusal(chain, SourceKind.begzarFree, limits: ChainLimits.apple),
        isNull,
      );
    });

    test('should refuse a hop past the limit', () {
      final chain = _chain([
        for (var i = 0; i < maxChainHops; i++) _hop(SourceKind.begzarFree),
      ]);
      expect(addHopRefusal(chain, SourceKind.warp), AddHopRefusal.chainFull);
    });
  });

  test('runnableChains should skip chains that are off or cannot run', () {
    final ready = _chain([_hop(SourceKind.warp)]);
    final off = ScratchpadChain(id: 'off', hops: ready.hops, enabled: false);
    final empty = const ScratchpadChain(id: 'empty');
    final profile = ScratchpadProfile(chains: [off, empty, ready]);
    expect(runnableChains(profile), [ready]);
  });

  group('ScratchpadNotifier', () {
    test('should move a chain to where it was dropped', () {
      final container = ProviderContainer(
        overrides: [
          flutterSecureStorageProvider.overrideWithValue(MemoryKeyedStorage()),
        ],
      );
      addTearDown(container.dispose);
      final notifier = container.read(scratchpadProvider.notifier);
      final third = notifier.startChain();
      notifier.addHop(third, SourceKind.warp);
      expect(notifier.confirmChain(third), isTrue);
      final before = container.read(scratchpadProvider).chains;
      notifier.reorderChains(2, 0);
      final after = container.read(scratchpadProvider).chains;
      expect(after.first.id, third);
      expect(after.skip(1).map((c) => c.id), before.take(2).map((c) => c.id));
    });

    test('should keep what was changed across a restart', () async {
      final storage = MemoryKeyedStorage();
      ProviderContainer open() {
        final c = ProviderContainer(
          overrides: [flutterSecureStorageProvider.overrideWithValue(storage)],
        );
        addTearDown(c.dispose);
        return c;
      }

      final first = open();
      await first.read(scratchpadProvider.notifier).ensureLoaded();
      first.read(scratchpadProvider.notifier).setEnabled(true);
      final notifier = first.read(scratchpadProvider.notifier);
      final id = notifier.startChain();
      notifier.addHop(id, SourceKind.warp);
      notifier.confirmChain(id);
      await Future<void>.delayed(
        ScratchpadNotifier.saveDelay + const Duration(milliseconds: 50),
      );

      final second = open();
      await second.read(scratchpadProvider.notifier).ensureLoaded();
      final profile = second.read(scratchpadProvider);
      expect(profile.enabled, isTrue);
      expect(profile.chains.last.id, id);
    });

    group('a new chain', () {
      ProviderContainer open([MemoryKeyedStorage? storage]) {
        final c = ProviderContainer(
          overrides: [
            flutterSecureStorageProvider.overrideWithValue(
              storage ?? MemoryKeyedStorage(),
            ),
          ],
        );
        addTearDown(c.dispose);
        return c;
      }

      test('should stay out of the list until it is confirmed', () {
        final container = open();
        final notifier = container.read(scratchpadProvider.notifier);
        final before = container.read(scratchpadProvider).chains;
        final id = notifier.startChain();
        notifier.addHop(id, SourceKind.warp);
        notifier.renameChain(id, 'Mine');

        expect(container.read(scratchpadProvider).chains, before);
        expect(notifier.chain(id)?.name, 'Mine');
        expect(notifier.chain(id)?.hops.single.kind, SourceKind.warp);

        expect(notifier.confirmChain(id), isTrue);
        final chains = container.read(scratchpadProvider).chains;
        expect(chains.length, before.length + 1);
        expect(chains.last.id, id);
        expect(chains.last.name, 'Mine');
        expect(container.read(scratchpadProvider).draft, isNull);
      });

      test('should not be confirmed while it has no hop', () {
        final container = open();
        final notifier = container.read(scratchpadProvider.notifier);
        final before = container.read(scratchpadProvider).chains;
        final id = notifier.startChain();

        expect(notifier.confirmChain(id), isFalse);
        expect(container.read(scratchpadProvider).chains, before);
        expect(notifier.isDraft(id), isTrue);
      });

      test('should leave nothing behind when it is discarded', () async {
        final storage = MemoryKeyedStorage();
        final first = open(storage);
        final notifier = first.read(scratchpadProvider.notifier);
        await notifier.ensureLoaded();
        final before = first.read(scratchpadProvider).chains.length;
        final id = notifier.startChain();
        notifier.addHop(id, SourceKind.warp);
        notifier.discardChain(id);

        expect(first.read(scratchpadProvider).draft, isNull);
        expect(notifier.chain(id), isNull);
        expect(first.read(scratchpadProvider).chains.length, before);
        await Future<void>.delayed(
          ScratchpadNotifier.saveDelay + const Duration(milliseconds: 50),
        );

        final second = open(storage);
        await second.read(scratchpadProvider.notifier).ensureLoaded();
        expect(
          second.read(scratchpadProvider).chains.map((c) => c.id),
          isNot(contains(id)),
        );
      });

      test('should not be stored before it is confirmed', () async {
        final storage = MemoryKeyedStorage();
        final first = open(storage);
        final notifier = first.read(scratchpadProvider.notifier);
        await notifier.ensureLoaded();
        // Something stored, so a restart reads the profile back.
        notifier.setEnabled(false);
        final id = notifier.startChain();
        notifier.addHop(id, SourceKind.warp);
        await Future<void>.delayed(
          ScratchpadNotifier.saveDelay + const Duration(milliseconds: 50),
        );

        final second = open(storage);
        await second.read(scratchpadProvider.notifier).ensureLoaded();
        final profile = second.read(scratchpadProvider);
        expect(profile.draft, isNull);
        expect(profile.chains.map((c) => c.id), isNot(contains(id)));
      });
    });

    test('should give a removed chain back in its place', () {
      final container = ProviderContainer(
        overrides: [
          flutterSecureStorageProvider.overrideWithValue(MemoryKeyedStorage()),
        ],
      );
      addTearDown(container.dispose);
      final notifier = container.read(scratchpadProvider.notifier);
      final first = container.read(scratchpadProvider).chains.first;
      final removed = notifier.removeChain(first.id)!;
      notifier.restoreChain(removed.$1, removed.$2);
      expect(container.read(scratchpadProvider).chains.first.id, first.id);
    });
  });

  // Scratchpad on with nothing to run can only fail a connect, so the last
  // chain that can run is kept while it is on.
  group('keeping a chain to run', () {
    ScratchpadNotifier notifierWith(ProviderContainer c) =>
        c.read(scratchpadProvider.notifier);

    ProviderContainer container() {
      final c = ProviderContainer(
        overrides: [
          flutterSecureStorageProvider.overrideWithValue(MemoryKeyedStorage()),
        ],
      );
      addTearDown(c.dispose);
      return c;
    }

    test('refuses turning off, deleting or emptying the last one', () {
      final c = container();
      final notifier = notifierWith(c);
      final [first, second] = c.read(scratchpadProvider).chains;
      expect(notifier.setEnabled(true), isTrue);

      expect(notifier.setChainEnabled(first.id, false), isTrue);
      // The second is the only one left to run now.
      expect(notifier.setChainEnabled(second.id, false), isFalse);
      expect(notifier.removeChain(second.id), isNull);
      expect(notifier.removeHop(second.id, second.hops.single.id), isFalse);
      expect(runnableChains(c.read(scratchpadProvider)), hasLength(1));
    });

    test('refuses switching on with no chain to run', () {
      final c = container();
      final notifier = notifierWith(c);
      expect(notifier.setEnabled(false), isTrue);
      for (final chain in c.read(scratchpadProvider).chains) {
        notifier.setChainEnabled(chain.id, false);
      }
      expect(notifier.setEnabled(true), isFalse);
      expect(c.read(scratchpadProvider).enabled, isFalse);
    });

    test('refuses nothing while Scratchpad is off', () {
      final c = container();
      final notifier = notifierWith(c);
      expect(notifier.setEnabled(false), isTrue);
      for (final chain in [...c.read(scratchpadProvider).chains]) {
        expect(notifier.removeChain(chain.id), isNotNull);
      }
    });

    test('a profile that already had none is not held to it', () {
      const before = ScratchpadProfile(
        enabled: true,
        chains: [ScratchpadChain(id: 'empty')],
      );
      expect(keepsRunnableChain(before, before.copyWith(chains: [])), isTrue);
    });
  });
}
