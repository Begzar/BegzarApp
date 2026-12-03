import 'package:begzar/core/layout/app_layout.dart';
import 'package:begzar/core/widgets/app_glass_dialog.dart';
import 'package:begzar/core/theme/app_palette.dart';
import 'package:begzar/core/widgets/ink_dialog.dart';
import 'package:begzar/l10n/app_localizations.dart';
import 'package:begzar/modules/settings/domain/entities/dns_server.dart';
import 'package:begzar/modules/settings/presentation/controllers/settings_notifier.dart';
import 'package:begzar/modules/settings/presentation/settings_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

/// Asks for the DNS servers the tunnel resolves through: a primary, which is
/// required, and a secondary, asked when the primary does not answer, which
/// is not. The common public resolvers are a tap away, each with its pair.
Future<void> showDnsServerDialog(
  BuildContext context, {
  required String primary,
  required String secondary,
}) {
  return showDialog<void>(
    context: context,
    barrierColor: AppPalette.scrim.withValues(alpha: AppLayout.scrimAlpha),
    builder: (dialogContext) =>
        _DnsServerDialog(primary: primary, secondary: secondary),
  );
}

typedef _DnsSuggestion = ({
  String primary,
  String secondary,
  String Function(AppLocalizations) label,
});

const _suggestions = <_DnsSuggestion>[
  (primary: '8.8.8.8', secondary: '8.8.4.4', label: _googleLabel),
  (primary: '1.1.1.1', secondary: '1.0.0.1', label: _cloudflareLabel),
  (primary: '4.2.2.4', secondary: '4.2.2.2', label: _level3Label),
  (
    primary: '208.67.222.222',
    secondary: '208.67.220.220',
    label: _openDnsLabel,
  ),
];

String _googleLabel(AppLocalizations l10n) => l10n.dnsGoogle;
String _cloudflareLabel(AppLocalizations l10n) => l10n.dnsCloudflare;
String _level3Label(AppLocalizations l10n) => l10n.dnsLevel3;
String _openDnsLabel(AppLocalizations l10n) => l10n.dnsOpenDns;

class _DnsServerDialog extends ConsumerStatefulWidget {
  const _DnsServerDialog({required this.primary, required this.secondary});

  final String primary;
  final String secondary;

  @override
  ConsumerState<_DnsServerDialog> createState() => _DnsServerDialogState();
}

class _DnsServerDialogState extends ConsumerState<_DnsServerDialog> {
  late final TextEditingController _primary = TextEditingController(
    text: widget.primary,
  );
  late final TextEditingController _secondary = TextEditingController(
    text: widget.secondary,
  );
  final FocusNode _secondaryFocus = FocusNode();

  /// The field the last save was refused for, until it is edited.
  DnsField? _invalid;

  @override
  void dispose() {
    _primary.dispose();
    _secondary.dispose();
    _secondaryFocus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final refused = await ref
        .read(settingsProvider.notifier)
        .setDnsServers(primary: _primary.text, secondary: _secondary.text);
    if (!mounted) return;

    if (refused != null) {
      setState(() => _invalid = refused);
      return;
    }
    Navigator.of(context).pop();
  }

  void _useSuggestion(_DnsSuggestion suggestion) {
    setState(() {
      _primary.text = suggestion.primary;
      _secondary.text = suggestion.secondary;
      _invalid = null;
    });
  }

