import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_option.dart';

/// The most hops a chain may hold. Each one adds a round trip to every
/// connection, and past this the chain is slower than it is useful.
const maxChainHops = 4;

/// What the device running a chain can hold, beyond [maxChainHops].
final class ChainLimits {
  const ChainLimits({this.maxTunnelHops = maxChainHops});

  /// WARP, MASQUE and Psiphon hops in one chain. Each runs a network stack,
  /// or Psiphon's client, of its own in the engine, so each costs memory a
  /// server hop does not.
  final int maxTunnelHops;

  static const none = ChainLimits();

  /// iOS runs the engine in a packet tunnel extension that the system ends
  /// at about 50 MB; Xray and two network stacks is as far as it was taken.
  static const apple = ChainLimits(maxTunnelHops: 2);
}

/// Why a chain cannot run as it stands.
enum ChainIssue {
  /// It has no hops.
  empty,

  /// It holds more WARP, MASQUE and Psiphon hops than this device can run.
  tooManyTunnels,

  /// A hop asks for something only the user knows and it was left empty.
  incompleteHop,

  /// It holds more than one Psiphon hop; the engine runs one at a time.
  twoPsiphon,

  /// A WARP hop, or MASQUE over HTTP/3, comes after Psiphon. Everything
  /// after a hop rides inside it, and Psiphon carries TCP alone, while those
  /// two send their own traffic as UDP.
  udpInsidePsiphon,
}

/// Whether [kind] runs as a tunnel of its own rather than through a server.
bool _isTunnel(SourceKind kind) => kind.core != EngineCore.xray;

/// Whether [hop] sends its own traffic as UDP, which Psiphon cannot carry.
bool needsUdp(ChainHop hop) => switch (hop.kind.core) {
  EngineCore.warp => true,
  EngineCore.masque => hop.choiceOf(OptionKey.transport) != OptionChoice.http2,
  EngineCore.xray || EngineCore.psiphon => false,
};

/// Whether [hop], at [index] in [chain], comes after a Psiphon hop and
/// cannot ride inside it.
bool udpInsidePsiphon(ScratchpadChain chain, int index) {
  final psiphon = chain.hops.indexWhere(
    (h) => h.kind.core == EngineCore.psiphon,
  );
  return psiphon >= 0 && index > psiphon && needsUdp(chain.hops[index]);
}

/// Whether the hop at [index] can open its connection abroad and move it to
/// this device's line. That is MASQUE over HTTP/3 and IPv4, dialled from this
/// device, in a chain without a Psiphon hop, whose one Psiphon it would use.
/// Its packets come out too small to carry another MASQUE over HTTP/3, unless
/// a server hop sits between the two.
bool connSwapFits(ScratchpadChain chain, int index) {
  if (index != 0 || chain.hops.isEmpty) return false;
  final hop = chain.hops.first;
  return hop.kind.core == EngineCore.masque &&
      hop.choiceOf(OptionKey.transport) == OptionChoice.http3 &&
      hop.choiceOf(OptionKey.ipFamily) == OptionChoice.ipv4 &&
      _psiphonHops(chain) == 0 &&
      !chain.hops
          .skip(1)
          .takeWhile((h) => _isTunnel(h.kind))
          .any((h) => h.kind.core == EngineCore.masque && needsUdp(h));
}

/// Whether a connect through [chain] swaps its first hop's connection.
bool usesConnSwap(ScratchpadChain chain) =>
    connSwapFits(chain, 0) &&
    chain.hops.first.valueOf(OptionKey.connSwap) == true;

/// The options of the hop at [index] that apply where it stands.
List<SourceOption> optionsInChain(ScratchpadChain chain, int index) {
  final hop = chain.hops[index];
  final swap = connSwapFits(chain, index);
  return [
    for (final option in hop.visibleOptions)
      if (swap ||
          (option.key != OptionKey.connSwap &&
              option.visibleWhen?.key != OptionKey.connSwap))
        option,
  ];
}

