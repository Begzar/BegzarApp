import 'package:begzar/core/layout/app_layout.dart';
import 'package:begzar/core/widgets/directional_glyph.dart';
import 'package:begzar/core/widgets/top_error_popup.dart';
import 'package:begzar/l10n/app_localizations.dart';
import 'package:begzar/modules/scratchpad/di/scratchpad_providers.dart';
import 'package:begzar/modules/scratchpad/domain/chain_rules.dart';
import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';
import 'package:begzar/modules/scratchpad/presentation/controllers/scratchpad_notifier.dart';
import 'package:begzar/modules/scratchpad/presentation/scratchpad_labels.dart';
import 'package:begzar/modules/scratchpad/presentation/screens/scratchpad_screen.dart';
import 'package:begzar/modules/scratchpad/presentation/widgets/scratchpad_parts.dart';
import 'package:begzar/modules/settings/presentation/settings_palette.dart';
import 'package:begzar/modules/settings/presentation/widgets/settings_tiles.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

/// Scratchpad as the card heading Settings: what it is, a switch for it, the
/// path the first chain takes, and the way in to the chains.
///
/// It is a card of its own rather than a row in a group because it changes
/// how every connect is made, so it is the setting worth finding first.
class ScratchpadSettingsCard extends ConsumerWidget {
  const ScratchpadSettingsCard({super.key});

  /// How many hops the path shows before the rest are counted.
  static const _shownHops = 4;

