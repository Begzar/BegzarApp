import 'package:begzar/modules/begzar_core/domain/entities/proxy_config_entity.dart';
import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';

/// One hop of a chain, resolved to what the engine runs.
sealed class PlannedHop {
  const PlannedHop(this.hop);

  /// The hop as the user configured it.
  final ChainHop hop;

  EngineCore get core => hop.kind.core;
}

/// A hop through one of Begzar's servers, picked for this connect. The
/// server's config was fetched for this connect and is never stored.
final class ServerHop extends PlannedHop {
  const ServerHop(super.hop, this.config);

  final ProxyConfigEntity config;
}

/// A hop that needs no server of Begzar's: WARP, MASQUE, and whatever
/// serverless core comes next. The engine reads its options as they are.
final class TunnelHop extends PlannedHop {
  const TunnelHop(super.hop);
}

/// A chain resolved for one connect.
final class ChainPlan {
  const ChainPlan({
    required this.chain,
    required this.hops,
    required this.traffic,
    this.connSwap = false,
  });

  final ScratchpadChain chain;
  final List<PlannedHop> hops;
  final TrafficPlan traffic;

  /// The first hop, MASQUE over HTTP/3, opens its connection abroad and
  /// moves it to this device's line.
  final bool connSwap;

  /// What analytics calls the connect, in the place a server's name goes:
  /// the sources in order, never a server, a key or an address.
  String get analyticsName =>
      'scratchpad:${hops.map((h) => h.hop.kind.name).join('>')}';
}
