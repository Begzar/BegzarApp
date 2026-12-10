import 'package:begzar/core/layout/app_layout.dart';
import 'package:begzar/core/theme/app_palette.dart';
import 'package:begzar/core/widgets/app_sheet_handle.dart';
import 'package:begzar/core/widgets/directional_glyph.dart';
import 'package:begzar/l10n/app_localizations.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:begzar/modules/scratchpad/presentation/scratchpad_labels.dart';
import 'package:begzar/modules/scratchpad/presentation/scratchpad_palette.dart';
import 'package:begzar/modules/settings/presentation/settings_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

/// A source's glyph on its own hue: the same mark on a hop's card, a chain's
/// strip and the picker.
class SourceGlyph extends StatelessWidget {
  const SourceGlyph({super.key, required this.kind, this.size});

  final SourceKind kind;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final palette = ScratchpadPalette.of(context);
    final box = size ?? AppLayout.settingsTileIconSize.w;
    return Container(
      width: box,
      height: box,
      decoration: BoxDecoration(
        color: palette.toneWash(kind),
        borderRadius: BorderRadius.circular(box * 0.3),
      ),
      child: Icon(kind.icon, size: box * 0.53, color: palette.tone(kind)),
    );
  }
}

/// A small tag beside a source's name: Premium, Serverless.
class ScratchpadBadge extends StatelessWidget {
  const ScratchpadBadge({super.key, required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: AppLayout.gap6.w,
        vertical: AppLayout.gap2.h,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(AppLayout.radiusSm.r),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: AppLayout.textXs.sp,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

/// The badges a source carries wherever it is named.
List<Widget> sourceBadges(BuildContext context, SourceKind kind) {
  final l10n = context.l10n;
  final palette = context.palette;
  return [
    if (kind.requiresPremium)
      ScratchpadBadge(
        label: l10n.scratchpadPremiumBadge,
        color: palette.premiumInk,
      ),
    if (kind.origin == SourceOrigin.serverless)
      ScratchpadBadge(
        label: l10n.scratchpadServerlessBadge,
        color: palette.textSecondary,
      ),
  ];
}

/// The bar over every Scratchpad page: back, the title, and the page's own
/// actions.
class ScratchpadBar extends StatelessWidget {
  const ScratchpadBar({
    super.key,
    required this.title,
    this.actions = const [],
  });

  final String title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final palette = SettingsPalette.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppLayout.settingsRoutingBarPadH.w,
        AppLayout.settingsRoutingBarPadTop.h,
        AppLayout.settingsRoutingBarPadH.w,
        AppLayout.settingsRoutingBarPadBottom.h,
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: Icon(
              DirectionalGlyph.back(context),
              color: palette.textPrimary,
            ),
          ),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppLayout.text5xl.sp,
                fontWeight: FontWeight.bold,
                color: palette.textPrimary,
              ),
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

/// A rounded card on the settings ground.
class ScratchpadCard extends StatelessWidget {
  const ScratchpadCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final palette = SettingsPalette.of(context);
    final radius = BorderRadius.circular(AppLayout.settingsTabRadius.r);
    return Material(
      color: palette.card,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: palette.borderSoft),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding:
              padding ??
              EdgeInsets.symmetric(
                horizontal: AppLayout.settingsTilePadH.w,
                vertical: AppLayout.settingsTilePadV.h,
              ),
          child: child,
        ),
      ),
    );
  }
}

/// A quiet line of explanation, in the inset well the routing screen uses.
class ScratchpadNote extends StatelessWidget {
  const ScratchpadNote({
    super.key,
    required this.text,
    this.icon = Iconsax.info_circle_copy,
    this.color,
  });

  final String text;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final palette = SettingsPalette.of(context);
    final tone = color ?? palette.textSecondary;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        horizontal: AppLayout.gap12.w,
        vertical: AppLayout.gap10.h,
      ),
      decoration: BoxDecoration(
        color: palette.cardInset,
        borderRadius: BorderRadius.circular(AppLayout.settingsFieldRadius.r),
        border: Border.all(color: palette.borderSoft),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: AppLayout.gap16.sp, color: tone),
          SizedBox(width: AppLayout.gap8.w),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: AppLayout.textBase.sp,
                color: tone,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A section's title over its cards, with an optional action at its end.
class ScratchpadSectionLabel extends StatelessWidget {
  const ScratchpadSectionLabel({super.key, required this.title, this.action});

  final String title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final palette = SettingsPalette.of(context);
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: AppLayout.settingsGroupLabelPadStart.w,
        bottom: AppLayout.settingsGroupLabelPadBottom.h,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title.toUpperCase(),
              style: TextStyle(
                fontSize: AppLayout.textMd.sp,
                fontWeight: FontWeight.w600,
                color: palette.sectionLabel,
                letterSpacing: 0.6,
              ),
            ),
          ),
          // At the row's end. It shares the row with the title rather than
          // taking what it likes, so a long translation still fits.
          if (action != null)
            Flexible(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: action,
              ),
            ),
        ],
      ),
    );
  }
}

