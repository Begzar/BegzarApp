import 'dart:convert';

import 'package:begzar/modules/begzar_core/domain/entities/proxy_config_entity.dart';
import 'package:begzar/modules/connection/data/datasources/chain_engine_payload.dart';
import 'package:begzar/modules/scratchpad/data/dtos/scratchpad_profile_dto.dart';
import 'package:begzar/modules/scratchpad/domain/chain_rules.dart';
import 'package:begzar/modules/scratchpad/domain/entities/chain_plan.dart';
import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_option.dart';
import 'package:begzar/modules/scratchpad/presentation/scratchpad_labels.dart';
import 'package:flutter_test/flutter_test.dart';

ChainHop _hop(SourceKind kind, [Map<OptionKey, Object> values = const {}]) =>
    ChainHop(id: '${kind.name}${values.length}', kind: kind, values: values);

ScratchpadChain _chain(List<ChainHop> hops) =>
    ScratchpadChain(id: 'c', hops: hops);

const _h2 = {OptionKey.transport: OptionChoice.http2};

void main() {
  group('chain rules', () {
    test('Psiphon runs alone, after a server or inside WARP and MASQUE', () {
      for (final hops in [
        [_hop(SourceKind.psiphon)],
        [_hop(SourceKind.begzarFree), _hop(SourceKind.psiphon)],
        [_hop(SourceKind.warp), _hop(SourceKind.psiphon)],
        [_hop(SourceKind.masque), _hop(SourceKind.psiphon)],
        [_hop(SourceKind.psiphon), _hop(SourceKind.begzarFree)],
        [_hop(SourceKind.psiphon), _hop(SourceKind.masque, _h2)],
      ]) {
        expect(chainIssues(_chain(hops)), isEmpty, reason: '$hops');
      }
    });

    test('nothing that needs UDP may come after Psiphon', () {
      for (final hops in [
        [_hop(SourceKind.psiphon), _hop(SourceKind.warp)],
        [_hop(SourceKind.psiphon), _hop(SourceKind.masque)],
        [
          _hop(SourceKind.psiphon),
          _hop(SourceKind.begzarFree),
          _hop(SourceKind.warp),
        ],
      ]) {
        expect(chainIssues(_chain(hops)), [
          ChainIssue.udpInsidePsiphon,
        ], reason: '$hops');
      }
    });

    test('a chain holds one Psiphon hop', () {
      final chain = _chain([
        _hop(SourceKind.psiphon),
        _hop(SourceKind.psiphon, {OptionKey.exitCountry: 'de'}),
      ]);
      expect(chainIssues(chain), [ChainIssue.twoPsiphon]);
      expect(
        addHopRefusal(_chain([_hop(SourceKind.psiphon)]), SourceKind.psiphon),
        AddHopRefusal.onePsiphon,
      );
    });

    test('WARP is refused after Psiphon, MASQUE is not', () {
      final chain = _chain([_hop(SourceKind.psiphon)]);
      expect(
        addHopRefusal(chain, SourceKind.warp),
        AddHopRefusal.warpInsidePsiphon,
      );
      expect(addHopRefusal(chain, SourceKind.masque), isNull);
      expect(addHopRefusal(chain, SourceKind.begzarFree), isNull);
    });

    test('Psiphon counts against the iOS tunnel limit', () {
      final chain = _chain([_hop(SourceKind.warp), _hop(SourceKind.masque)]);
      expect(
        addHopRefusal(chain, SourceKind.psiphon, limits: ChainLimits.apple),
        AddHopRefusal.tooManyTunnels,
      );
    });
  });

  group('payload', () {
    String encode(List<PlannedHop> hops) => chainEnginePayload(
      ChainPlan(
        chain: const ScratchpadChain(id: 'c'),
        hops: hops,
        traffic: const TrafficPlan(),
      ),
      dnsServer: '1.1.1.1',
      forwardTunnelDns: false,
    );

    test('Psiphon carries its country, and none when left automatic', () {
      const server = ProxyConfigEntity(url: 'vless://a@1.1.1.1:443', name: 's');
      final json =
          jsonDecode(
                encode([
                  TunnelHop(_hop(SourceKind.psiphon)),
                  ServerHop(_hop(SourceKind.begzarFree), server),
                  TunnelHop(
                    _hop(SourceKind.psiphon, {OptionKey.exitCountry: 'nl'}),
                  ),
                ]),
              )
              as Map<String, Object?>;
      expect(json['hops'], [
        {'core': 'psiphon'},
        {'core': 'xray', 'link': server.url},
        {'core': 'psiphon', 'country': 'nl'},
      ]);
    });
  });

  group('storage', () {
    ChainHop roundTrip(ChainHop hop) {
      final profile = ScratchpadProfile(
        chains: [
          ScratchpadChain(id: 'c', hops: [hop]),
        ],
      );
      final json =
          jsonDecode(jsonEncode(ScratchpadProfileDto.toJson(profile)))
              as Map<String, Object?>;
      return ScratchpadProfileDto.fromJson(json).chains.single.hops.single;
    }

    test('a picked country reads back', () {
      final hop = roundTrip(
        _hop(SourceKind.psiphon, {OptionKey.exitCountry: 'de'}),
      );
      expect(hop.kind, SourceKind.psiphon);
      expect(hop.valueOf(OptionKey.exitCountry), 'de');
    });

    test('a country Psiphon does not offer reads back as automatic', () {
      final hop = roundTrip(
        _hop(SourceKind.psiphon, {OptionKey.exitCountry: 'zz'}),
      );
      expect(hop.valueOf(OptionKey.exitCountry), isNull);
    });
  });

  test('every exit Psiphon offers has a flag', () {
    expect(flagEmoji('de'), '\u{1F1E9}\u{1F1EA}');
    expect(flagEmoji('gb'), '\u{1F1EC}\u{1F1E7}');
    for (final code in psiphonExitCountries) {
      expect(flagEmoji(code).runes, hasLength(2), reason: code);
    }
  });
}
