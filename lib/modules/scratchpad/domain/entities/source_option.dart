/// What a source can be told, described rather than drawn, so one editor
/// renders every source's options and a new source needs no screen of its own.
library;

/// Every option any source takes. One name per meaning: WARP and MASQUE both
/// have a [peerPublicKey], and it is labelled once.
enum OptionKey {
  serverPick,
  location,
  protocol,
  profile,
  license,
  privateKey,
  peerPublicKey,
  localAddressV4,
  localAddressV6,
  reserved,
  transport,
  endpointMode,
  endpoint,
  ipFamily,
  sni,
  obfuscate,
  mtu,
  exitCountry,
  connSwap,
}

/// Every value a choice can take.
enum OptionChoice {
  fastest,
  random,
  lastUsed,
  location,
  anyProtocol,
  vless,
  vmess,
  trojan,
  shadowsocks,
  appDefault,
  custom,
  autoScan,
  manual,
  auto,
  ipv4,
  ipv6,
  http3,
  http2,
}

/// What kind of text a field holds, which decides its keyboard and hint.
enum TextKind { plain, key, endpoint, address, host }

/// Shows an option only while another is shown and holds a given value: a
/// custom profile's keys are asked only once the profile is custom.
final class OptionCondition {
  const OptionCondition(this.key, this.equals);

  final OptionKey key;
  final Object equals;
}

sealed class SourceOption {
  const SourceOption(this.key, {this.visibleWhen});

  final OptionKey key;
  final OptionCondition? visibleWhen;

  /// What the option holds until it is set; null leaves it to the engine.
  Object? get defaultValue;
}

/// One of a fixed set. [inSummary] puts the chosen value on the hop's card.
final class ChoiceOption extends SourceOption {
  const ChoiceOption(
    super.key, {
    required this.choices,
    required this.defaultChoice,
    this.inSummary = false,
    super.visibleWhen,
  });

  final List<OptionChoice> choices;
  final OptionChoice defaultChoice;
  final bool inSummary;

  @override
  Object get defaultValue => defaultChoice;
}

final class ToggleOption extends SourceOption {
  const ToggleOption(
    super.key, {
    this.defaultOn = false,
    this.inSummary = false,
    super.visibleWhen,
  });

  final bool defaultOn;

  /// Names the option on the hop's card while it is on.
  final bool inSummary;

  @override
  Object get defaultValue => defaultOn;
}

/// Free text. A [required] field left empty keeps the chain from running.
final class TextOption extends SourceOption {
  const TextOption(
    super.key, {
    this.kind = TextKind.plain,
    this.required = false,
    super.visibleWhen,
  });

  final TextKind kind;
  final bool required;

  @override
  Object get defaultValue => '';
}

/// One of the subscription's server locations, picked from the list the
/// server sends rather than from a set this file can name. Its value is a
/// [ServerLocation]; until one is picked the hop cannot run.
final class LocationOption extends SourceOption {
  const LocationOption(super.key, {super.visibleWhen});

  @override
  Object? get defaultValue => null;
}

/// A server location a hop is held to: the server's own id, which is what
/// is matched on a connect, and its name and flag, so the hop can say where
/// it goes without asking the server.
final class ServerLocation {
  const ServerLocation({required this.id, required this.name, this.flagCode});

  final String id;
  final String name;

  /// Two letters, lowercased; null when the server sends no country.
  final String? flagCode;

  @override
  bool operator ==(Object other) => other is ServerLocation && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// A country, by its two-letter code, lowercased, out of [codes]. Unset
/// leaves the pick to the source: Psiphon's exit, which it chooses from the
/// servers it reaches best.
final class CountryOption extends SourceOption {
  const CountryOption(
    super.key, {
    required this.codes,
    this.inSummary = false,
    super.visibleWhen,
  });

  final List<String> codes;
  final bool inSummary;

  @override
  Object? get defaultValue => null;
}

/// A whole number in [min]..[max]. With no [defaultNumber] it is left unset
/// until the user types one, and the engine picks: an MTU, which inside
/// another tunnel the engine sizes to fit.
final class NumberOption extends SourceOption {
  const NumberOption(
    super.key, {
    required this.min,
    required this.max,
    this.defaultNumber,
    super.visibleWhen,
  });

  final int min;
  final int max;
  final int? defaultNumber;

  @override
  Object? get defaultValue => defaultNumber;

  int clamp(int value) => value.clamp(min, max);
}
