import 'package:begzar/core/widgets/top_error_popup.dart';
import 'package:begzar/modules/main/presentation/widgets/nav_bar.dart';
import 'package:begzar/core/layout/app_layout.dart';
import 'package:begzar/core/theme/app_palette.dart';
import 'package:begzar/core/widgets/ink_dialog.dart';
import 'package:begzar/l10n/app_localizations.dart';
import 'package:begzar/modules/scratchpad/di/scratchpad_providers.dart';
import 'package:begzar/modules/scratchpad/domain/chain_rules.dart';
import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:begzar/modules/scratchpad/presentation/controllers/scratchpad_notifier.dart';
import 'package:begzar/modules/scratchpad/presentation/scratchpad_labels.dart';
import 'package:begzar/modules/scratchpad/presentation/scratchpad_palette.dart';
import 'package:begzar/modules/scratchpad/presentation/widgets/add_hop_sheet.dart';
import 'package:begzar/modules/scratchpad/presentation/widgets/hop_options_sheet.dart';
import 'package:begzar/modules/scratchpad/presentation/widgets/scratchpad_parts.dart';
import 'package:begzar/modules/settings/presentation/settings_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

/// One chain, drawn as the path it is: this device at the top, each hop in
/// the order traffic passes through it, the internet at the bottom.
///
/// A hop is dragged to reorder it and tapped to change what it is told.
class ChainEditorScreen extends ConsumerWidget {
  const ChainEditorScreen({super.key, required this.chainId});

  final String chainId;

  Future<void> _rename(BuildContext context, WidgetRef ref, String name) async {
    final value = await showScratchpadSheet<String>(
      context,
      builder: (_) => _RenameSheet(initial: name),
    );
    if (value != null) {
      ref.read(scratchpadProvider.notifier).renameChain(chainId, value);
    }
  }

  void _delete(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final notifier = ref.read(scratchpadProvider.notifier);
    final removed = notifier.removeChain(chainId);
    if (removed == null) {
      // Still there: the last chain Scratchpad, on, could run.
      if (notifier.chain(chainId) != null) {
        showTopNoticePopup(context, l10n.scratchpadKeepOneChain);
        return;
      }
      Navigator.of(context).pop();
      return;
    }
    // Raised before the page closes, from the root overlay, so it outlives
    // the page and shows over the list the chain left.
    showTopNoticePopup(
      context,
      l10n.scratchpadChainDeleted,
      action: (
        label: l10n.scratchpadUndo,
        onPressed: () => notifier.restoreChain(removed.$1, removed.$2),
      ),
    );
    Navigator.of(context).pop();
  }

