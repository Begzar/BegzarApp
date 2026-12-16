import 'dart:math';

import 'package:begzar/core/domain/errors/user_facing_error_keys.dart';
import 'package:begzar/modules/begzar_core/domain/entities/proxy_config_entity.dart';
import 'package:begzar/modules/scratchpad/domain/chain_rules.dart';
import 'package:begzar/modules/scratchpad/domain/entities/chain_plan.dart';
import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_option.dart';
import 'package:fpdart/fpdart.dart';

/// A server list for one source, the server last connected through it when
/// the source remembers one, and the location each config belongs to, by its
/// link, when the source has locations to pick.
typedef ServerList = ({
  List<ProxyConfigEntity> configs,
  ProxyConfigEntity? lastUsed,
  Map<String, String> locationOf,
});

/// Fetches a source's servers, or says why it could not, as an l10n key.
typedef ServerListFetch = Future<Either<String, ServerList>> Function();

/// Turns a chain into what one connect runs: each Begzar hop gets a server,
/// picked the way the hop asks, from a list fetched for this connect.
///
/// One planner serves one connect. Each source's list is fetched at most once
/// across every chain the connect tries, and two hops of the same source in
/// one chain never land on the same server.
class ScratchpadPlanner {
  ScratchpadPlanner({
    required this.entitled,
    required ServerListFetch freeServers,
    required ServerListFetch premiumServers,
    required Future<List<int?>> Function(List<ProxyConfigEntity>) measure,
    Random? random,
  }) : _fetchers = {
         SourceKind.begzarFree: freeServers,
         SourceKind.begzarPremium: premiumServers,
       },
       _measure = measure,
       _random = random ?? Random();

  /// Whether the account may use premium servers. The server re-checks on
  /// the fetch either way; this spares the request for a free account.
  final bool entitled;

  final Map<SourceKind, ServerListFetch> _fetchers;
  final Future<List<int?>> Function(List<ProxyConfigEntity>) _measure;
  final Random _random;
  final Map<SourceKind, Future<Either<String, ServerList>>> _lists = {};

  /// The most servers measured for one pick, as quick connect measures.
  static const maxMeasured = 25;

  Future<Either<String, ServerList>> _list(SourceKind kind) =>
      _lists.putIfAbsent(kind, () {
        final fetch = _fetchers[kind];
        if (fetch == null) {
          return Future.value(left(UserFacingErrorKeys.noConfigsAvailable));
        }
        return fetch();
      });

  Future<Either<String, ChainPlan>> plan(
    ScratchpadChain chain,
    TrafficPlan traffic,
  ) async {
    final hops = <PlannedHop>[];
    final used = <String>{};
    var behindTunnel = false;
    for (final hop in chain.hops) {
      switch (hop.kind.origin) {
        case SourceOrigin.serverless:
          hops.add(TunnelHop(hop));
          behindTunnel = true;
        case SourceOrigin.begzar:
          if (hop.kind.requiresPremium && !entitled) {
            return left(UserFacingErrorKeys.subscriptionRequired);
          }
          final picked = await _pick(hop, used, behindTunnel: behindTunnel);
          switch (picked) {
            case Left(value: final key):
              return left(key);
            case Right(value: final config):
              used.add(config.url);
              hops.add(ServerHop(hop, config));
          }
      }
    }
    return right(
      ChainPlan(
        chain: chain,
        hops: hops,
        traffic: traffic,
        connSwap: usesConnSwap(chain),
      ),
    );
  }

  /// [behindTunnel] is a hop reached through WARP or MASQUE, which the
  /// measurement from this device does not take: a server that does not
  /// answer from here may still answer through the tunnel, often the reason
  /// the tunnel is there.
  Future<Either<String, ProxyConfigEntity>> _pick(
    ChainHop hop,
    Set<String> used, {
    required bool behindTunnel,
  }) async {
    final listed = await _list(hop.kind);
    final ServerList list;
    switch (listed) {
      case Left(value: final key):
        return left(key);
      case Right(value: final value):
        list = value;
    }

    final protocol = hop.choiceOf(OptionKey.protocol);
    final pick = hop.choiceOf(OptionKey.serverPick);
    // A hop held to a location takes that location's servers or none: the
    // user chose where traffic leaves, and another country is not that.
    final location = pick == OptionChoice.location
        ? hop.valueOf(OptionKey.location)
        : null;
    final candidates = [
      for (final config in list.configs)
        if (!used.contains(config.url) &&
            matchesProtocol(config, protocol) &&
            (location is! ServerLocation ||
                list.locationOf[config.url] == location.id))
          config,
    ];
    if (candidates.isEmpty) {
      return left(
        location is ServerLocation
            ? UserFacingErrorKeys.scratchpadLocationEmpty
            : UserFacingErrorKeys.noConfigsFromServer,
      );
    }

    switch (pick) {
      case OptionChoice.random:
        return right(candidates[_random.nextInt(candidates.length)]);
      case OptionChoice.lastUsed:
        final last = list.lastUsed;
        if (last != null && candidates.any((c) => c.url == last.url)) {
          return right(last);
        }
        return _fastest(candidates, behindTunnel: behindTunnel);
      default:
        return _fastest(candidates, behindTunnel: behindTunnel);
    }
  }

  /// The server that answered fastest, of up to [maxMeasured] drawn at
  /// random so a fixed list order gives no server the head start. Behind a
  /// tunnel, where none answering from here says little, one of them at
  /// random; the engine tries it through the tunnel before the chain is
  /// called up.
  Future<Either<String, ProxyConfigEntity>> _fastest(
    List<ProxyConfigEntity> candidates, {
    required bool behindTunnel,
  }) async {
    final drawn = ([
      ...candidates,
    ]..shuffle(_random)).take(maxMeasured).toList();
    final delays = await _measure(drawn);
    ProxyConfigEntity? best;
    int? bestDelay;
    for (var i = 0; i < drawn.length && i < delays.length; i++) {
      final delay = delays[i];
      if (delay != null && (bestDelay == null || delay < bestDelay)) {
        best = drawn[i];
        bestDelay = delay;
      }
    }
    if (best != null) return right(best);
    if (behindTunnel) return right(drawn.first);
    return left(UserFacingErrorKeys.noWorkingConfig);
  }

  /// Whether [config] speaks [protocol]; any protocol, or none asked, is a
  /// match.
  static bool matchesProtocol(
    ProxyConfigEntity config,
    OptionChoice? protocol,
  ) {
    final scheme = Uri.tryParse(config.url)?.scheme.toLowerCase() ?? '';
    return switch (protocol) {
      OptionChoice.vless => scheme == 'vless',
      OptionChoice.vmess => scheme == 'vmess',
      OptionChoice.trojan => scheme == 'trojan',
      OptionChoice.shadowsocks => scheme == 'ss',
      _ => true,
    };
  }
}
