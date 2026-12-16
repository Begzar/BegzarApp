import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_option.dart';

/// One step of a chain: a source, and what it was told. Values not set read
/// as the option's default, so a hop added a moment ago is already complete
/// unless it asks for something only the user knows.
final class ChainHop {
  const ChainHop({
    required this.id,
    required this.kind,
    this.values = const {},
  });

  final String id;
  final SourceKind kind;
  final Map<OptionKey, Object> values;

  Object? valueOf(OptionKey key) =>
      values[key] ?? kind.option(key)?.defaultValue;

  OptionChoice? choiceOf(OptionKey key) => switch (valueOf(key)) {
    final OptionChoice c => c,
    _ => null,
  };

  /// Whether [option] applies given the hop's other choices.
  bool shows(SourceOption option) {
    final when = option.visibleWhen;
    if (when == null) return true;
    if (valueOf(when.key) != when.equals) return false;
    final other = kind.option(when.key);
    return other == null || shows(other);
  }

  Iterable<SourceOption> get visibleOptions => kind.options.where(shows);

  /// The hop with [key] set to [value], or back to its default when [value]
  /// is null.
  ChainHop withValue(OptionKey key, Object? value) => ChainHop(
    id: id,
    kind: kind,
    values: {
      for (final e in values.entries)
        if (e.key != key) e.key: e.value,
      key: ?value,
    },
  );
}

/// Hops in the order traffic leaves the device: the first is dialled
/// directly, each next one through the one before, and the last meets the
/// internet.
final class ScratchpadChain {
  const ScratchpadChain({
    required this.id,
    this.name = '',
    this.hops = const [],
    this.enabled = true,
  });

  final String id;

  /// What the user called it; empty until they do, and the chain is then
  /// named after its hops.
  final String name;
  final List<ChainHop> hops;

  /// A chain switched off keeps its place and its hops, and is skipped.
  final bool enabled;

  ScratchpadChain copyWith({
    String? name,
    List<ChainHop>? hops,
    bool? enabled,
  }) => ScratchpadChain(
    id: id,
    name: name ?? this.name,
    hops: hops ?? this.hops,
    enabled: enabled ?? this.enabled,
  );
}

/// What the tunnel accepts from the device.
enum InboundMode { tun, proxy }

/// Where DNS questions go.
enum DnsRoute { throughChain, direct }

enum UdpPolicy { allow, block }

/// What happens when a chain does not come up.
enum FallbackPolicy { nextChain, stop }

final class TrafficPlan {
  const TrafficPlan({
    this.inbound = InboundMode.tun,
    this.dns = DnsRoute.throughChain,
    this.udp = UdpPolicy.allow,
    this.sniffing = true,
    this.fallback = FallbackPolicy.nextChain,
  });

  final InboundMode inbound;
  final DnsRoute dns;
  final UdpPolicy udp;

  /// Read the domain out of TLS and HTTP so routing rules see names, not
  /// addresses.
  final bool sniffing;
  final FallbackPolicy fallback;

  TrafficPlan copyWith({
    InboundMode? inbound,
    DnsRoute? dns,
    UdpPolicy? udp,
    bool? sniffing,
    FallbackPolicy? fallback,
  }) => TrafficPlan(
    inbound: inbound ?? this.inbound,
    dns: dns ?? this.dns,
    udp: udp ?? this.udp,
    sniffing: sniffing ?? this.sniffing,
    fallback: fallback ?? this.fallback,
  );
}

/// Everything Scratchpad holds. While [enabled] is false none of it is read
/// by a connect, and the app connects exactly as it does without it.
final class ScratchpadProfile {
  const ScratchpadProfile({
    this.enabled = false,
    this.chains = const [],
    this.traffic = const TrafficPlan(),
    this.draft,
  });

  final bool enabled;

  /// In priority order: a connect tries the first, then the next.
  final List<ScratchpadChain> chains;
  final TrafficPlan traffic;

  /// A chain being created. It is edited as any chain is, but it is not one
  /// of [chains]: nothing lists it, stores it or connects through it until
  /// the user confirms it, and backing out of it leaves nothing behind.
  final ScratchpadChain? draft;

  ScratchpadProfile copyWith({
    bool? enabled,
    List<ScratchpadChain>? chains,
    TrafficPlan? traffic,
  }) => ScratchpadProfile(
    enabled: enabled ?? this.enabled,
    chains: chains ?? this.chains,
    traffic: traffic ?? this.traffic,
    draft: draft,
  );

  /// The chain [id] names, the one being created included.
  ScratchpadChain? chainById(String id) {
    if (draft case final d? when d.id == id) return d;
    for (final c in chains) {
      if (c.id == id) return c;
    }
    return null;
  }

  /// The same profile with [draft] in place of the one it had; null clears
  /// it, which [copyWith] cannot tell apart from leaving it alone.
  ScratchpadProfile withDraft(ScratchpadChain? draft) => ScratchpadProfile(
    enabled: enabled,
    chains: chains,
    traffic: traffic,
    draft: draft,
  );
}
