import 'package:begzar/core/widgets/top_error_popup.dart';
import 'package:begzar/modules/main/presentation/widgets/nav_bar.dart';
import 'package:begzar/core/layout/app_layout.dart';
import 'package:begzar/core/widgets/directional_glyph.dart';
import 'package:begzar/l10n/app_localizations.dart';
import 'package:begzar/modules/scratchpad/di/scratchpad_providers.dart';
import 'package:begzar/modules/scratchpad/domain/chain_rules.dart';
import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';
import 'package:begzar/modules/scratchpad/presentation/controllers/scratchpad_notifier.dart';
import 'package:begzar/modules/scratchpad/presentation/scratchpad_labels.dart';
import 'package:begzar/modules/scratchpad/presentation/scratchpad_palette.dart';
import 'package:begzar/modules/scratchpad/presentation/screens/chain_editor_screen.dart';
import 'package:begzar/modules/scratchpad/presentation/widgets/scratchpad_parts.dart';
import 'package:begzar/modules/settings/presentation/settings_palette.dart';
import 'package:begzar/modules/settings/presentation/widgets/settings_tiles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

/// Scratchpad: the user's own ways out, tried in the order listed.
///
/// One switch decides whether any of it is used. Below it, the chains, each
/// a card that reads as its path; then how traffic enters and leaves. Every
/// detail of a hop lives one tap further in, so this page stays a list.
class ScratchpadScreen extends ConsumerWidget {
  const ScratchpadScreen({super.key});