  void _open(BuildContext context) => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const ScratchpadScreen()));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final palette = SettingsPalette.of(context);
    final profile = ref.watch(scratchpadProvider);
    final notifier = ref.read(scratchpadProvider.notifier);
    final runnable = runnableChains(
      profile,
      limits: ref.watch(chainLimitsProvider),
    );
    final on = profile.enabled;
    // The chain a connect would try first, or the first there is.
    final lead = runnable.isNotEmpty
        ? runnable.first
        : (profile.chains.isNotEmpty ? profile.chains.first : null);
    final radius = BorderRadius.circular(AppLayout.settingsTabRadius.r);

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: AlignmentDirectional.topStart,
          end: AlignmentDirectional.bottomEnd,
          colors: [
            Color.alphaBlend(
              palette.accent.withValues(alpha: on ? 0.22 : 0.10),
              palette.card,
            ),
            palette.card,
          ],
        ),
        border: Border.all(
          color: palette.accent.withValues(alpha: on ? 0.45 : 0.2),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(context),
          child: Stack(
            children: [
              // A large faint mark behind the content, so the card reads as
              // Scratchpad's at a glance.
              PositionedDirectional(
                end: -AppLayout.gap20.w,
                top: -AppLayout.gap20.w,
                child: Icon(
                  Iconsax.hierarchy_3_copy,
                  size: 120.sp,
                  color: palette.accent.withValues(alpha: 0.07),
                ),
              ),
              Padding(
                padding: EdgeInsetsDirectional.fromSTEB(
                  AppLayout.gap16.w,
                  AppLayout.gap16.h,
                  AppLayout.gap8.w,
                  AppLayout.gap14.h,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        _Badge(on: on),
                        SizedBox(width: AppLayout.gap12.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.scratchpadTitle,
                                style: TextStyle(
                                  fontSize: AppLayout.text4xl.sp,
                                  fontWeight: FontWeight.w700,
                                  color: palette.textPrimary,
                                ),
                              ),
                              SizedBox(height: AppLayout.gap2.h),
                              Text(
                                l10n.scratchpadCardBody,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: AppLayout.textBase.sp,
                                  color: palette.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SettingsSwitch(
                          value: on,
                          onChanged: (value) {
                            if (!notifier.setEnabled(value)) {
                              showTopNoticePopup(
                                context,
                                l10n.scratchpadNeedsChain,
                              );
                            }
                          },
                        ),
                      ],
                    ),
                    SizedBox(height: AppLayout.gap14.h),
                    Padding(
                      padding: EdgeInsetsDirectional.only(
                        end: AppLayout.gap8.w,
                      ),
                      child: AnimatedOpacity(
                        opacity: on ? 1 : 0.55,
                        duration: SettingsPalette.backgroundShift,
                        child: _PathStrip(
                          chain: lead,
                          shown: _shownHops,
                          emptyLabel: l10n.scratchpadCardEmpty,
                        ),
                      ),
                    ),
                    SizedBox(height: AppLayout.gap12.h),
                    Row(
                      children: [
                        Expanded(
                          child: _Status(
                            on: on,
                            label: on
                                ? l10n.scratchpadTileOn(runnable.length)
                                : l10n.scratchpadCardOff,
                          ),
                        ),
                        Text(
                          l10n.scratchpadCardManage,
                          style: TextStyle(
                            fontSize: AppLayout.textBase.sp,
                            fontWeight: FontWeight.w600,
                            color: palette.accent,
                          ),
                        ),
                        Icon(
                          DirectionalGlyph.chevron(context),
                          size: AppLayout.gap18.sp,
                          color: palette.accent,
                        ),
                        SizedBox(width: AppLayout.gap6.w),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Scratchpad's mark, filled with the accent while it decides the connect.
class _Badge extends StatelessWidget {
  const _Badge({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    final palette = SettingsPalette.of(context);
    final size = AppLayout.gap44.w;
    return AnimatedContainer(
      duration: SettingsPalette.backgroundShift,
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: on ? palette.accent : palette.cardRaised,
        borderRadius: BorderRadius.circular(AppLayout.settingsChipRadius.r),
      ),
      child: Icon(
        Iconsax.hierarchy_3_copy,
        size: AppLayout.gap22.sp,
        color: on ? palette.onAccent : palette.textSecondary,
      ),
    );
  }
}

/// The path a chain takes, end to end: this device, each hop on its own hue,
/// the internet. Up to two hops carry their names; a longer path shows each
/// hop's glyph alone, which is how it fits. Past [shown] hops the rest are
/// counted rather than drawn.
class _PathStrip extends StatelessWidget {
  const _PathStrip({
    required this.chain,
    required this.shown,
    required this.emptyLabel,
  });

  final ScratchpadChain? chain;
  final int shown;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = SettingsPalette.of(context);
    final hops = chain?.hops ?? const <ChainHop>[];

    final Widget middle;
    if (hops.isEmpty) {
      middle = Expanded(
        child: Text(
          emptyLabel,
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: AppLayout.textMd.sp,
            color: palette.textTertiary,
          ),
        ),
      );
    } else {
      final drawn = hops.take(shown).toList();
      final rest = hops.length - drawn.length;
      final named = hops.length <= 2;
      middle = Expanded(
        child: Row(
          children: [
            for (final hop in drawn) ...[
              const Expanded(child: _Link()),
              if (named)
                _HopChip(hop: hop, label: hop.kind.label(l10n))
              else
                Semantics(
                  label: hop.kind.label(l10n),
                  child: SourceGlyph(kind: hop.kind, size: AppLayout.gap24.w),
                ),
            ],
            if (rest > 0) ...[
              const Expanded(child: _Link()),
              Text(
                '+$rest',
                style: TextStyle(
                  fontSize: AppLayout.textMd.sp,
                  fontWeight: FontWeight.w600,
                  color: palette.textSecondary,
                ),
              ),
            ],
            const Expanded(child: _Link()),
          ],
        ),
      );
    }

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppLayout.gap10.w,
        vertical: AppLayout.gap8.h,
      ),
      decoration: BoxDecoration(
        color: palette.cardInset.withValues(alpha: 0.6),
        borderRadius: BorderRadius.circular(AppLayout.settingsChipRadius.r),
        border: Border.all(color: palette.borderSoft),
      ),
      child: Row(
        children: [
          _End(icon: Iconsax.mobile_copy, tooltip: l10n.scratchpadDevice),
          middle,
          _End(icon: Iconsax.global_copy, tooltip: l10n.scratchpadInternet),
        ],
      ),
    );
  }
}

class _End extends StatelessWidget {
  const _End({required this.icon, required this.tooltip});

  final IconData icon;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    final palette = SettingsPalette.of(context);
    return Semantics(
      label: tooltip,
      child: Icon(icon, size: AppLayout.gap18.sp, color: palette.textSecondary),
    );
  }
}

/// The line between two stops of the path.
class _Link extends StatelessWidget {
  const _Link();

  @override
  Widget build(BuildContext context) {
    final palette = SettingsPalette.of(context);
    return Container(
      constraints: BoxConstraints(minWidth: AppLayout.gap8.w),
      height: 1.5,
      margin: EdgeInsets.symmetric(horizontal: AppLayout.gap3.w),
      color: palette.accent.withValues(alpha: 0.5),
    );
  }
}

class _HopChip extends StatelessWidget {
  const _HopChip({required this.hop, required this.label});

  final ChainHop hop;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = SettingsPalette.of(context);
    return Container(
      padding: EdgeInsetsDirectional.fromSTEB(
        AppLayout.gap3.w,
        AppLayout.gap3.h,
        AppLayout.gap8.w,
        AppLayout.gap3.h,
      ),
      decoration: BoxDecoration(
        color: palette.cardRaised,
        borderRadius: BorderRadius.circular(AppLayout.gap8.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SourceGlyph(kind: hop.kind, size: AppLayout.gap20.w),
          SizedBox(width: AppLayout.gap4.w),
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppLayout.textMd.sp,
                fontWeight: FontWeight.w600,
                color: palette.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Whether Scratchpad is on: a lit dot and the count of chains ready, or a
/// muted Off.
class _Status extends StatelessWidget {
  const _Status({required this.on, required this.label});

  final bool on;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = SettingsPalette.of(context);
    final ink = on ? palette.accent : palette.textTertiary;
    return Row(
      children: [
        Container(
          width: AppLayout.gap8.w,
          height: AppLayout.gap8.w,
          decoration: BoxDecoration(
            color: ink,
            shape: BoxShape.circle,
            boxShadow: on
                ? [BoxShadow(color: ink.withValues(alpha: 0.6), blurRadius: 6)]
                : null,
          ),
        ),
        SizedBox(width: AppLayout.gap6.w),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppLayout.textBase.sp,
              fontWeight: FontWeight.w600,
              color: on ? palette.textPrimary : palette.textTertiary,
            ),
          ),
        ),
      ],
    );
  }
}
