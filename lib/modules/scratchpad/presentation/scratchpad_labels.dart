import 'package:begzar/l10n/app_localizations.dart';
import 'package:begzar/modules/scratchpad/domain/chain_rules.dart';
import 'package:begzar/modules/scratchpad/domain/entities/connected_chain.dart';
import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_option.dart';
import 'package:flutter/widgets.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

/// How each source reads and looks. Every switch here is exhaustive, so a new
/// [SourceKind], [OptionKey] or [OptionChoice] does not build until it is
/// named.
extension SourceKindLabels on SourceKind {
  String label(AppLocalizations l10n) => switch (this) {
    SourceKind.begzarPremium => l10n.sourceBegzarPremium,
    SourceKind.begzarFree => l10n.sourceBegzarFree,
    // Product names, the same in every language.
    SourceKind.warp => 'WARP',
    SourceKind.masque => 'MASQUE',
    SourceKind.psiphon => 'Psiphon',
  };

  String blurb(AppLocalizations l10n) => switch (this) {
    SourceKind.begzarPremium => l10n.sourceBegzarPremiumBlurb,
    SourceKind.begzarFree => l10n.sourceBegzarFreeBlurb,
    SourceKind.warp => l10n.sourceWarpBlurb,
    SourceKind.masque => l10n.sourceMasqueBlurb,
    SourceKind.psiphon => l10n.sourcePsiphonBlurb,
  };

  IconData get icon => switch (this) {
    SourceKind.begzarPremium => Iconsax.crown_1_copy,
    SourceKind.begzarFree => Iconsax.global_copy,
    SourceKind.warp => Iconsax.flash_1_copy,
    SourceKind.masque => Iconsax.mask_copy,
    SourceKind.psiphon => Iconsax.routing_2_copy,
  };
}

extension OptionKeyLabels on OptionKey {
  String label(AppLocalizations l10n) => switch (this) {
    OptionKey.serverPick => l10n.optionServerPick,
    OptionKey.location => l10n.optionLocation,
    OptionKey.protocol => l10n.optionProtocol,
    OptionKey.profile => l10n.optionProfile,
    OptionKey.license => l10n.optionLicense,
    OptionKey.privateKey => l10n.optionPrivateKey,
    OptionKey.peerPublicKey => l10n.optionPeerPublicKey,
    OptionKey.localAddressV4 => l10n.optionLocalAddressV4,
    OptionKey.localAddressV6 => l10n.optionLocalAddressV6,
    OptionKey.reserved => l10n.optionReserved,
    OptionKey.transport => l10n.optionTransport,
    OptionKey.endpointMode => l10n.optionEndpointMode,
    OptionKey.endpoint => l10n.optionEndpoint,
    OptionKey.ipFamily => l10n.optionIpFamily,
    OptionKey.sni => l10n.optionSni,
    OptionKey.obfuscate => l10n.optionObfuscate,
    OptionKey.mtu => l10n.optionMtu,
    OptionKey.exitCountry => l10n.optionExitCountry,
    OptionKey.connSwap => l10n.optionConnSwap,
  };
}

extension OptionChoiceLabels on OptionChoice {
  String label(AppLocalizations l10n) => switch (this) {
    OptionChoice.fastest => l10n.choiceFastest,
    OptionChoice.random => l10n.choiceRandom,
    OptionChoice.lastUsed => l10n.choiceLastUsed,
    OptionChoice.location => l10n.choiceLocation,
    OptionChoice.anyProtocol => l10n.choiceAnyProtocol,
    OptionChoice.appDefault => l10n.choiceAppDefault,
    OptionChoice.custom => l10n.choiceCustom,
    OptionChoice.autoScan => l10n.choiceAutoScan,
    OptionChoice.manual => l10n.choiceManual,
    OptionChoice.auto => l10n.choiceAuto,
    // Protocol names, the same in every language.
    OptionChoice.vless => 'VLESS',
    OptionChoice.vmess => 'VMess',
    OptionChoice.trojan => 'Trojan',
    OptionChoice.shadowsocks => 'Shadowsocks',
    OptionChoice.ipv4 => 'IPv4',
    OptionChoice.ipv6 => 'IPv6',
    OptionChoice.http3 => 'HTTP/3',
    OptionChoice.http2 => 'HTTP/2',
  };

  IconData get icon => switch (this) {
    OptionChoice.fastest => Iconsax.flash_copy,
    OptionChoice.random => Iconsax.shuffle_copy,
    OptionChoice.lastUsed => Iconsax.clock_copy,
    OptionChoice.location => Iconsax.map_1_copy,
    OptionChoice.anyProtocol => Iconsax.category_copy,
    OptionChoice.vless ||
    OptionChoice.vmess ||
    OptionChoice.trojan ||
    OptionChoice.shadowsocks => Iconsax.code_copy,
    OptionChoice.appDefault => Iconsax.verify_copy,
    OptionChoice.custom => Iconsax.edit_2_copy,
    OptionChoice.autoScan => Iconsax.radar_2_copy,
    OptionChoice.manual => Iconsax.location_copy,
    OptionChoice.auto => Iconsax.autobrightness_copy,
    OptionChoice.ipv4 || OptionChoice.ipv6 => Iconsax.hierarchy_copy,
    OptionChoice.http3 => Iconsax.flash_circle_copy,
    OptionChoice.http2 => Iconsax.link_21_copy,
  };
}

