import 'package:begzar/modules/settings/domain/entities/dns_server.dart';
import 'package:begzar/modules/settings/domain/entities/proxy_exposure.dart';

/// Everything the settings screen lets the user decide.
///
/// This is the notifier's state as well as the repository's read-back: there
/// is nothing the screen shows that is not also what gets stored, so a second
/// state class beside it would only be a copy that can fall behind.
class SettingsPreferences {
  const SettingsPreferences({
    required this.exposure,
    this.adsBlock = false,
    this.appExclude = false,
    this.dns = DnsServer.fallback,
    this.secondaryDns,
  });

  /// Ask the engine to drop known ad and tracker hosts.
  final bool adsBlock;

  /// Android: let some apps stay off the tunnel.
  final bool appExclude;

  /// The resolver the engine is told to use.
  final DnsServer dns;

  /// The resolver as the engine receives it.
  String get dnsServer => dns.address;

  /// The resolver asked when [dns] does not answer; null when the user named
  /// none, which leaves [dns] the only one.
  final DnsServer? secondaryDns;

  /// [secondaryDns] as the engine receives it: empty when there is none.
  String get secondaryDnsServer => secondaryDns?.address ?? '';

  /// How the local proxy is exposed, and to whom.
  final ProxyExposure exposure;

  /// The preferences a platform starts with before storage is read.
  static SettingsPreferences initial({required bool systemProxySupported}) {
    return SettingsPreferences(
      exposure: ProxyExposure.initial(
        systemProxySupported: systemProxySupported,
      ),
    );
  }

  /// Both resolvers at once: a null [secondary] clears the one there was,
  /// which [copyWith] cannot tell apart from leaving it alone.
  SettingsPreferences withDns(DnsServer primary, DnsServer? secondary) {
    return SettingsPreferences(
      adsBlock: adsBlock,
      appExclude: appExclude,
      dns: primary,
      secondaryDns: secondary,
      exposure: exposure,
    );
  }

  SettingsPreferences copyWith({
    bool? adsBlock,
    bool? appExclude,
    DnsServer? dns,
    ProxyExposure? exposure,
  }) {
    return SettingsPreferences(
      adsBlock: adsBlock ?? this.adsBlock,
      appExclude: appExclude ?? this.appExclude,
      dns: dns ?? this.dns,
      secondaryDns: secondaryDns,
      exposure: exposure ?? this.exposure,
    );
  }
}
