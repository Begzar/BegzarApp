import 'dart:async';

import 'package:begzar/modules/premium/presentation/controllers/premium_notifier.dart';
import 'package:begzar/modules/scratchpad/data/repositories/scratchpad_repository.dart';
import 'package:begzar/modules/scratchpad/di/scratchpad_providers.dart';
import 'package:begzar/modules/scratchpad/domain/chain_rules.dart';
import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_option.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The Scratchpad profile: what the screens edit and what a connect reads.
///
/// Until the user changes something it is the default: two example chains,
/// MASQUE over HTTP/2 and then Begzar Free, switched on for an account with
/// no subscription and off for a subscriber, whose quick connect is the
/// premium list. The default follows the account as it signs in, lapses or
/// signs out, and is never stored; the first change the user makes is, and
/// from then on the stored profile is what loads. Every change is saved, a
/// moment after the last one, so typing a key does not write storage on
/// every character.
class ScratchpadNotifier extends Notifier<ScratchpadProfile> {
  /// How long after the last change the profile is saved.
  static const saveDelay = Duration(milliseconds: 400);

  late ScratchpadRepository _repository;
  late Future<void> _loaded;
  bool _touched = false;
  bool _stored = false;
  Timer? _saveTimer;
  ScratchpadProfile? _unsaved;
  var _nextId = 0;

  /// Unique across launches, since chains and hops are stored with them.
  String _id(String prefix) =>
      '$prefix${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}'
      '${(_nextId++).toRadixString(36)}';

  @override
  ScratchpadProfile build() {
    _repository = ref.watch(scratchpadRepositoryProvider);
    // A save still waiting when the container goes is made now. It reads the
    // profile it kept, since a provider's state cannot be read while it is
    // being disposed.
    ref.onDispose(() {
      final pending = _unsaved;
      _saveTimer?.cancel();
      if (pending != null) unawaited(_repository.save(pending));
    });
    final premium = ref.read(premiumProvider.notifier);
    ref.listen<bool>(
      premiumProvider.select((s) => s.isEntitled),
      (_, entitled) => _followAccount(entitled),
    );
    _loaded = Future.wait([_load(), premium.ensureRestored()]);
    return _examples(enabled: !ref.read(premiumProvider).isEntitled);
  }

  ScratchpadProfile _examples({required bool enabled}) => ScratchpadProfile(
    enabled: enabled,
    chains: [
      ScratchpadChain(
        id: _id('c'),
        hops: [
          ChainHop(
            id: _id('h'),
            kind: SourceKind.masque,
            values: const {OptionKey.transport: OptionChoice.http2},
          ),
        ],
      ),
      ScratchpadChain(
        id: _id('c'),
        hops: [ChainHop(id: _id('h'), kind: SourceKind.begzarFree)],
      ),
    ],
  );

  /// The default is on without a subscription and off with one, for as long
  /// as it is the default.
  void _followAccount(bool entitled) {
    if (_touched || _stored) return;
    state = state.copyWith(enabled: !entitled);
  }

  Future<void> _load() async {
    final stored = await _repository.load();
    // An edit made before storage answered wins over what it returns.
    if (!ref.mounted || _touched || stored == null) return;
    _stored = true;
    state = stored;
  }

  /// Completes once the stored profile has been read and the account's
  /// stored session with it, so a connect made the moment the app opens
  /// reads the user's profile, or the default for their account, rather
  /// than a guess.
  Future<void> ensureLoaded() => _loaded;

  void _set(ScratchpadProfile next) {
    _touched = true;
    state = next;
    _unsaved = next;
    _saveTimer?.cancel();
    _saveTimer = Timer(saveDelay, () {
      _unsaved = null;
      _repository.save(next);
    });
  }

