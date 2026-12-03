import 'package:begzar/core/layout/app_layout.dart';
import 'package:begzar/l10n/app_localizations.dart';
import 'package:begzar/modules/scratchpad/di/scratchpad_providers.dart';
import 'package:begzar/modules/scratchpad/domain/chain_rules.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:begzar/modules/scratchpad/presentation/controllers/scratchpad_notifier.dart';
import 'package:begzar/modules/scratchpad/presentation/scratchpad_labels.dart';
import 'package:begzar/modules/scratchpad/presentation/widgets/hop_options_sheet.dart';
import 'package:begzar/modules/scratchpad/presentation/widgets/scratchpad_parts.dart';
import 'package:begzar/modules/settings/presentation/settings_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Lists every source; picking one adds it at the end of the chain. A source
/// that asks for something before it can run opens its options straight away.
Future<void> showAddHopSheet(BuildContext context, {required String chainId}) {
  return showScratchpadSheet<void>(
    context,
    builder: (_) => _AddHopSheet(chainId: chainId, host: context),
  );
}

class _AddHopSheet extends ConsumerWidget {
  const _AddHopSheet({required this.chainId, required this.host});

  final String chainId;

  /// The page under the sheet, which raises the options once this closes.
  final BuildContext host;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final palette = SettingsPalette.of(context);
    final notifier = ref.read(scratchpadProvider.notifier);
    final chain = notifier.chain(chainId);
    if (chain == null) return const SizedBox.shrink();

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
            l10n.scratchpadAddHopTitle,
            style: TextStyle(
              fontSize: AppLayout.text4xl.sp,
              fontWeight: FontWeight.bold,
              color: palette.textPrimary,
            ),
          ),
        ),
        for (final kind in SourceKind.values)
          Padding(
            padding: EdgeInsets.only(bottom: AppLayout.gap8.h),
            child: _KindRow(
              kind: kind,
              refusal: addHopRefusal(
                chain,
                kind,
                limits: ref.watch(chainLimitsProvider),
              ),
              onTap: () {
                final hopId = notifier.addHop(chainId, kind);
                Navigator.of(context).pop();
                final added = notifier
                    .chain(chainId)
                    ?.hops
                    .where((h) => h.id == hopId);
                if (hopId != null &&
                    added != null &&
                    added.isNotEmpty &&
                    missingFields(added.first).isNotEmpty) {
                  showHopOptionsSheet(host, chainId: chainId, hopId: hopId);
                }
              },
            ),
          ),
      ],
    );
  }
}

class _KindRow extends ConsumerWidget {
  const _KindRow({
    required this.kind,
    required this.refusal,
    required this.onTap,
  });

  final SourceKind kind;
  final AddHopRefusal? refusal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final palette = SettingsPalette.of(context);
    final refusal = this.refusal;

    return Opacity(
      opacity: refusal == null ? 1 : SettingsPalette.disabledOpacity,
      child: ScratchpadCard(
        onTap: refusal == null ? onTap : null,
        padding: EdgeInsets.all(AppLayout.gap12.w),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SourceGlyph(kind: kind, size: AppLayout.gap40.w),
            SizedBox(width: AppLayout.gap12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: AppLayout.gap6.w,
                    runSpacing: AppLayout.gap4.h,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        kind.label(l10n),
                        style: TextStyle(
                          fontSize: AppLayout.textXl.sp,
                          fontWeight: FontWeight.w600,
                          color: palette.textPrimary,
                        ),
                      ),
                      ...sourceBadges(context, kind),
                    ],
                  ),
                  SizedBox(height: AppLayout.gap4.h),
                  Text(
                    refusal?.label(l10n, ref.watch(chainLimitsProvider)) ??
                        kind.blurb(l10n),
                    style: TextStyle(
                      fontSize: AppLayout.textBase.sp,
                      color: palette.textTertiary,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