  /// Adds the chain being created to the list and goes back to it.
  void _confirm(BuildContext context, WidgetRef ref) {
    if (ref.read(scratchpadProvider.notifier).confirmChain(chainId)) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final palette = SettingsPalette.of(context);
    final isDraft = ref.watch(
      scratchpadProvider.select((p) => p.draft?.id == chainId),
    );
    final chain = ref.watch(
      scratchpadProvider.select((p) => p.chainById(chainId)),
    );
    // Deleted from under the page; it is on its way out.
    if (chain == null) return Scaffold(backgroundColor: palette.pageInk);

    final notifier = ref.read(scratchpadProvider.notifier);
    final issues = chainIssues(chain, limits: ref.watch(chainLimitsProvider));
    final hops = chain.hops;
    final padH = AppLayout.settingsScreenPadH.w;

    return Scaffold(
      backgroundColor: palette.pageInk,
      body: DecoratedBox(
        decoration: palette.pageGlow,
        child: SafeArea(
          child: Column(
            children: [
              ScratchpadBar(
                title: chainTitle(l10n, chain),
                actions: [
                  IconButton(
                    tooltip: l10n.scratchpadRename,
                    onPressed: () => _rename(context, ref, chain.name),
                    icon: Icon(
                      Iconsax.edit_2_copy,
                      color: palette.textPrimary,
                      size: AppLayout.gap20.sp,
                    ),
                  ),
                  // A chain being created is not in the list yet, so there is
                  // nothing to delete: back drops it, and the tick adds it,
                  // once it has a hop to run.
                  if (isDraft)
                    IconButton(
                      tooltip: l10n.scratchpadCreateChain,
                      onPressed: hops.isEmpty
                          ? null
                          : () => _confirm(context, ref),
                      icon: Icon(
                        Iconsax.tick_circle_copy,
                        color: hops.isEmpty
                            ? palette.textSecondary
                            : palette.textPrimary,
                        size: AppLayout.gap20.sp,
                      ),
                    )
                  else
                    IconButton(
                      tooltip: l10n.scratchpadDeleteChain,
                      onPressed: () => _delete(context, ref),
                      icon: Icon(
                        Iconsax.trash_copy,
                        color: palette.textPrimary,
                        size: AppLayout.gap20.sp,
                      ),
                    ),
                ],
              ),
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
                  header: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final issue in issues)
                        Padding(
                          padding: EdgeInsets.only(bottom: AppLayout.gap10.h),
                          child: ScratchpadNote(
                            text: issue.label(
                              l10n,
                              ref.watch(chainLimitsProvider),
                            ),
                            icon: Iconsax.warning_2_copy,
                            color: ScratchpadPalette.of(context).issue,
                          ),
                        ),
                      SizedBox(height: AppLayout.gap6.h),
                      PathTerminal(
                        icon: Iconsax.mobile_copy,
                        label: l10n.scratchpadDevice,
                      ),
                    ],
                  ),
                  footer: _Footer(chain: chain),
                  itemCount: hops.length,
                  onReorderItem: (from, to) =>
                      notifier.reorderHops(chainId, from, to),
                  proxyDecorator: (child, _, anim) => Material(
                    color: Colors.transparent,
                    elevation: 8 * anim.value,
                    shadowColor: ScratchpadPalette.of(context).dragShadow,
                    borderRadius: BorderRadius.circular(
                      AppLayout.settingsTabRadius.r,
                    ),
                    child: child,
                  ),
                  itemBuilder: (context, index) {
                    final hop = hops[index];
                    return Column(
                      key: ValueKey(hop.id),
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const PathConnector(),
                        _HopCard(
                          chainId: chainId,
                          hop: hop,
                          index: index,
                          count: hops.length,
                        ),
                      ],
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

class _HopCard extends ConsumerWidget {
  const _HopCard({
    required this.chainId,
    required this.hop,
    required this.index,
    required this.count,
  });

  final String chainId;
  final ChainHop hop;
  final int index;
  final int count;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final palette = SettingsPalette.of(context);
    final tones = ScratchpadPalette.of(context);
    final missing = missingFields(hop);
    final summary = hopSummary(l10n, hop);

    return ScratchpadCard(
      onTap: () =>
          showHopOptionsSheet(context, chainId: chainId, hopId: hop.id),
      padding: EdgeInsetsDirectional.fromSTEB(
        AppLayout.settingsTilePadH.w,
        AppLayout.gap12.h,
        AppLayout.gap4.w,
        AppLayout.gap12.h,
      ),
      child: Row(
        children: [
          SourceGlyph(kind: hop.kind),
          SizedBox(width: AppLayout.settingsTileIconGap.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  hopRole(l10n, index, count).toUpperCase(),
                  style: TextStyle(
                    fontSize: AppLayout.textXs.sp,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                    color: palette.textTertiary,
                  ),
                ),
                SizedBox(height: AppLayout.gap2.h),
                Wrap(
                  spacing: AppLayout.gap6.w,
                  runSpacing: AppLayout.gap4.h,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      hop.kind.label(l10n),
                      style: TextStyle(
                        fontSize: AppLayout.textXl.sp,
                        fontWeight: FontWeight.w600,
                        color: palette.textPrimary,
                      ),
                    ),
                    ...sourceBadges(context, hop.kind),
                  ],
                ),
                SizedBox(height: AppLayout.gap2.h),
                Text(
                  missing.isNotEmpty ? l10n.scratchpadIssueIncomplete : summary,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppLayout.textMd.sp,
                    color: missing.isNotEmpty
                        ? tones.issue
                        : palette.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          // The card opens its options too; the pencil says that it does.
          IconButton(
            tooltip: l10n.scratchpadEditHop,
            onPressed: () =>
                showHopOptionsSheet(context, chainId: chainId, hopId: hop.id),
            icon: Icon(
              Iconsax.edit_2_copy,
              size: AppLayout.gap20.sp,
              color: palette.textMuted,
            ),
          ),
          IconButton(
            tooltip: l10n.scratchpadRemoveHop,
            onPressed: () {
              if (!ref
                  .read(scratchpadProvider.notifier)
                  .removeHop(chainId, hop.id)) {
                showTopNoticePopup(context, l10n.scratchpadKeepOneChain);
              }
            },
            icon: Icon(
              Iconsax.close_circle_copy,
              size: AppLayout.gap20.sp,
              color: palette.textMuted,
            ),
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

/// Add hop, then the internet the path ends at.
class _Footer extends ConsumerWidget {
  const _Footer({required this.chain});

  final ScratchpadChain chain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final palette = SettingsPalette.of(context);
    // Every kind is refused for the same reason or none is, so any one
    // answers for the button.
    final refusal = addHopRefusal(
      chain,
      SourceKind.begzarFree,
      limits: ref.watch(chainLimitsProvider),
    );
    final enabled = refusal == null;
    final color = enabled ? palette.accent : palette.textMuted;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PathConnector(),
        Material(
          color: Colors.transparent,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppLayout.settingsTabRadius.r),
            side: BorderSide(color: color.withValues(alpha: 0.5)),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled
                ? () => showAddHopSheet(context, chainId: chain.id)
                : null,
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: AppLayout.settingsTilePadH.w,
                vertical: AppLayout.gap12.h,
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: AppLayout.settingsTileIconSize.w,
                    child: Icon(
                      Iconsax.add_circle_copy,
                      size: AppLayout.gap20.sp,
                      color: color,
                    ),
                  ),
                  SizedBox(width: AppLayout.settingsTileIconGap.w),
                  Expanded(
                    child: Text(
                      enabled
                          ? l10n.scratchpadAddHop
                          : refusal.label(l10n, ref.watch(chainLimitsProvider)),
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
          ),
        ),
        const PathConnector(),
        PathTerminal(icon: Iconsax.global_copy, label: l10n.scratchpadInternet),
      ],
    );
  }
}

class _RenameSheet extends StatefulWidget {
  const _RenameSheet({required this.initial});

  final String initial;

  @override
  State<_RenameSheet> createState() => _RenameSheetState();
}

class _RenameSheetState extends State<_RenameSheet> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = SettingsPalette.of(context);
    final core = context.palette;
    void save() => Navigator.of(context).pop(_controller.text);

    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppLayout.settingsSheetPadH.w,
        AppLayout.settingsSheetPadTop.h,
        AppLayout.settingsSheetPadH.w,
        AppLayout.settingsSheetPadBottom.h,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            l10n.scratchpadRename,
            style: TextStyle(
              fontSize: AppLayout.text4xl.sp,
              fontWeight: FontWeight.bold,
              color: palette.textPrimary,
            ),
          ),
          SizedBox(height: AppLayout.gap12.h),
          TextField(
            controller: _controller,
            autofocus: true,
            style: InkInput.text(core),
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => save(),
            decoration: InkInput.decoration(
              core,
              accent: palette.accent,
              hint: l10n.scratchpadRenameHint,
            ),
          ),
          SizedBox(height: AppLayout.settingsSheetGap.h),
          InkDialogActions(
            cancelLabel: l10n.scratchpadCancel,
            onCancel: () => Navigator.of(context).pop(),
            action: InkFilledButton(
              label: l10n.scratchpadSave,
              color: palette.accent,
              onPressed: save,
            ),
          ),
        ],
      ),
    );
  }
}
