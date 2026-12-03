import 'dart:math';

import 'package:begzar/core/domain/errors/user_facing_error_keys.dart';
import 'package:begzar/modules/begzar_core/domain/entities/proxy_config_entity.dart';
import 'package:begzar/modules/scratchpad/application/services/scratchpad_planner.dart';
import 'package:begzar/modules/scratchpad/domain/entities/chain_plan.dart';
import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_option.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fpdart/fpdart.dart';

ProxyConfigEntity _config(String url) => ProxyConfigEntity(url: url, name: url);

ScratchpadChain _chain(List<ChainHop> hops) =>
    ScratchpadChain(id: 'c', hops: hops);

void main() {
  final vless = _config('vless://a@1.1.1.1:443');
  final trojan = _config('trojan://b@2.2.2.2:443');
  final vmess = _config('vmess://c');

  late int freeFetches;
  late Map<String, int?> delays;

  ScratchpadPlanner planner({
    bool entitled = false,
    List<ProxyConfigEntity>? free,
    ServerList? premium,
  }) {
    freeFetches = 0;
    return ScratchpadPlanner(
      entitled: entitled,
      random: Random(1),
      freeServers: () async {
        freeFetches++;
        return right((
          configs: free ?? [vless, trojan, vmess],
          lastUsed: null,
          locationOf: const {},
        ));
      },
      premiumServers: () async => right(
        premium ??
            (
              configs: [vless, trojan],
              lastUsed: trojan,
              locationOf: {vless.url: 'de', trojan.url: 'nl'},
            ),
      ),
      measure: (configs) async => [for (final c in configs) delays[c.url]],
    );
  }

  setUp(() => delays = {vless.url: 300, trojan.url: 100, vmess.url: null});

  test('fastest picks the server that answered first', () async {
    final plan = await planner().plan(
      _chain([const ChainHop(id: 'h', kind: SourceKind.begzarFree)]),
      const TrafficPlan(),
    );
    final hop = plan.getOrElse((_) => throw 'no plan').hops.single;
    expect((hop as ServerHop).config, trojan);
  });

  test('a protocol keeps the pick to servers that speak it', () async {
    final plan = await planner().plan(
      _chain([
        const ChainHop(
          id: 'h',
          kind: SourceKind.begzarFree,
          values: {OptionKey.protocol: OptionChoice.vless},
        ),
      ]),
      const TrafficPlan(),
    );
    expect(
      (plan.getOrElse((_) => throw 'no plan').hops.single as ServerHop).config,
      vless,
    );
  });

  test('two hops of one source land on two servers, from one fetch', () async {
    final p = planner();
    final plan = await p.plan(
      _chain(const [
        ChainHop(id: 'a', kind: SourceKind.begzarFree),
        ChainHop(id: 'b', kind: SourceKind.begzarFree),
      ]),
      const TrafficPlan(),
    );
    final picked = [
      for (final h in plan.getOrElse((_) => throw 'no plan').hops)
        (h as ServerHop).config,
    ];
    expect(picked, [trojan, vless]);
    expect(freeFetches, 1);
  });

  test('nothing answering fails with no working config', () async {
    delays = {};
    final plan = await planner().plan(
      _chain(const [ChainHop(id: 'h', kind: SourceKind.begzarFree)]),
      const TrafficPlan(),
    );
    expect(plan, left(UserFacingErrorKeys.noWorkingConfig));
  });

  test('behind a tunnel, nothing answering from here still picks', () async {
    delays = {};
    final plan = await planner().plan(
      _chain([
        const ChainHop(id: 'w', kind: SourceKind.warp),
        const ChainHop(id: 'h', kind: SourceKind.begzarFree),
      ]),
      const TrafficPlan(),
    );
    final hops = plan.getOrElse((_) => throw 'no plan').hops;
    expect(hops.first, isA<TunnelHop>());
    expect(hops.last, isA<ServerHop>());
  });

  test('a premium hop needs a subscription', () async {
    final plan = await planner().plan(
      _chain(const [ChainHop(id: 'h', kind: SourceKind.begzarPremium)]),
      const TrafficPlan(),
    );
    expect(plan, left(UserFacingErrorKeys.subscriptionRequired));
  });

  test('last used returns to the server connected last', () async {
    final plan = await planner(entitled: true).plan(
      _chain(const [
        ChainHop(
          id: 'h',
          kind: SourceKind.begzarPremium,
          values: {OptionKey.serverPick: OptionChoice.lastUsed},
        ),
      ]),
      const TrafficPlan(),
    );
    expect(
      (plan.getOrElse((_) => throw 'no plan').hops.single as ServerHop).config,
      trojan,
    );
  });

  ChainHop atLocation(String id) => ChainHop(
    id: 'h',
    kind: SourceKind.begzarPremium,
    values: {
      OptionKey.serverPick: OptionChoice.location,
      OptionKey.location: ServerLocation(id: id, name: id),
    },
  );

  test('a location keeps the pick to its own servers', () async {
    // The other location's server answers faster, and is still not taken.
    final plan = await planner(
      entitled: true,
    ).plan(_chain([atLocation('de')]), const TrafficPlan());
    expect(
      (plan.getOrElse((_) => throw 'no plan').hops.single as ServerHop).config,
      vless,
    );
  });

  test('a location with no servers says so', () async {
    final plan = await planner(
      entitled: true,
    ).plan(_chain([atLocation('fr')]), const TrafficPlan());
    expect(
      plan.getLeft().toNullable(),
      UserFacingErrorKeys.scratchpadLocationEmpty,
    );
  });

  test('a serverless hop needs no server', () async {
    final plan = await planner().plan(
      _chain(const [ChainHop(id: 'h', kind: SourceKind.warp)]),
      const TrafficPlan(),
    );
    expect(
      plan.getOrElse((_) => throw 'no plan').hops.single,
      isA<TunnelHop>(),
    );
    expect(freeFetches, 0);
  });
}