  ScratchpadChain? chain(String id) {
    for (final c in state.chains) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// Applies [next] unless it would leave Scratchpad on with no chain it can
  /// run (see [keepsRunnableChain]); says whether it did.
  bool _setKeepingARunnableChain(ScratchpadProfile next) {
    final limits = ref.read(chainLimitsProvider);
    if (!keepsRunnableChain(state, next, limits: limits)) return false;
    _set(next);
    return true;
  }

  /// False when switching on is refused: there is no chain it could run.
  bool setEnabled(bool enabled) =>
      _setKeepingARunnableChain(state.copyWith(enabled: enabled));

  void setTraffic(TrafficPlan traffic) =>
      _set(state.copyWith(traffic: traffic));

  /// Adds an empty chain at the lowest priority and returns its id.
  String addChain() {
    final chain = ScratchpadChain(id: _id('c'));
    _set(state.copyWith(chains: [...state.chains, chain]));
    return chain.id;
  }

  /// Removes a chain and returns it with its place, for an undo. Null when
  /// there is no such chain, or when it is the last one Scratchpad, switched
  /// on, could run.
  (int, ScratchpadChain)? removeChain(String id) {
    final index = state.chains.indexWhere((c) => c.id == id);
    if (index < 0) return null;
    final removed = state.chains[index];
    final next = state.copyWith(chains: [...state.chains]..removeAt(index));
    if (!_setKeepingARunnableChain(next)) return null;
    return (index, removed);
  }

  void restoreChain(int index, ScratchpadChain chain) {
    final chains = [...state.chains];
    chains.insert(index.clamp(0, chains.length), chain);
    _set(state.copyWith(chains: chains));
  }

  void reorderChains(int oldIndex, int newIndex) =>
      _set(state.copyWith(chains: _moved(state.chains, oldIndex, newIndex)));

  /// An empty name goes back to the one read off the hops.
  void renameChain(String id, String name) =>
      _updateChain(id, (c) => c.copyWith(name: name.trim()));

  /// False when it is refused: the last chain Scratchpad, on, could run.
  bool setChainEnabled(String id, bool enabled) =>
      _updateChain(id, (c) => c.copyWith(enabled: enabled), guarded: true);

  /// Adds [kind] at the end of the chain, unless the chain rules refuse it.
  String? addHop(String chainId, SourceKind kind) {
    final c = chain(chainId);
    final limits = ref.read(chainLimitsProvider);
    if (c == null || addHopRefusal(c, kind, limits: limits) != null) {
      return null;
    }
    final hop = ChainHop(id: _id('h'), kind: kind);
    _updateChain(chainId, (c) => c.copyWith(hops: [...c.hops, hop]));
    return hop.id;
  }

  /// False when it is refused: it would leave Scratchpad, on, nothing to run.
  bool removeHop(String chainId, String hopId) => _updateChain(
    chainId,
    (c) => c.copyWith(hops: c.hops.where((h) => h.id != hopId).toList()),
    guarded: true,
  );

  void reorderHops(String chainId, int oldIndex, int newIndex) => _updateChain(
    chainId,
    (c) => c.copyWith(hops: _moved(c.hops, oldIndex, newIndex)),
  );

  /// Sets [key] on a hop; null puts it back to its default.
  void setHopValue(
    String chainId,
    String hopId,
    OptionKey key,
    Object? value,
  ) => _updateChain(
    chainId,
    (c) => c.copyWith(
      hops: [
        for (final h in c.hops) h.id == hopId ? h.withValue(key, value) : h,
      ],
    ),
  );

  /// [guarded] refuses a change that would leave Scratchpad, on, with no
  /// chain to run. Edits made while typing are not guarded: a key cleared to
  /// be typed again must not be refused.
  bool _updateChain(
    String id,
    ScratchpadChain Function(ScratchpadChain) update, {
    bool guarded = false,
  }) {
    final next = state.copyWith(
      chains: [for (final c in state.chains) c.id == id ? update(c) : c],
    );
    if (guarded) return _setKeepingARunnableChain(next);
    _set(next);
    return true;
  }

  /// [newIndex] is where the item lands once it has left [oldIndex], as
  /// `onReorderItem` reports it.
  static List<T> _moved<T>(List<T> list, int oldIndex, int newIndex) {
    final out = [...list];
    final item = out.removeAt(oldIndex);
    out.insert(newIndex.clamp(0, out.length), item);
    return out;
  }
}

final scratchpadProvider =
    NotifierProvider<ScratchpadNotifier, ScratchpadProfile>(
      ScratchpadNotifier.new,
    );