extension TextKindHints on TextKind {
  /// What a value looks like. Examples rather than copy, so they are not
  /// translated.
  String? get example => switch (this) {
    TextKind.plain => '0, 0, 0',
    TextKind.key => 'base64',
    TextKind.endpoint => '162.159.198.1:443',
    TextKind.address => '172.16.0.2/32',
    TextKind.host => 'www.example.com',
  };

  IconData? get icon => switch (this) {
    TextKind.plain => null,
    TextKind.key => Iconsax.key_copy,
    TextKind.endpoint => Iconsax.location_copy,
    TextKind.address => Iconsax.hierarchy_copy,
    TextKind.host => Iconsax.global_copy,
  };

  TextInputType get keyboard => switch (this) {
    TextKind.endpoint || TextKind.address => TextInputType.url,
    TextKind.host => TextInputType.url,
    TextKind.key || TextKind.plain => TextInputType.visiblePassword,
  };
}

extension ChainIssueLabels on ChainIssue {
  String label(AppLocalizations l10n, ChainLimits limits) => switch (this) {
    ChainIssue.empty => l10n.scratchpadIssueEmpty,
    ChainIssue.tooManyTunnels => l10n.scratchpadTooManyTunnels(
      limits.maxTunnelHops,
    ),
    ChainIssue.incompleteHop => l10n.scratchpadIssueIncomplete,
    ChainIssue.twoPsiphon => l10n.scratchpadOnePsiphon,
    ChainIssue.udpInsidePsiphon => l10n.scratchpadIssueUdpInsidePsiphon,
  };
}

extension AddHopRefusalLabels on AddHopRefusal {
  String label(AppLocalizations l10n, ChainLimits limits) => switch (this) {
    AddHopRefusal.chainFull => l10n.scratchpadAddHopFull(maxChainHops),
    AddHopRefusal.tooManyTunnels => l10n.scratchpadTooManyTunnels(
      limits.maxTunnelHops,
    ),
    AddHopRefusal.onePsiphon => l10n.scratchpadOnePsiphon,
    AddHopRefusal.warpInsidePsiphon => l10n.scratchpadWarpInsidePsiphon,
  };
}

/// [code]'s flag: its two letters as regional indicator symbols, which a
/// font with flags draws as one. Where none does, Windows' among them, the
/// letters show instead, which still name the country.
String flagEmoji(String code) => String.fromCharCodes(
  code.toUpperCase().codeUnits.map((c) => 0x1F1E6 + c - 0x41),
);

/// A country's name in the app's language, or its code when it has none.
String countryLabel(AppLocalizations l10n, String? code) =>
    code == null ? l10n.countryAutomatic : l10n.countryName(code);

/// The chain's own name, or one read off its hops: "Begzar Free → WARP".
String chainTitle(AppLocalizations l10n, ScratchpadChain chain) {
  if (chain.name.isNotEmpty) return chain.name;
  if (chain.hops.isEmpty) return l10n.scratchpadEmptyChainName;
  return _hopNames(l10n, chain.hops.map((h) => h.kind));
}

/// The same for the chain a tunnel runs through.
String connectedChainTitle(AppLocalizations l10n, ConnectedChain chain) =>
    chain.name.isNotEmpty ? chain.name : _hopNames(l10n, chain.hops);

String _hopNames(AppLocalizations l10n, Iterable<SourceKind> hops) =>
    hops.map((kind) => kind.label(l10n)).join('  →  ');

/// What a hop's card says under its name: the choices its source marks for
/// the summary, the endpoint typed in place of a scan.
String hopSummary(AppLocalizations l10n, ScratchpadChain chain, int index) {
  final hop = chain.hops[index];
  final parts = <String>[];
  for (final option in optionsInChain(chain, index)) {
    if (option is ToggleOption && option.inSummary) {
      if (hop.valueOf(option.key) == true) parts.add(option.key.label(l10n));
      continue;
    }
    if (option is CountryOption && option.inSummary) {
      final code = hop.valueOf(option.key) as String?;
      // Automatic says nothing the option it hangs on has not.
      if (code == null && option.visibleWhen != null) continue;
      parts.add(
        code == null
            ? countryLabel(l10n, code)
            : '${flagEmoji(code)} ${countryLabel(l10n, code)}',
      );
      continue;
    }
    if (option is ChoiceOption && option.inSummary) {
      final choice = hop.choiceOf(option.key);
      if (choice == OptionChoice.manual) {
        final endpoint = (hop.valueOf(OptionKey.endpoint) as String?) ?? '';
        parts.add(endpoint.isEmpty ? choice!.label(l10n) : endpoint);
      } else if (choice == OptionChoice.location) {
        // Where it goes, once picked: that is what the card is read for.
        final location = hop.valueOf(OptionKey.location);
        parts.add(
          location is ServerLocation ? location.name : choice!.label(l10n),
        );
      } else if (choice != null) {
        parts.add(choice.label(l10n));
      }
    }
  }
  return parts.join(' · ');
}

/// Where a hop sits on the path.
String hopRole(AppLocalizations l10n, int index, int count) {
  if (count == 1) return l10n.scratchpadHopOnly;
  if (index == 0) return l10n.scratchpadHopEntry;
  if (index == count - 1) return l10n.scratchpadHopExit;
  return l10n.scratchpadHopMiddle(index + 1);
}
