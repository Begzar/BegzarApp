import 'dart:convert';

import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';

/// The chain a tunnel was opened on, as the home screen names it.
///
/// A copy of what the chain was at the connect rather than a reference to it:
/// the user can rename, reorder or delete the chain while its tunnel is up,
/// and none of that changes what the tunnel runs through.
final class ConnectedChain {
  const ConnectedChain({
    required this.number,
    this.name = '',
    this.hops = const [],
  });

  /// [chain] as it stands in [profile]'s list.
  ConnectedChain.of(ScratchpadProfile profile, ScratchpadChain chain)
    : this(
        number: profile.chains.indexWhere((c) => c.id == chain.id) + 1,
        name: chain.name,
        hops: [for (final hop in chain.hops) hop.kind],
      );

  /// Its place in the user's list, counted from one, chains switched off
  /// included, so it is the place Scratchpad shows it in.
  final int number;

  /// What the user called it, or empty.
  final String name;
  final List<SourceKind> hops;

  String encode() => jsonEncode({
    'number': number,
    'name': name,
    'hops': [for (final hop in hops) hop.name],
  });

  /// What [encode] wrote, or null for anything else, a source this build does
  /// not know included.
  static ConnectedChain? decode(String? stored) {
    if (stored == null) return null;
    try {
      final json = jsonDecode(stored) as Map<String, dynamic>;
      return ConnectedChain(
        number: json['number'] as int,
        name: json['name'] as String,
        hops: [
          for (final hop in json['hops'] as List)
            SourceKind.values.byName(hop as String),
        ],
      );
    } catch (_) {
      return null;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is ConnectedChain &&
      other.number == number &&
      other.name == name &&
      other.hops.length == hops.length &&
      other.hops.indexed.every((hop) => hop.$2 == hops[hop.$1]);

  @override
  int get hashCode => Object.hash(number, name, Object.hashAll(hops));
}