int _psiphonHops(ScratchpadChain chain) =>
    chain.hops.where((h) => h.kind.core == EngineCore.psiphon).length;

/// The WARP, MASQUE and Psiphon hops of [chain].
int tunnelHops(ScratchpadChain chain) =>
    chain.hops.where((h) => _isTunnel(h.kind)).length;

/// The required fields of [hop] that are shown and still empty: a text
/// only the user knows, or a location not yet picked.
List<OptionKey> missingFields(ChainHop hop) => [
  for (final option in hop.visibleOptions)
    if (switch (option) {
      TextOption(required: true) =>
        (hop.valueOf(option.key) as String? ?? '').trim().isEmpty,
      LocationOption() => hop.valueOf(option.key) is! ServerLocation,
      _ => false,
    })
      option.key,
];

/// Every source can go anywhere in a chain: WARP and MASQUE can enter it,
/// end it, sit between two servers or ride inside each other. What remains
/// is whether the chain has hops, whether this device can hold its
/// tunnels, whether the user filled in what only they know, and Psiphon's
/// two limits: one to a chain, and nothing after it that needs UDP.
List<ChainIssue> chainIssues(
  ScratchpadChain chain, {
  ChainLimits limits = ChainLimits.none,
}) {
  final hops = chain.hops;
  if (hops.isEmpty) return const [ChainIssue.empty];
  return [
    if (tunnelHops(chain) > limits.maxTunnelHops) ChainIssue.tooManyTunnels,
    if (hops.any((h) => missingFields(h).isNotEmpty)) ChainIssue.incompleteHop,
    if (_psiphonHops(chain) > 1) ChainIssue.twoPsiphon,
    if (Iterable<int>.generate(
      hops.length,
    ).any((i) => udpInsidePsiphon(chain, i)))
      ChainIssue.udpInsidePsiphon,
  ];
}

bool chainIsReady(
  ScratchpadChain chain, {
  ChainLimits limits = ChainLimits.none,
}) => chainIssues(chain, limits: limits).isEmpty;

/// Why [kind] cannot be added to [chain], or null when it can.
///
/// A hop is added at the end, so WARP is refused after Psiphon. MASQUE is
/// not: switched to HTTP/2 it rides inside Psiphon.
enum AddHopRefusal { chainFull, tooManyTunnels, onePsiphon, warpInsidePsiphon }

AddHopRefusal? addHopRefusal(
  ScratchpadChain chain,
  SourceKind kind, {
  ChainLimits limits = ChainLimits.none,
}) {
  if (chain.hops.length >= maxChainHops) return AddHopRefusal.chainFull;
  if (_isTunnel(kind) && tunnelHops(chain) >= limits.maxTunnelHops) {
    return AddHopRefusal.tooManyTunnels;
  }
  if (kind.core == EngineCore.psiphon && _psiphonHops(chain) > 0) {
    return AddHopRefusal.onePsiphon;
  }
  if (kind.core == EngineCore.warp && _psiphonHops(chain) > 0) {
    return AddHopRefusal.warpInsidePsiphon;
  }
  return null;
}

/// The chains a connect would try, in order.
List<ScratchpadChain> runnableChains(
  ScratchpadProfile profile, {
  ChainLimits limits = ChainLimits.none,
}) => [
  for (final chain in profile.chains)
    if (chain.enabled && chainIsReady(chain, limits: limits)) chain,
];

/// Whether Scratchpad, switched on, still has a chain to run after a change
/// from [before] to [after].
///
/// A connect with nothing to run can only fail, so turning off, deleting or
/// emptying the last chain that can run is refused while Scratchpad is on,
/// as is switching it on with none. A profile that already had none, saved by
/// an older build, has nothing to keep and refuses nothing.
bool keepsRunnableChain(
  ScratchpadProfile before,
  ScratchpadProfile after, {
  ChainLimits limits = ChainLimits.none,
}) {
  if (!after.enabled) return true;
  if (runnableChains(after, limits: limits).isNotEmpty) return true;
  return before.enabled && runnableChains(before, limits: limits).isEmpty;
}
