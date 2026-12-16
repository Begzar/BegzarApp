import 'package:begzar/modules/scratchpad/domain/entities/source_option.dart';

/// The engine core that carries a hop. A hop is configuration; the core is
/// what runs it. A new protocol family (Outline, say) is a new core here and a
/// new [SourceKind] below, and nothing else in the domain changes.
enum EngineCore { xray, warp, masque, psiphon }

/// Where a hop's servers come from.
enum SourceOrigin {
  /// Fetched from Begzar's backend on every connect, never stored.
  begzar,

  /// Needs no server of Begzar's: the app's own identity, or one the user
  /// pasted.
  serverless,
}

const _xrayProtocols = ChoiceOption(
  OptionKey.protocol,
  choices: [
    OptionChoice.anyProtocol,
    OptionChoice.vless,
    OptionChoice.vmess,
    OptionChoice.trojan,
    OptionChoice.shadowsocks,
  ],
  defaultChoice: OptionChoice.anyProtocol,
  inSummary: true,
);

const _locationOnly = OptionCondition(
  OptionKey.serverPick,
  OptionChoice.location,
);

const _customOnly = OptionCondition(OptionKey.profile, OptionChoice.custom);
const _defaultOnly = OptionCondition(
  OptionKey.profile,
  OptionChoice.appDefault,
);
const _manualOnly = OptionCondition(
  OptionKey.endpointMode,
  OptionChoice.manual,
);

const _http3Only = OptionCondition(OptionKey.transport, OptionChoice.http3);
const _connSwapOnly = OptionCondition(OptionKey.connSwap, true);

const _profile = ChoiceOption(
  OptionKey.profile,
  choices: [OptionChoice.appDefault, OptionChoice.custom],
  defaultChoice: OptionChoice.appDefault,
  inSummary: true,
);

const _endpointMode = ChoiceOption(
  OptionKey.endpointMode,
  choices: [OptionChoice.autoScan, OptionChoice.manual],
  defaultChoice: OptionChoice.autoScan,
  inSummary: true,
);

const _endpoint = TextOption(
  OptionKey.endpoint,
  kind: TextKind.endpoint,
  required: true,
  visibleWhen: _manualOnly,
);

/// The exits Psiphon's network offers, as it publishes them.
const psiphonExitCountries = [
  'at', 'au', 'be', 'bg', 'ca', 'ch', 'cz', 'de', 'dk', 'ee', //
  'es', 'fi', 'fr', 'gb', 'hu', 'ie', 'in', 'it', 'jp', 'lv', //
  'nl', 'no', 'pl', 'ro', 'rs', 'se', 'sg', 'sk', 'us',
];

/// A place traffic can go through. Each kind declares what it runs on and
/// what it can be told; the editor, the summary on a hop's card and the chain
/// rules all read from this, so adding a kind is adding a value here.
enum SourceKind {
  begzarPremium(
    core: EngineCore.xray,
    origin: SourceOrigin.begzar,
    requiresPremium: true,
    options: [
      ChoiceOption(
        OptionKey.serverPick,
        choices: [
          OptionChoice.fastest,
          OptionChoice.random,
          OptionChoice.lastUsed,
          OptionChoice.location,
        ],
        defaultChoice: OptionChoice.fastest,
        inSummary: true,
      ),
      LocationOption(OptionKey.location, visibleWhen: _locationOnly),
      _xrayProtocols,
    ],
  ),
  begzarFree(
    core: EngineCore.xray,
    origin: SourceOrigin.begzar,
    options: [
      ChoiceOption(
        OptionKey.serverPick,
        choices: [OptionChoice.fastest, OptionChoice.random],
        defaultChoice: OptionChoice.fastest,
        inSummary: true,
      ),
      _xrayProtocols,
    ],
  ),
  warp(
    core: EngineCore.warp,
    origin: SourceOrigin.serverless,
    options: [
      _profile,
      TextOption(
        OptionKey.license,
        kind: TextKind.key,
        visibleWhen: _defaultOnly,
      ),
      TextOption(
        OptionKey.privateKey,
        kind: TextKind.key,
        required: true,
        visibleWhen: _customOnly,
      ),
      TextOption(
        OptionKey.peerPublicKey,
        kind: TextKind.key,
        required: true,
        visibleWhen: _customOnly,
      ),
      TextOption(
        OptionKey.localAddressV4,
        kind: TextKind.address,
        required: true,
        visibleWhen: _customOnly,
      ),
      TextOption(
        OptionKey.localAddressV6,
        kind: TextKind.address,
        visibleWhen: _customOnly,
      ),
      TextOption(
        OptionKey.reserved,
        kind: TextKind.plain,
        visibleWhen: _customOnly,
      ),
      _endpointMode,
      _endpoint,
      ChoiceOption(
        OptionKey.ipFamily,
        choices: [OptionChoice.auto, OptionChoice.ipv4, OptionChoice.ipv6],
        defaultChoice: OptionChoice.auto,
      ),
      ToggleOption(OptionKey.obfuscate, defaultOn: true),
      NumberOption(OptionKey.mtu, min: 1280, max: 1500),
    ],
  ),
  masque(
    core: EngineCore.masque,
    origin: SourceOrigin.serverless,
    options: [
      _profile,
      TextOption(
        OptionKey.privateKey,
        kind: TextKind.key,
        required: true,
        visibleWhen: _customOnly,
      ),
      TextOption(
        OptionKey.peerPublicKey,
        kind: TextKind.key,
        required: true,
        visibleWhen: _customOnly,
      ),
      TextOption(
        OptionKey.localAddressV4,
        kind: TextKind.address,
        required: true,
        visibleWhen: _customOnly,
      ),
      TextOption(
        OptionKey.localAddressV6,
        kind: TextKind.address,
        visibleWhen: _customOnly,
      ),
      ChoiceOption(
        OptionKey.transport,
        choices: [OptionChoice.http3, OptionChoice.http2],
        defaultChoice: OptionChoice.http3,
        inSummary: true,
      ),
      // Offered only where the chain leaves room for it; see connSwapFits.
      ToggleOption(
        OptionKey.connSwap,
        defaultOn: true,
        inSummary: true,
        visibleWhen: _http3Only,
      ),
      CountryOption(
        OptionKey.exitCountry,
        codes: psiphonExitCountries,
        inSummary: true,
        visibleWhen: _connSwapOnly,
      ),
      _endpointMode,
      _endpoint,
      ChoiceOption(
        OptionKey.ipFamily,
        choices: [OptionChoice.ipv4, OptionChoice.ipv6],
        defaultChoice: OptionChoice.ipv4,
      ),
      TextOption(OptionKey.sni, kind: TextKind.host),
      NumberOption(OptionKey.mtu, min: 1280, max: 1500),
    ],
  ),

  /// Psiphon's own network of servers. It needs nothing from the user; the
  /// exit country is a preference, and unset Psiphon picks the one it
  /// reaches best.
  psiphon(
    core: EngineCore.psiphon,
    origin: SourceOrigin.serverless,
    options: [
      CountryOption(
        OptionKey.exitCountry,
        codes: psiphonExitCountries,
        inSummary: true,
      ),
    ],
  );

  const SourceKind({
    required this.core,
    required this.origin,
    required this.options,
    this.requiresPremium = false,
  });

  final EngineCore core;
  final SourceOrigin origin;
  final List<SourceOption> options;

  /// Only a signed-in subscriber can connect through it. The server decides
  /// that on every connect; this only says so in advance.
  final bool requiresPremium;

  SourceOption? option(OptionKey key) {
    for (final o in options) {
      if (o.key == key) return o;
    }
    return null;
  }
}
