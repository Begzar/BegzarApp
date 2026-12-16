import 'dart:convert';

import 'package:begzar/l10n/gen/app_localizations_en.dart';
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
    ChainHop(id: kind.name, kind: kind, values: values);

ScratchpadChain _chain(List<ChainHop> hops) =>
    ScratchpadChain(id: 'c', hops: hops);

const _h2 = {OptionKey.transport: OptionChoice.http2};

/// A conn swap: on unless switched off, where the chain leaves room for it,
/// and neither shown nor sent anywhere else.
void main() {
  final masque = _hop(SourceKind.masque);

  Iterable<OptionKey> shown(ScratchpadChain chain) =>
      optionsInChain(chain, 0).map((o) => o.key);

  test('on by default for MASQUE over HTTP/3 from this device', () {
    for (final hops in [
      [masque],
      [masque, _hop(SourceKind.begzarFree)],
      [masque, _hop(SourceKind.warp)],
      [masque, _hop(SourceKind.masque, _h2)],
      [masque, _hop(SourceKind.begzarFree), masque],
    ]) {
      expect(usesConnSwap(_chain(hops)), isTrue, reason: '$hops');
      expect(
        shown(_chain(hops)),
        containsAll([OptionKey.connSwap, OptionKey.exitCountry]),
      );
    }
  });

  test('not used or offered where it cannot run', () {
    for (final hops in [
      [_hop(SourceKind.masque, _h2)],
      [
        _hop(SourceKind.masque, {OptionKey.ipFamily: OptionChoice.ipv6}),
      ],
      [masque, _hop(SourceKind.psiphon)],
      [masque, masque],
      [masque, _hop(SourceKind.warp), masque],
      [_hop(SourceKind.warp), masque],
    ]) {
      final chain = _chain(hops);
      expect(usesConnSwap(chain), isFalse, reason: '$hops');
      for (var i = 0; i < hops.length; i++) {
        if (hops[i].kind == SourceKind.psiphon) continue;
        final keys = optionsInChain(chain, i).map((o) => o.key);
        expect(keys, isNot(contains(OptionKey.connSwap)));
        expect(keys, isNot(contains(OptionKey.exitCountry)));
      }
    }
  });

  test("a Psiphon hop keeps its own exit country", () {
    final chain = _chain([_hop(SourceKind.psiphon)]);
    expect(shown(chain), [OptionKey.exitCountry]);
  });

  test('switched off, it is not used and its country is not asked', () {
    final chain = _chain([
      _hop(SourceKind.masque, {OptionKey.connSwap: false}),
    ]);
    expect(usesConnSwap(chain), isFalse);
    expect(shown(chain), contains(OptionKey.connSwap));
    expect(shown(chain), isNot(contains(OptionKey.exitCountry)));
  });

  test('the payload asks for it, with the country once one is picked', () {
    Object? hopOf(ChainHop hop, {required bool connSwap}) {
      final payload = chainEnginePayload(
        ChainPlan(
          chain: _chain([hop]),
          hops: [TunnelHop(hop)],
          traffic: const TrafficPlan(),
          connSwap: connSwap,
        ),
        dnsServer: '',
        forwardTunnelDns: false,
      );
      return ((jsonDecode(payload) as Map)['hops'] as List).single;
    }

    final german = masque.withValue(OptionKey.exitCountry, 'de');
    expect(hopOf(masque, connSwap: true), {
      'core': 'masque',
      'scan': true,
      'ipv4': true,
      'conn_swap': true,
    });
    expect(hopOf(german, connSwap: true), containsPair('country', 'de'));
    expect((hopOf(german, connSwap: false)! as Map).keys, [
      'core',
      'scan',
      'ipv4',
    ]);
  });

  test('the choice is stored, and the card names it', () {
    final l10n = AppLocalizationsEn();
    final chain = _chain([
      _hop(SourceKind.masque, {
        OptionKey.connSwap: true,
        OptionKey.exitCountry: 'de',
      }),
    ]);
    final read = ScratchpadProfileDto.fromJson(
      (jsonDecode(
                jsonEncode(
                  ScratchpadProfileDto.toJson(
                    ScratchpadProfile(chains: [chain]),
                  ),
                ),
              )
              as Map)
          .cast(),
    ).chains.single;
    expect(read.hops.single.values, chain.hops.single.values);
    expect(
      hopSummary(l10n, chain, 0),
      allOf(contains('Conn swap'), contains('Germany')),
    );
  });
}
