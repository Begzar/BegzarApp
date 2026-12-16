import 'dart:convert';

import 'package:begzar/modules/scratchpad/domain/entities/chain_plan.dart';
import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_option.dart';
import 'package:begzar/modules/settings/domain/entities/custom_routing_rules.dart';

/// The launch payload the engine's chain provider reads for [plan].
///
/// One entry per hop, in the order traffic leaves the device. A Begzar hop
/// carries the server's share link, fetched for this connect; a serverless
/// one carries its options as the engine names them. The engine refuses a
/// field it does not know, so a core added here is added there first.
///
/// [forwardTunnelDns] is for a tunnel in front of the engine that hands it
/// the system's DNS, as VPN mode's config asks for.
String chainEnginePayload(
  ChainPlan plan, {
  required String dnsServer,
  String secondaryDnsServer = '',
  required bool forwardTunnelDns,
  CustomRoutingRules customRouting = CustomRoutingRules.empty,
  int? httpPort,
}) {
  final traffic = plan.traffic;
  final routing = <String, Object>{
    if (customRouting.directDomains.isNotEmpty)
      'direct_domains': customRouting.directDomains,
    if (customRouting.directIps.isNotEmpty)
      'direct_ips': customRouting.directIps,
    if (customRouting.blockDomains.isNotEmpty)
      'block_domains': customRouting.blockDomains,
    if (customRouting.blockIps.isNotEmpty) 'block_ips': customRouting.blockIps,
    if (customRouting.proxyDomains.isNotEmpty)
      'proxy_domains': customRouting.proxyDomains,
    if (customRouting.proxyIps.isNotEmpty) 'proxy_ips': customRouting.proxyIps,
  };
  return jsonEncode({
    'hops': [
      for (final (i, hop) in plan.hops.indexed)
        _hop(hop, connSwap: plan.connSwap && i == 0),
    ],
    if (dnsServer.isNotEmpty) 'dns': dnsServer,
    if (secondaryDnsServer.isNotEmpty) 'dns_secondary': secondaryDnsServer,
    if (forwardTunnelDns) 'forward_tunnel_dns': true,
    if (traffic.dns == DnsRoute.direct) 'dns_direct': true,
    if (traffic.udp == UdpPolicy.block) 'block_udp': true,
    if (!traffic.sniffing) 'no_sniffing': true,
    if (routing.isNotEmpty) 'routing': routing,
    // A desktop's system proxy is HTTP; the chain serves SOCKS5 alone, so
    // the engine puts an HTTP proxy in front of it on this port.
    'http_port': ?httpPort,
  });
}

Map<String, Object> _hop(PlannedHop planned, {required bool connSwap}) =>
    switch (planned) {
      ServerHop(:final config) => {'core': 'xray', 'link': config.url},
      TunnelHop(:final hop) => switch (hop.kind.core) {
        EngineCore.warp => _warp(hop),
        EngineCore.masque => _masque(hop, connSwap: connSwap),
        EngineCore.psiphon => {
          'core': 'psiphon',
          'country': ?(hop.valueOf(OptionKey.exitCountry) as String?),
        },
        // A Begzar source always plans to a ServerHop.
        EngineCore.xray => throw StateError('xray hop without a server'),
      },
    };

String _text(ChainHop hop, OptionKey key) =>
    ((hop.valueOf(key) as String?) ?? '').trim();

bool _custom(ChainHop hop) =>
    hop.choiceOf(OptionKey.profile) == OptionChoice.custom;

/// The endpoint and scan fields both serverless cores share.
Map<String, Object> _endpoint(ChainHop hop) {
  final manual = hop.choiceOf(OptionKey.endpointMode) == OptionChoice.manual;
  final endpoint = _text(hop, OptionKey.endpoint);
  final family = hop.choiceOf(OptionKey.ipFamily);
  final mtu = hop.valueOf(OptionKey.mtu);
  return {
    if (manual && endpoint.isNotEmpty) 'endpoint': endpoint else 'scan': true,
    if (family == OptionChoice.ipv4) 'ipv4': true,
    if (family == OptionChoice.ipv6) 'ipv6': true,
    if (mtu is int) 'mtu': mtu,
  };
}

Map<String, Object> _warp(ChainHop hop) {
  final license = _text(hop, OptionKey.license);
  return {
    'core': 'warp',
    ..._endpoint(hop),
    if (!_custom(hop) && license.isNotEmpty) 'license': license,
    if (hop.valueOf(OptionKey.obfuscate) == false) 'no_obfuscation': true,
    if (_custom(hop))
      'wireguard': {
        'private_key': _text(hop, OptionKey.privateKey),
        'peer_public_key': _text(hop, OptionKey.peerPublicKey),
        'address_v4': _text(hop, OptionKey.localAddressV4),
        if (_text(hop, OptionKey.localAddressV6).isNotEmpty)
          'address_v6': _text(hop, OptionKey.localAddressV6),
        if (_text(hop, OptionKey.reserved).isNotEmpty)
          'reserved': _text(hop, OptionKey.reserved),
      },
  };
}

Map<String, Object> _masque(ChainHop hop, {required bool connSwap}) {
  final sni = _text(hop, OptionKey.sni);
  return {
    'core': 'masque',
    ..._endpoint(hop),
    if (hop.choiceOf(OptionKey.transport) == OptionChoice.http2) 'http2': true,
    if (connSwap) ...{
      'conn_swap': true,
      'country': ?(hop.valueOf(OptionKey.exitCountry) as String?),
    },
    if (sni.isNotEmpty) 'sni': sni,
    if (_custom(hop))
      'masque': {
        'private_key': _text(hop, OptionKey.privateKey),
        'peer_public_key': _text(hop, OptionKey.peerPublicKey),
        'address_v4': _text(hop, OptionKey.localAddressV4),
        if (_text(hop, OptionKey.localAddressV6).isNotEmpty)
          'address_v6': _text(hop, OptionKey.localAddressV6),
      },
  };
}
