import 'dart:convert';

import 'package:begzar/modules/begzar_core/domain/entities/proxy_config_entity.dart';
import 'package:begzar/modules/connection/data/datasources/chain_engine_payload.dart';
import 'package:begzar/modules/scratchpad/domain/entities/chain_plan.dart';
import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_option.dart';
import 'package:begzar/modules/settings/domain/entities/custom_routing_rules.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, Object?> _encode(
  List<PlannedHop> hops, {
  TrafficPlan traffic = const TrafficPlan(),
  bool forwardTunnelDns = true,
  CustomRoutingRules routing = CustomRoutingRules.empty,
  int? httpPort,
}) =>
    jsonDecode(
          chainEnginePayload(
            ChainPlan(
              chain: const ScratchpadChain(id: 'c'),
              hops: hops,
              traffic: traffic,
            ),
            dnsServer: '1.1.1.1',
            forwardTunnelDns: forwardTunnelDns,
            customRouting: routing,
            httpPort: httpPort,
          ),
        )
        as Map<String, Object?>;

void main() {
  const server = ProxyConfigEntity(url: 'vless://a@1.1.1.1:443', name: 's');
  const free = ChainHop(id: 'f', kind: SourceKind.begzarFree);

  test('a free server then default WARP', () {
    final json = _encode([
      const ServerHop(free, server),
      const TunnelHop(ChainHop(id: 'w', kind: SourceKind.warp)),
    ]);
    expect(json['hops'], [
      {'core': 'xray', 'link': server.url},
      // No MTU: the engine sizes the tunnel, to fit inside another.
      {'core': 'warp', 'scan': true},
    ]);
    expect(json['dns'], '1.1.1.1');
    expect(json['forward_tunnel_dns'], true);
    expect(json.containsKey('block_udp'), isFalse);
  });

  test('a custom WARP profile carries its keys, without the license', () {
    final json = _encode([
      const TunnelHop(
        ChainHop(
          id: 'w',
          kind: SourceKind.warp,
          values: {
            OptionKey.profile: OptionChoice.custom,
            OptionKey.privateKey: ' priv ',
            OptionKey.peerPublicKey: 'peer',
            OptionKey.localAddressV4: '172.16.0.2/32',
            OptionKey.reserved: '1,2,3',
            OptionKey.license: 'ignored',
            OptionKey.obfuscate: false,
            OptionKey.endpointMode: OptionChoice.manual,
            OptionKey.endpoint: '162.159.192.1:2408',
            OptionKey.ipFamily: OptionChoice.ipv4,
            OptionKey.mtu: 1420,
          },
        ),
      ),
    ]);
    expect((json['hops'] as List).single, {
      'core': 'warp',
      'endpoint': '162.159.192.1:2408',
      'ipv4': true,
      'mtu': 1420,
      'no_obfuscation': true,
      'wireguard': {
        'private_key': 'priv',
        'peer_public_key': 'peer',
        'address_v4': '172.16.0.2/32',
        'reserved': '1,2,3',
      },
    });
  });

  test('MASQUE over HTTP/2 with an SNI', () {
    final json = _encode([
      const TunnelHop(
        ChainHop(
          id: 'm',
          kind: SourceKind.masque,
          values: {
            OptionKey.transport: OptionChoice.http2,
            OptionKey.sni: 'x.example',
            OptionKey.ipFamily: OptionChoice.ipv6,
          },
        ),
      ),
    ]);
    expect((json['hops'] as List).single, {
      'core': 'masque',
      'scan': true,
      'ipv6': true,
      'http2': true,
      'sni': 'x.example',
    });
  });

  test('MASQUE first, then a server inside it, then WARP', () {
    final json = _encode([
      const TunnelHop(ChainHop(id: 'm', kind: SourceKind.masque)),
      const ServerHop(free, server),
      const TunnelHop(ChainHop(id: 'w', kind: SourceKind.warp)),
    ]);
    expect((json['hops'] as List).map((h) => (h as Map)['core']), [
      'masque',
      'xray',
      'warp',
    ]);
  });

  test('the traffic plan and the routing rules', () {
    final json = _encode(
      [const ServerHop(free, server)],
      traffic: const TrafficPlan(
        dns: DnsRoute.direct,
        udp: UdpPolicy.block,
        sniffing: false,
      ),
      forwardTunnelDns: false,
      routing: const CustomRoutingRules(directDomains: ['example.ir']),
    );
    expect(json['dns_direct'], true);
    expect(json['block_udp'], true);
    expect(json['no_sniffing'], true);
    expect(json.containsKey('forward_tunnel_dns'), isFalse);
    expect(json['routing'], {
      'direct_domains': ['example.ir'],
    });
  });

  test('an HTTP port only when a desktop asks for its system proxy', () {
    final hops = [const ServerHop(free, server)];
    expect(_encode(hops).containsKey('http_port'), isFalse);
    expect(_encode(hops, httpPort: 2081)['http_port'], 2081);
  });
}