/// A small text action in the accent, with a glyph.
class ScratchpadTextAction extends StatelessWidget {
  const ScratchpadTextAction({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = SettingsPalette.of(context);
    final color = onTap == null ? palette.textMuted : palette.accent;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppLayout.radiusMd.r),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: AppLayout.gap8.w,
          vertical: AppLayout.gap4.h,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: AppLayout.gap16.sp, color: color),
            SizedBox(width: AppLayout.gap4.w),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppLayout.textLg.sp,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Raises a settings sheet: the handle, then [builder]'s content, kept above
/// the keyboard.
Future<T?> showScratchpadSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  final palette = SettingsPalette.of(context);
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: palette.sheetSurface,
    barrierColor: AppPalette.scrim.withValues(alpha: AppLayout.scrimAlpha),
    isScrollControlled: true,
    useSafeArea: true,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppLayout.mainPickerRadius.r),
      ),
    ),
    builder: (context) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(child: AppSheetHandle()),
            Flexible(child: builder(context)),
          ],
        ),
      ),
    ),
  );
}

typedef ChoiceEntry<T> = ({T value, String label, IconData icon});

/// One of a list, in a sheet: the chosen row ticked, a tap picks and closes.
Future<T?> showScratchpadChoiceSheet<T>(
  BuildContext context, {
  required String title,
  required List<ChoiceEntry<T>> entries,
  required T selected,
  String? Function(T value)? emojiOf,
}) {
  return showScratchpadSheet<T>(
    context,
    builder: (context) {
      final palette = SettingsPalette.of(context);
      return ListView(
        shrinkWrap: true,
        padding: EdgeInsets.fromLTRB(
          AppLayout.settingsSheetPadH.w,
          AppLayout.settingsSheetPadTop.h,
          AppLayout.settingsSheetPadH.w,
          AppLayout.settingsSheetPadBottom.h,
        ),
        children: [
          Padding(
            padding: EdgeInsets.only(bottom: AppLayout.gap12.h),
            child: Text(
              title,
              style: TextStyle(
                fontSize: AppLayout.text4xl.sp,
                fontWeight: FontWeight.bold,
                color: palette.textPrimary,
              ),
            ),
          ),
          for (final entry in entries)
            _ChoiceRow(
              entry: entry,
              emoji: emojiOf?.call(entry.value),
              chosen: entry.value == selected,
              onTap: () => Navigator.of(context).pop(entry.value),
            ),
        ],
      );
    },
  );
}

class _ChoiceRow<T> extends StatelessWidget {
  const _ChoiceRow({
    required this.entry,
    required this.chosen,
    required this.onTap,
    this.emoji,
  });

  final ChoiceEntry<T> entry;

  /// Drawn in place of the entry's icon: a country's flag.
  final String? emoji;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = SettingsPalette.of(context);
    final color = chosen ? palette.accent : palette.textPrimary;
    return Padding(
      padding: EdgeInsets.only(bottom: AppLayout.gap4.h),
      child: Material(
        color: chosen ? palette.selectedRow : Colors.transparent,
        borderRadius: BorderRadius.circular(AppLayout.settingsFieldRadius.r),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppLayout.settingsFieldRadius.r),
          child: Padding(
            padding: EdgeInsets.symmetric(
              horizontal: AppLayout.gap12.w,
              vertical: AppLayout.gap12.h,
            ),
            child: Row(
              children: [
                if (emoji case final emoji?)
                  EmojiGlyph(emoji, size: AppLayout.gap18.sp)
                else
                  Icon(entry.icon, size: AppLayout.gap18.sp, color: color),
                SizedBox(width: AppLayout.gap12.w),
                Expanded(
                  child: Text(
                    entry.label,
                    style: TextStyle(
                      fontSize: AppLayout.textXl.sp,
                      fontWeight: chosen ? FontWeight.w600 : FontWeight.w500,
                      color: color,
                    ),
                  ),
                ),
                if (chosen)
                  Icon(
                    Iconsax.tick_circle_copy,
                    size: AppLayout.gap18.sp,
                    color: palette.accent,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// An emoji in an icon's slot: the same width, so rows with an icon and
/// rows with an emoji line up.
class EmojiGlyph extends StatelessWidget {
  const EmojiGlyph(this.emoji, {super.key, required this.size});

  final String emoji;
  final double size;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size,
    child: Text(
      emoji,
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.visible,
      softWrap: false,
      style: TextStyle(fontSize: size * 0.9, height: 1),
    ),
  );
}

/// The path's two ends, drawn on the same column as the hops' glyphs.
class PathTerminal extends StatelessWidget {
  const PathTerminal({super.key, required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final palette = ScratchpadPalette.of(context);
    final box = AppLayout.settingsTileIconSize.w;
    return Padding(
      padding: EdgeInsetsDirectional.only(start: AppLayout.settingsTilePadH.w),
      child: Row(
        children: [
          Container(
            width: box,
            height: box,
            decoration: BoxDecoration(
              color: palette.terminalWash,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: box * 0.5, color: palette.terminal),
          ),
          SizedBox(width: AppLayout.settingsTileIconGap.w),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppLayout.textLg.sp,
                fontWeight: FontWeight.w600,
                color: palette.terminal,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The line from one step of the path to the next, under the glyph column.
class PathConnector extends StatelessWidget {
  const PathConnector({super.key, this.height});

  final double? height;

  @override
  Widget build(BuildContext context) {
    final palette = ScratchpadPalette.of(context);
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start:
            AppLayout.settingsTilePadH.w +
            AppLayout.settingsTileIconSize.w / 2 -
            1,
      ),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Container(
          width: 2,
          height: height ?? AppLayout.gap14.h,
          decoration: BoxDecoration(
            color: palette.connector,
            borderRadius: BorderRadius.circular(1),
          ),
        ),
      ),
    );
  }
}