  void _openChain(BuildContext context, String id) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => ChainEditorScreen(chainId: id)));
  }

  /// Opens a chain that joins the list only when its page confirms it. Left
  /// any other way — back, a swipe, the system's back — it is dropped.
  Future<void> _createChain(BuildContext context, WidgetRef ref) async {
    final notifier = ref.read(scratchpadProvider.notifier);
    final id = notifier.startChain();
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => ChainEditorScreen(chainId: id)));
    notifier.discardChain(id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final palette = SettingsPalette.of(context);
    final profile = ref.watch(scratchpadProvider);
    final notifier = ref.read(scratchpadProvider.notifier);
    final dim = profile.enabled ? 1.0 : 0.5;
    final padH = AppLayout.settingsScreenPadH.w;

    return Scaffold(
      backgroundColor: palette.pageInk,
      body: DecoratedBox(
        decoration: palette.pageGlow,
        child: SafeArea(
          child: Column(
            children: [
              ScratchpadBar(title: l10n.scratchpadTitle),
              Expanded(
                child: ReorderableListView.builder(
                  buildDefaultDragHandles: false,
                  padding: EdgeInsets.fromLTRB(
                    padH,
                    AppLayout.settingsScreenPadTop.h,
                    padH,
                    // The nav bar floats over the foot of the list, so the
                    // last row scrolls clear of it, as in Settings.
                    NavBar.clearance.w,
                  ),
                  proxyDecorator: _liftWhileDragged,
                  header: _Header(
                    profile: profile,
                    onAddChain: () => _createChain(context, ref),
                  ),
                  footer: AnimatedOpacity(
                    opacity: dim,
                    duration: SettingsPalette.backgroundShift,
                    child: _TrafficSection(traffic: profile.traffic),
                  ),
                  itemCount: profile.chains.length,
                  onReorderItem: notifier.reorderChains,
                  itemBuilder: (context, index) {
                    final chain = profile.chains[index];
                    return Padding(
                      key: ValueKey(chain.id),
                      padding: EdgeInsets.only(bottom: AppLayout.gap10.h),
                      child: AnimatedOpacity(
                        opacity: dim,
                        duration: SettingsPalette.backgroundShift,
                        child: _ChainCard(
                          chain: chain,
                          rank: index + 1,
                          index: index,
                          onTap: () => _openChain(context, chain.id),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Widget _liftWhileDragged(Widget child, int index, Animation<double> anim) {
  return AnimatedBuilder(
    animation: anim,
    builder: (context, child) => Transform.scale(
      scale: 1 + 0.02 * Curves.easeOut.transform(anim.value),
      child: Material(
        color: Colors.transparent,
        elevation: 8 * anim.value,
        shadowColor: ScratchpadPalette.of(context).dragShadow,
        borderRadius: BorderRadius.circular(AppLayout.settingsTabRadius.r),
        child: child,
      ),
    ),
    child: child,
  );
}

class _Header extends ConsumerWidget {
  const _Header({required this.profile, required this.onAddChain});

  final ScratchpadProfile profile;
  final VoidCallback onAddChain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final palette = SettingsPalette.of(context);
    final notifier = ref.read(scratchpadProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ScratchpadCard(
          padding: EdgeInsets.zero,
          child: SettingsSwitchTile(
            icon: Iconsax.hierarchy_3_copy,
            title: l10n.scratchpadUseTitle,
            subtitle: profile.enabled
                ? l10n.scratchpadUseOn
                : l10n.scratchpadUseOff,
            value: profile.enabled,
            onChanged: (on) {
              if (!notifier.setEnabled(on)) {
                showTopNoticePopup(context, l10n.scratchpadNeedsChain);
              }
            },
          ),
        ),
        // On with nothing to run, a connect would fail; said here first, in
        // the words the connect would fail with.
        if (profile.enabled &&
            runnableChains(
              profile,
              limits: ref.watch(chainLimitsProvider),
            ).isEmpty)
          Padding(
            padding: EdgeInsets.only(top: AppLayout.gap10.h),
            child: ScratchpadNote(
              text: l10n.errScratchpadNoChains,
              icon: Iconsax.warning_2_copy,
              color: ScratchpadPalette.of(context).issue,
            ),
          ),
        SizedBox(height: AppLayout.settingsSectionGap.h),
        ScratchpadSectionLabel(
          title: l10n.scratchpadChainsSection,
          action: ScratchpadTextAction(
            label: l10n.scratchpadAddChain,
            icon: Iconsax.add_copy,
            onTap: onAddChain,
          ),
        ),
        if (profile.chains.isEmpty)
          Padding(
            padding: EdgeInsets.only(bottom: AppLayout.gap10.h),
            child: ScratchpadNote(
              text: l10n.scratchpadNoChains,
              icon: Iconsax.hierarchy_3_copy,
            ),
          )
        else
          Padding(
            padding: EdgeInsetsDirectional.only(
              start: AppLayout.settingsGroupLabelPadStart.w,
              bottom: AppLayout.gap10.h,
            ),
            child: Text(
              l10n.scratchpadChainsHint,
              style: TextStyle(
                fontSize: AppLayout.textBase.sp,
                color: palette.textTertiary,
              ),
            ),
          ),
      ],
    );
  }
}

/// A chain as one card: its rank, its name, its path in chips, and whatever
/// keeps it from running.
class _ChainCard extends ConsumerWidget {
  const _ChainCard({
    required this.chain,
    required this.rank,
    required this.index,
    required this.onTap,
  });

  final ScratchpadChain chain;
  final int rank;
  final int index;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final palette = SettingsPalette.of(context);
    final tones = ScratchpadPalette.of(context);
    final issues = chainIssues(chain, limits: ref.watch(chainLimitsProvider));
    final active = chain.enabled && issues.isEmpty;

    return ScratchpadCard(
      onTap: onTap,
      padding: EdgeInsetsDirectional.fromSTEB(
        AppLayout.settingsTilePadH.w,
        AppLayout.gap12.h,
        AppLayout.gap4.w,
        AppLayout.gap12.h,
      ),
      child: Row(
        children: [
          _Rank(rank: rank, active: active),
          SizedBox(width: AppLayout.settingsTileIconGap.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  chainTitle(l10n, chain),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppLayout.textXl.sp,
                    fontWeight: FontWeight.w600,
                    color: palette.textPrimary,
                  ),
                ),
                SizedBox(height: AppLayout.gap8.h),
                _PathStrip(chain: chain),
                if (issues.isNotEmpty) ...[
                  SizedBox(height: AppLayout.gap8.h),
                  Row(
                    children: [
                      Icon(
                        Iconsax.warning_2_copy,
                        size: AppLayout.gap14.sp,
                        color: tones.issue,
                      ),
                      SizedBox(width: AppLayout.gap4.w),
                      Expanded(
                        child: Text(
                          issues.first.label(
                            l10n,
                            ref.watch(chainLimitsProvider),
                          ),
                          style: TextStyle(
                            fontSize: AppLayout.textMd.sp,
                            color: tones.issue,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          SettingsSwitch(
            value: chain.enabled,
            onChanged: (on) {
              if (!ref
                  .read(scratchpadProvider.notifier)
                  .setChainEnabled(chain.id, on)) {
                showTopNoticePopup(
                  context,
                  context.l10n.scratchpadKeepOneChain,
                );
              }
            },
          ),
          ReorderableDragStartListener(
            index: index,
            child: Padding(
              padding: EdgeInsets.all(AppLayout.gap8.w),
              child: Icon(
                Iconsax.menu_copy,
                size: AppLayout.gap20.sp,
                color: palette.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Rank extends StatelessWidget {
  const _Rank({required this.rank, required this.active});

  final int rank;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final tones = ScratchpadPalette.of(context);
    final palette = SettingsPalette.of(context);
    final box = AppLayout.gap28.w;
    return Container(
      width: box,
      height: box,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: active ? tones.rankWash : palette.cardRaised,
        shape: BoxShape.circle,
      ),
      child: Text(
        '$rank',
        style: TextStyle(
          fontSize: AppLayout.textLg.sp,
          fontWeight: FontWeight.bold,
          color: active ? tones.rank : palette.textTertiary,
        ),
      ),
    );
  }
}

/// The chain's hops left to right as small chips, ending at the internet.
class _PathStrip extends StatelessWidget {
  const _PathStrip({required this.chain});

  final ScratchpadChain chain;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = SettingsPalette.of(context);
    final tones = ScratchpadPalette.of(context);
    final arrow = Icon(
      DirectionalGlyph.chevron(context),
      size: AppLayout.gap14.sp,
      color: palette.textMuted,
    );

    Widget chip(Widget glyph, String label, Color color, Color wash) =>
        Container(
          padding: EdgeInsetsDirectional.fromSTEB(
            AppLayout.gap4.w,
            AppLayout.gap3.h,
            AppLayout.gap8.w,
            AppLayout.gap3.h,
          ),
          decoration: BoxDecoration(
            color: wash,
            borderRadius: BorderRadius.circular(AppLayout.radiusPill.r),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              glyph,
              SizedBox(width: AppLayout.gap4.w),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppLayout.textSm.sp,
                    fontWeight: FontWeight.w600,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
        );

    final items = <Widget>[
      for (final hop in chain.hops)
        chip(
          Icon(
            hop.kind.icon,
            size: AppLayout.gap12.sp,
            color: tones.tone(hop.kind),
          ),
          hop.kind.label(l10n),
          tones.tone(hop.kind),
          tones.toneWash(hop.kind),
        ),
      chip(
        Icon(
          Iconsax.global_copy,
          size: AppLayout.gap12.sp,
          color: tones.terminal,
        ),
        l10n.scratchpadInternet,
        tones.terminal,
        tones.terminalWash,
      ),
    ];

    return Wrap(
      spacing: AppLayout.gap2.w,
      runSpacing: AppLayout.gap4.h,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (var i = 0; i < items.length; i++) ...[if (i > 0) arrow, items[i]],
      ],
    );
  }
}

/// How traffic enters the tunnel and leaves it, for every chain alike.
class _TrafficSection extends ConsumerWidget {
  const _TrafficSection({required this.traffic});

  final TrafficPlan traffic;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final notifier = ref.read(scratchpadProvider.notifier);
    void set(TrafficPlan t) => notifier.setTraffic(t);

    Future<void> pick<T>(
      String title,
      T selected,
      List<ChoiceEntry<T>> entries,
      TrafficPlan Function(T) apply,
    ) async {
      final value = await showScratchpadChoiceSheet<T>(
        context,
        title: title,
        entries: entries,
        selected: selected,
      );
      if (value != null) set(apply(value));
    }

    final inbound = <ChoiceEntry<InboundMode>>[
      (
        value: InboundMode.tun,
        label: l10n.scratchpadInboundTun,
        icon: Iconsax.mobile_copy,
      ),
      (
        value: InboundMode.proxy,
        label: l10n.scratchpadInboundProxy,
        icon: Iconsax.lock_copy,
      ),
    ];
    final dns = <ChoiceEntry<DnsRoute>>[
      (
        value: DnsRoute.throughChain,
        label: l10n.scratchpadDnsChain,
        icon: Iconsax.hierarchy_3_copy,
      ),
      (
        value: DnsRoute.direct,
        label: l10n.scratchpadDnsDirect,
        icon: Iconsax.direct_right_copy,
      ),
    ];
    final udp = <ChoiceEntry<UdpPolicy>>[
      (
        value: UdpPolicy.allow,
        label: l10n.scratchpadUdpAllow,
        icon: Iconsax.tick_circle_copy,
      ),
      (
        value: UdpPolicy.block,
        label: l10n.scratchpadUdpBlock,
        icon: Iconsax.slash_copy,
      ),
    ];
    final fallback = <ChoiceEntry<FallbackPolicy>>[
      (
        value: FallbackPolicy.nextChain,
        label: l10n.scratchpadFallbackNext,
        icon: Iconsax.arrow_down_copy,
      ),
      (
        value: FallbackPolicy.stop,
        label: l10n.scratchpadFallbackStop,
        icon: Iconsax.stop_circle_copy,
      ),
    ];
    String labelOf<T>(List<ChoiceEntry<T>> entries, T value) =>
        entries.firstWhere((e) => e.value == value).label;

    return Padding(
      padding: EdgeInsets.only(top: AppLayout.gap10.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsSection(
            title: l10n.scratchpadTrafficSection,
            children: [
              SettingsNavTile(
                icon: Iconsax.import_copy,
                title: l10n.scratchpadInbound,
                subtitle: labelOf(inbound, traffic.inbound),
                onTap: () => pick(
                  l10n.scratchpadInbound,
                  traffic.inbound,
                  inbound,
                  (v) => traffic.copyWith(inbound: v),
                ),
              ),
              const SettingsSectionDivider(),
              SettingsNavTile(
                icon: Iconsax.driver_2_copy,
                title: l10n.scratchpadDns,
                subtitle: labelOf(dns, traffic.dns),
                onTap: () => pick(
                  l10n.scratchpadDns,
                  traffic.dns,
                  dns,
                  (v) => traffic.copyWith(dns: v),
                ),
              ),
              const SettingsSectionDivider(),
              SettingsNavTile(
                icon: Iconsax.data_copy,
                title: l10n.scratchpadUdp,
                subtitle: labelOf(udp, traffic.udp),
                onTap: () => pick(
                  l10n.scratchpadUdp,
                  traffic.udp,
                  udp,
                  (v) => traffic.copyWith(udp: v),
                ),
              ),
              const SettingsSectionDivider(),
              SettingsSwitchTile(
                icon: Iconsax.search_status_copy,
                title: l10n.scratchpadSniffing,
                subtitle: l10n.scratchpadSniffingHint,
                value: traffic.sniffing,
                onChanged: (v) => set(traffic.copyWith(sniffing: v)),
              ),
              const SettingsSectionDivider(),
              SettingsNavTile(
                icon: Iconsax.refresh_circle_copy,
                title: l10n.scratchpadFallback,
                subtitle: labelOf(fallback, traffic.fallback),
                onTap: () => pick(
                  l10n.scratchpadFallback,
                  traffic.fallback,
                  fallback,
                  (v) => traffic.copyWith(fallback: v),
                ),
              ),
            ],
          ),
          SizedBox(height: AppLayout.gap10.h),
          ScratchpadNote(text: l10n.scratchpadTrafficNote),
        ],
      ),
    );
  }
}
