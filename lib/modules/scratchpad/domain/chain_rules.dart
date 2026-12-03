import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_option.dart';

/// The most hops a chain may hold. Each one adds a round trip to every
/// connection, and past this the chain is slower than it is useful.
const maxChainHops = 4;

/// What the device running a chain can hold, beyond [maxChainHops].
final class ChainLimits {
  const ChainLimits({this.maxTunnelHops = maxChainHops});

  /// WARP and MASQUE hops in one chain. Each runs a network stack of its own
  /// in the engine, so each costs memory a server hop does not.
  final int maxTunnelHops;

  static const none = ChainLimits();

  /// Apple runs the engine in a packet tunnel extension that the system ends
  /// at about 50 MB; Xray and two network stacks is as far as it was taken.
  static const apple = ChainLimits(maxTunnelHops: 2);
}

/// Why a chain cannot run as it stands.
enum ChainIssue {
  /// It has no hops.
  empty,

  /// It holds more WARP and MASQUE hops than this device can run.
  tooManyTunnels,

  /// A hop asks for something only the user knows and it was left empty.
  incompleteHop,
}

/// Whether [kind] runs as a tunnel of its own rather than through a server.
bool _isTunnel(SourceKind kind) => kind.core != EngineCore.xray;

/// The WARP and MASQUE hops of [chain].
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
/// tunnels, and whether the user filled in what only they know.
List<ChainIssue> chainIssues(
  ScratchpadChain chain, {
  ChainLimits limits = ChainLimits.none,
}) {
  final hops = chain.hops;
  if (hops.isEmpty) return const [ChainIssue.empty];
  return [
    if (tunnelHops(chain) > limits.maxTunnelHops) ChainIssue.tooManyTunnels,
    if (hops.any((h) => missingFields(h).isNotEmpty)) ChainIssue.incompleteHop,
  ];
}

bool chainIsReady(
  ScratchpadChain chain, {
  ChainLimits limits = ChainLimits.none,
}) => chainIssues(chain, limits: limits).isEmpty;

/// Why [kind] cannot be added to [chain], or null when it can.
enum AddHopRefusal { chainFull, tooManyTunnels }

AddHopRefusal? addHopRefusal(
  ScratchpadChain chain,
  SourceKind kind, {
  ChainLimits limits = ChainLimits.none,
}) {
  if (chain.hops.length >= maxChainHops) return AddHopRefusal.chainFull;
  if (_isTunnel(kind) && tunnelHops(chain) >= limits.maxTunnelHops) {
    return AddHopRefusal.tooManyTunnels;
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
