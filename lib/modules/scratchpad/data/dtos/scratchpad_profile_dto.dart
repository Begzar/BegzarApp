import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_option.dart';

/// The stored form of a Scratchpad profile.
///
/// Every name is written as the enum's own, and read back leniently: a
/// source, option or choice this build does not know (one a newer build
/// wrote) is dropped rather than failing the whole profile, and a value of
/// the wrong shape falls back to the option's default.
abstract final class ScratchpadProfileDto {
  static const version = 1;

  static Map<String, Object?> toJson(ScratchpadProfile profile) => {
    'version': version,
    'enabled': profile.enabled,
    'traffic': {
      'inbound': profile.traffic.inbound.name,
      'dns': profile.traffic.dns.name,
      'udp': profile.traffic.udp.name,
      'sniffing': profile.traffic.sniffing,
      'fallback': profile.traffic.fallback.name,
    },
    'chains': [
      for (final chain in profile.chains)
        {
          'id': chain.id,
          'name': chain.name,
          'enabled': chain.enabled,
          'hops': [
            for (final hop in chain.hops)
              {
                'id': hop.id,
                'kind': hop.kind.name,
                'values': {
                  for (final MapEntry(:key, :value) in hop.values.entries)
                    key.name: switch (value) {
                      OptionChoice() => value.name,
                      ServerLocation() => {
                        'id': value.id,
                        'name': value.name,
                        'flag': ?value.flagCode,
                      },
                      _ => value,
                    },
                },
              },
          ],
        },
    ],
  };

  static ScratchpadProfile fromJson(Map<String, Object?> json) {
    final traffic = _map(json['traffic']);
    return ScratchpadProfile(
      enabled: json['enabled'] == true,
      traffic: TrafficPlan(
        inbound: _enum(InboundMode.values, traffic['inbound'], InboundMode.tun),
        dns: _enum(DnsRoute.values, traffic['dns'], DnsRoute.throughChain),
        udp: _enum(UdpPolicy.values, traffic['udp'], UdpPolicy.allow),
        sniffing: traffic['sniffing'] != false,
        fallback: _enum(
          FallbackPolicy.values,
          traffic['fallback'],
          FallbackPolicy.nextChain,
        ),
      ),
      chains: [for (final raw in _list(json['chains'])) ?_chain(_map(raw))],
    );
  }

  static ScratchpadChain? _chain(Map<String, Object?> json) {
    final id = json['id'];
    if (id is! String || id.isEmpty) return null;
    return ScratchpadChain(
      id: id,
      name: json['name'] is String ? json['name']! as String : '',
      enabled: json['enabled'] != false,
      hops: [for (final raw in _list(json['hops'])) ?_hop(_map(raw))],
    );
  }

  static ChainHop? _hop(Map<String, Object?> json) {
    final id = json['id'];
    final kind = SourceKind.values.asNameMap()[json['kind']];
    if (id is! String || kind == null) return null;
    final values = <OptionKey, Object>{};
    for (final MapEntry(:key, :value) in _map(json['values']).entries) {
      final optionKey = OptionKey.values.asNameMap()[key];
      final option = optionKey == null ? null : kind.option(optionKey);
      final read = option == null ? null : _value(option, value);
      if (read != null) values[optionKey!] = read;
    }
    return ChainHop(id: id, kind: kind, values: values);
  }

  static Object? _value(SourceOption option, Object? value) => switch (option) {
    ChoiceOption(:final choices) => switch (value) {
      final String name when choices.any((c) => c.name == name) =>
        OptionChoice.values.byName(name),
      _ => null,
    },
    ToggleOption() => value is bool ? value : null,
    TextOption() => value is String ? value : null,
    NumberOption() => value is int ? option.clamp(value) : null,
    CountryOption(:final codes) =>
      value is String && codes.contains(value) ? value : null,
    LocationOption() => switch (value) {
      {'id': final String id, 'name': final String name} => ServerLocation(
        id: id,
        name: name,
        flagCode: value['flag'] is String ? value['flag']! as String : null,
      ),
      _ => null,
    },
  };

  static T _enum<T extends Enum>(List<T> values, Object? name, T fallback) =>
      values.asNameMap()[name] ?? fallback;

  static Map<String, Object?> _map(Object? value) =>
      value is Map ? value.cast<String, Object?>() : const {};

  static List<Object?> _list(Object? value) => value is List ? value : const [];
}
