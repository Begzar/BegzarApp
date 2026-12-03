import 'dart:convert';

import 'package:begzar/modules/scratchpad/data/dtos/scratchpad_profile_dto.dart';
import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_option.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a profile reads back as it was written', () {
    const profile = ScratchpadProfile(
      enabled: true,
      traffic: TrafficPlan(
        inbound: InboundMode.proxy,
        dns: DnsRoute.direct,
        udp: UdpPolicy.block,
        sniffing: false,
        fallback: FallbackPolicy.stop,
      ),
      chains: [
        ScratchpadChain(
          id: 'c',
          name: 'Mine',
          enabled: false,
          hops: [
            ChainHop(
              id: 'h',
              kind: SourceKind.warp,
              values: {
                OptionKey.profile: OptionChoice.custom,
                OptionKey.privateKey: 'k',
                OptionKey.obfuscate: false,
                OptionKey.mtu: 1400,
              },
            ),
            ChainHop(
              id: 'p',
              kind: SourceKind.begzarPremium,
              values: {
                OptionKey.serverPick: OptionChoice.location,
                OptionKey.location: ServerLocation(
                  id: '7',
                  name: 'Germany',
                  flagCode: 'de',
                ),
              },
            ),
          ],
        ),
      ],
    );
    final json = jsonDecode(jsonEncode(ScratchpadProfileDto.toJson(profile)));
    final back = ScratchpadProfileDto.fromJson(json as Map<String, Object?>);
    expect(
      ScratchpadProfileDto.toJson(back),
      ScratchpadProfileDto.toJson(profile),
    );
  });

  test('what this build does not know is dropped, not fatal', () {
    final back = ScratchpadProfileDto.fromJson({
      'enabled': true,
      'traffic': {'inbound': 'carrier-pigeon'},
      'chains': [
        {
          'id': 'c',
          'hops': [
            {'id': 'a', 'kind': 'outline'},
            {
              'id': 'b',
              'kind': 'masque',
              'values': {
                'transport': 'http9',
                'mtu': 99999,
                'teleport': true,
                'sni': 42,
              },
            },
          ],
        },
        {'name': 'no id'},
      ],
    });
    expect(back.traffic.inbound, InboundMode.tun);
    final hops = back.chains.single.hops;
    expect(hops.single.kind, SourceKind.masque);
    expect(hops.single.choiceOf(OptionKey.transport), OptionChoice.http3);
    expect(hops.single.valueOf(OptionKey.mtu), 1500);
    expect(hops.single.valueOf(OptionKey.sni), '');
  });
}