  void _edited(DnsField field) {
    // Edits redraw the chips too, which mark the pair the fields hold.
    setState(() {
      if (_invalid == field) _invalid = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final palette = SettingsPalette.of(context);

    return AppGlassDialog(
      padding: EdgeInsets.all(AppLayout.inkDialogPad.w),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: InkDialogEmblem(
                icon: Iconsax.shield_tick_copy,
                color: palette.accent,
              ),
            ),
            SizedBox(height: AppLayout.inkDialogEmblemGap.h),
            InkDialogText(
              title: l10n.dnsDialogTitle,
              message: l10n.dnsDialogPrompt,
              textAlign: TextAlign.start,
            ),
            SizedBox(height: AppLayout.inkDialogSectionGap.h),
            ..._field(
              palette,
              label: l10n.dnsPrimaryLabel,
              controller: _primary,
              hint: '8.8.8.8',
              field: DnsField.primary,
              error: l10n.dnsDialogInvalid,
              action: TextInputAction.next,
              onSubmitted: (_) => _secondaryFocus.requestFocus(),
            ),
            SizedBox(height: AppLayout.settingsDnsSuggestGap.h),
            ..._field(
              palette,
              label: l10n.dnsSecondaryLabel,
              controller: _secondary,
              focusNode: _secondaryFocus,
              hint: '8.8.4.4',
              field: DnsField.secondary,
              error: l10n.dnsDialogInvalidSecondary,
              action: TextInputAction.done,
              onSubmitted: (_) => _save(),
            ),
            SizedBox(height: AppLayout.inkDialogSectionGap.h),
            Text(l10n.dnsDialogCommon, style: _labelStyle(palette)),
            SizedBox(height: AppLayout.settingsDnsSuggestTop.h),
            Wrap(
              spacing: AppLayout.inkChipGap.w,
              runSpacing: AppLayout.inkChipGap.h,
              children: [
                for (final suggestion in _suggestions)
                  _chip(palette, l10n, suggestion),
              ],
            ),
            SizedBox(height: AppLayout.inkDialogActionsGap.h),
            InkDialogActions(
              cancelLabel: l10n.cancel,
              onCancel: () => Navigator.of(context).pop(),
              action: InkFilledButton(
                label: l10n.save,
                color: palette.accent,
                onPressed: _save,
              ),
            ),
          ],
        ),
      ),
    );
  }

  TextStyle _labelStyle(SettingsPalette palette) => TextStyle(
    color: palette.sectionLabel,
    fontSize: AppLayout.textMd.sp,
    fontWeight: FontWeight.w600,
  );

  /// A labelled address field, with [error] under it while a save was
  /// refused for [field].
  ///
  /// The keyboard is a text one: a number pad has no colon, so an IPv6
  /// resolver could not be typed. Corrections are off, because an address
  /// is not a word.
  List<Widget> _field(
    SettingsPalette palette, {
    required String label,
    required TextEditingController controller,
    required String hint,
    required DnsField field,
    required String error,
    required TextInputAction action,
    required ValueChanged<String> onSubmitted,
    FocusNode? focusNode,
  }) {
    final invalid = _invalid == field;
    return [
      Text(label, style: _labelStyle(palette)),
      SizedBox(height: AppLayout.settingsDnsSuggestTop.h),
      TextField(
        controller: controller,
        focusNode: focusNode,
        style: InkInput.text(context.palette),
        keyboardType: TextInputType.text,
        textInputAction: action,
        autocorrect: false,
        enableSuggestions: false,
        textCapitalization: TextCapitalization.none,
        textDirection: TextDirection.ltr,
        cursorColor: palette.accent,
        onChanged: (_) => _edited(field),
        onSubmitted: onSubmitted,
        decoration: InkInput.decoration(
          context.palette,
          accent: palette.accent,
          hint: hint,
          invalid: invalid,
        ),
      ),
      if (invalid) ...[
        SizedBox(height: AppLayout.settingsDnsInvalidGap.h),
        Text(
          error,
          style: TextStyle(
            color: palette.invalidInput,
            fontSize: AppLayout.textMd.sp,
          ),
        ),
      ],
    ];
  }

  /// A resolver pair to fill both fields with, marked while its primary is
  /// the one typed.
  Widget _chip(
    SettingsPalette palette,
    AppLocalizations l10n,
    _DnsSuggestion suggestion,
  ) {
    final chosen = _primary.text.trim() == suggestion.primary;
    final radius = BorderRadius.circular(AppLayout.inkChipRadius.r);

    return Material(
      color: chosen
          ? palette.accent.withValues(alpha: _chosenFillAlpha)
          : palette.cardRaised,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: chosen
              ? palette.accent.withValues(alpha: _chosenRimAlpha)
              : palette.borderSoft,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _useSuggestion(suggestion),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppLayout.inkChipPadH.w,
            vertical: AppLayout.inkChipPadV.h,
          ),
          child: Text(
            l10n.dnsChipLabel(suggestion.label(l10n), suggestion.primary),
            style: TextStyle(
              color: chosen ? palette.accent : palette.textSecondary,
              fontSize: AppLayout.textBase.sp,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  static const _chosenFillAlpha = 0.12;
  static const _chosenRimAlpha = 0.35;
}
