import 'package:begzar/core/domain/errors/user_facing_error_keys.dart';
import 'package:begzar/core/layout/app_layout.dart';
import 'package:begzar/core/theme/app_palette.dart';
import 'package:begzar/core/widgets/directional_glyph.dart';
import 'package:begzar/core/widgets/ink_dialog.dart';
import 'package:begzar/core/widgets/top_error_popup.dart';
import 'package:begzar/l10n/app_localizations.dart';
import 'package:begzar/modules/premium/presentation/controllers/premium_notifier.dart';
import 'package:begzar/modules/premium/presentation/controllers/premium_servers_notifier.dart';
import 'package:begzar/modules/premium/presentation/widgets/premium_server_icon.dart';
import 'package:begzar/modules/scratchpad/domain/chain_rules.dart';
import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_option.dart';
import 'package:begzar/modules/scratchpad/presentation/controllers/scratchpad_notifier.dart';
import 'package:begzar/modules/scratchpad/presentation/scratchpad_labels.dart';
import 'package:begzar/modules/scratchpad/presentation/scratchpad_palette.dart';
import 'package:begzar/modules/scratchpad/presentation/widgets/scratchpad_parts.dart';
import 'package:begzar/modules/settings/presentation/settings_palette.dart';
import 'package:begzar/modules/settings/presentation/widgets/settings_tiles.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:iconsax_flutter/iconsax_flutter.dart';

/// A hop's options, drawn from what its source declares. Every change
/// applies as it is made; Done only closes.
Future<void> showHopOptionsSheet(
  BuildContext context, {
  required String chainId,
  required String hopId,
}) {
  return showScratchpadSheet<void>(
    context,
    builder: (_) => _HopOptionsSheet(chainId: chainId, hopId: hopId),
  );
}

class _HopOptionsSheet extends ConsumerWidget {
  const _HopOptionsSheet({required this.chainId, required this.hopId});

  final String chainId;
  final String hopId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final palette = SettingsPalette.of(context);
    final tones = ScratchpadPalette.of(context);
    final chain = ref.watch(
      scratchpadProvider.select((p) => p.chainById(chainId)),
    );
    final index = chain?.hops.indexWhere((h) => h.id == hopId) ?? -1;
    if (chain == null || index < 0) return const SizedBox.shrink();
    final hop = chain.hops[index];
    final count = chain.hops.length;

    final notifier = ref.read(scratchpadProvider.notifier);
    void set(OptionKey key, Object? value) =>
        notifier.setHopValue(chainId, hopId, key, value);
    final missing = missingFields(hop);
    final options = optionsInChain(chain, index);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(
            AppLayout.settingsSheetPadH.w,
            AppLayout.settingsSheetPadTop.h,
            AppLayout.settingsSheetPadH.w,
            AppLayout.gap8.h,
          ),
          child: Row(
            children: [
              SourceGlyph(kind: hop.kind, size: AppLayout.gap44.w),
              SizedBox(width: AppLayout.gap12.w),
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
                    Text(
                      hop.kind.label(l10n),
                      style: TextStyle(
                        fontSize: AppLayout.text4xl.sp,
                        fontWeight: FontWeight.bold,
                        color: palette.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              AppLayout.settingsSheetPadH.w,
              AppLayout.gap4.h,
              AppLayout.settingsSheetPadH.w,
              AppLayout.gap8.h,
            ),
            child: AnimatedSize(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.topCenter,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // In the scroll, so a long note never squeezes the fields.
                  Padding(
                    padding: EdgeInsets.only(bottom: AppLayout.gap16.h),
                    child: Text(
                      // A WARP or MASQUE hop after another reaches Cloudflare
                      // through it, so what it does to get past a filter no
                      // longer applies.
                      (hop.kind.core == EngineCore.warp ||
                                  hop.kind.core == EngineCore.masque) &&
                              index > 0
                          ? '${hop.kind.blurb(l10n)} ${l10n.scratchpadNestedNote}'
                          : hop.kind.blurb(l10n),
                      style: TextStyle(
                        fontSize: AppLayout.textBase.sp,
                        color: palette.textTertiary,
                        height: 1.35,
                      ),
                    ),
                  ),
                  for (final option in options)
                    Padding(
                      key: ValueKey('${hop.id}/${option.key.name}'),
                      padding: EdgeInsets.only(
                        bottom: AppLayout.settingsSheetFieldGap.h,
                      ),
                      child: _OptionField(
                        option: option,
                        hop: hop,
                        tone: tones.tone(hop.kind),
                        missing: missing.contains(option.key),
                        onChanged: (value) => set(option.key, value),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            AppLayout.settingsSheetPadH.w,
            AppLayout.gap8.h,
            AppLayout.settingsSheetPadH.w,
            AppLayout.settingsSheetPadBottom.h,
          ),
          child: InkFilledButton(
            label: l10n.scratchpadDone,
            color: palette.accent,
            onPressed: () => Navigator.of(context).pop(),
          ),
        ),
      ],
    );
  }
}

/// One option, in the control its kind calls for.
class _OptionField extends StatelessWidget {
  const _OptionField({
    required this.option,
    required this.hop,
    required this.tone,
    required this.missing,
    required this.onChanged,
  });

  final SourceOption option;
  final ChainHop hop;
  final Color tone;
  final bool missing;

  /// Null puts the option back to its default.
  final ValueChanged<Object?> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final option = this.option;
    final value = hop.valueOf(option.key);

    return switch (option) {
      ChoiceOption() => _Labelled(
        label: option.key.label(l10n),
        child: option.choices.length <= 3
            ? InkSegmented<OptionChoice>(
                accent: tone,
                selected: value as OptionChoice,
                onChanged: onChanged,
                segments: [
                  for (final c in option.choices)
                    (value: c, icon: c.icon, label: c.label(l10n)),
                ],
              )
            : _ChoiceField(
                title: option.key.label(l10n),
                choices: option.choices,
                selected: value as OptionChoice,
                onChanged: onChanged,
              ),
      ),
      ToggleOption() => _ToggleField(
        label: option.key.label(l10n),
        hint: switch (option.key) {
          OptionKey.obfuscate => l10n.optionObfuscateHint,
          OptionKey.connSwap => l10n.optionConnSwapHint,
          _ => null,
        },
        value: value as bool,
        onChanged: onChanged,
      ),
      TextOption() => _Labelled(
        label: option.key.label(l10n),
        tag: option.required
            ? l10n.scratchpadRequired
            : l10n.scratchpadOptional,
        tagColor: missing ? ScratchpadPalette.of(context).issue : null,
        child: _TextField(
          initial: value as String,
          hint: option.kind.example,
          keyboard: option.kind.keyboard,
          accent: tone,
          invalid: missing,
          monospace: option.kind != TextKind.plain,
          icon: option.kind.icon,
          onChanged: onChanged,
        ),
      ),
      LocationOption() => _Labelled(
        label: option.key.label(l10n),
        tag: l10n.scratchpadRequired,
        tagColor: missing ? ScratchpadPalette.of(context).issue : null,
        child: _LocationField(
          selected: value is ServerLocation ? value : null,
          invalid: missing,
          onChanged: onChanged,
        ),
      ),
      CountryOption() => _Labelled(
        label: option.key.label(l10n),
        tag: l10n.scratchpadOptional,
        child: _CountryField(
          title: option.key.label(l10n),
          codes: option.codes,
          selected: value as String?,
          onChanged: onChanged,
        ),
      ),
      NumberOption() => _Labelled(
        label: option.key.label(l10n),
        tag: l10n.optionMtuRange(option.min, option.max),
        child: _TextField(
          initial: value?.toString() ?? '',
          hint:
              option.defaultNumber?.toString() ?? OptionChoice.auto.label(l10n),
          keyboard: TextInputType.number,
          accent: tone,
          digitsOnly: true,
          onChanged: (text) {
            // Emptied, it is the engine's to pick again.
            if ((text as String).isEmpty) return onChanged(null);
            final n = int.tryParse(text);
            if (n != null) onChanged(option.clamp(n));
          },
        ),
      ),
    };
  }
}

class _Labelled extends StatelessWidget {
  const _Labelled({
    required this.label,
    required this.child,
    this.tag,
    this.tagColor,
  });

  final String label;
  final Widget child;
  final String? tag;
  final Color? tagColor;

  @override
  Widget build(BuildContext context) {
    final palette = SettingsPalette.of(context);
    final tag = this.tag;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsetsDirectional.only(
            start: AppLayout.gap4.w,
            bottom: AppLayout.gap6.h,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: AppLayout.textBase.sp,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
              ),
              if (tag != null) ...[
                SizedBox(width: AppLayout.gap8.w),
                Flexible(
                  child: Text(
                    tag,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      fontSize: AppLayout.textSm.sp,
                      color: tagColor ?? palette.textMuted,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        child,
      ],
    );
  }
}

/// A choice with too many values for a segmented control: the value in a
/// field, the list in a sheet.
class _ChoiceField extends StatelessWidget {
  const _ChoiceField({
    required this.title,
    required this.choices,
    required this.selected,
    required this.onChanged,
  });

  final String title;
  final List<OptionChoice> choices;
  final OptionChoice selected;
  final ValueChanged<Object> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final core = context.palette;
    final radius = BorderRadius.circular(AppLayout.inkFieldRadius.r);
    return Material(
      color: core.page,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: core.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () async {
          final picked = await showScratchpadChoiceSheet<OptionChoice>(
            context,
            title: title,
            selected: selected,
            entries: [
              for (final c in choices)
                (value: c, label: c.label(l10n), icon: c.icon),
            ],
          );
          if (picked != null) onChanged(picked);
        },
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppLayout.inkFieldPadH.w,
            vertical: AppLayout.inkFieldPadV.h,
          ),
          child: Row(
            children: [
              Icon(selected.icon, size: AppLayout.gap16.sp, color: core.text),
              SizedBox(width: AppLayout.gap8.w),
              Expanded(
                child: Text(selected.label(l10n), style: InkInput.text(core)),
              ),
              Icon(
                DirectionalGlyph.chevron(context),
                size: AppLayout.gap16.sp,
                color: core.faint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A country out of a fixed list, or none, which leaves the pick to the
/// source: the chosen one in a field, the list in a sheet.
class _CountryField extends StatelessWidget {
  const _CountryField({
    required this.title,
    required this.codes,
    required this.selected,
    required this.onChanged,
  });

  final String title;
  final List<String> codes;
  final String? selected;

  /// Null puts it back to automatic.
  final ValueChanged<Object?> onChanged;

  /// Automatic in the sheet: the sheet answers null for a dismissal.
  static const _automatic = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final core = context.palette;
    final radius = BorderRadius.circular(AppLayout.inkFieldRadius.r);
    final named = [
      for (final code in codes) (code: code, name: countryLabel(l10n, code)),
    ]..sort((a, b) => a.name.compareTo(b.name));
    return Material(
      color: core.page,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: core.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () async {
          final picked = await showScratchpadChoiceSheet<String>(
            context,
            title: title,
            selected: selected ?? _automatic,
            emojiOf: (code) => code == _automatic ? null : flagEmoji(code),
            entries: [
              (
                value: _automatic,
                label: l10n.countryAutomatic,
                icon: Iconsax.autobrightness_copy,
              ),
              for (final c in named)
                (value: c.code, label: c.name, icon: Iconsax.flag_copy),
            ],
          );
          if (picked == null) return;
          onChanged(picked == _automatic ? null : picked);
        },
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppLayout.inkFieldPadH.w,
            vertical: AppLayout.inkFieldPadV.h,
          ),
          child: Row(
            children: [
              if (selected case final code?)
                EmojiGlyph(flagEmoji(code), size: AppLayout.gap16.sp)
              else
                Icon(
                  Iconsax.autobrightness_copy,
                  size: AppLayout.gap16.sp,
                  color: core.text,
                ),
              SizedBox(width: AppLayout.gap8.w),
              Expanded(
                child: Text(
                  countryLabel(l10n, selected),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: InkInput.text(core),
                ),
              ),
              Icon(
                DirectionalGlyph.chevron(context),
                size: AppLayout.gap16.sp,
                color: core.faint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One of the subscription's locations: the chosen one in a field, every
/// location the server lists in a sheet. The list is the account page's,
/// asked for when it has not been yet.
class _LocationField extends ConsumerWidget {
  const _LocationField({
    required this.selected,
    required this.invalid,
    required this.onChanged,
  });

  final ServerLocation? selected;
  final bool invalid;
  final ValueChanged<Object> onChanged;

  Future<void> _pick(BuildContext context, WidgetRef ref) async {
    final l10n = context.l10n;
    // The locations are a subscriber's; without one there is nothing to list,
    // and that, not an empty list, is what to say.
    final premium = ref.read(premiumProvider.notifier);
    await premium.ensureRestored();
    if (!context.mounted) return;
    if (!ref.read(premiumProvider).isEntitled) {
      showTopErrorPopup(context, UserFacingErrorKeys.noPremiumMembership);
      return;
    }
    final servers = ref.read(premiumServersProvider.notifier);
    if (ref.read(premiumServersProvider).servers.isEmpty) await servers.load();
    if (!context.mounted) return;
    final locations = [
      for (final server in ref.read(premiumServersProvider).servers)
        if (server.configs.isNotEmpty)
          ServerLocation(
            id: '${server.id}',
            name: server.name,
            flagCode: server.flagCode,
          ),
    ];
    if (locations.isEmpty) {
      showTopErrorPopup(context, UserFacingErrorKeys.scratchpadNoLocations);
      return;
    }
    final picked = await showScratchpadChoiceSheet<ServerLocation?>(
      context,
      title: l10n.optionLocation,
      selected: selected,
      entries: [
        for (final location in locations)
          (value: location, label: location.name, icon: Iconsax.location_copy),
      ],
    );
    if (picked != null) onChanged(picked);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final core = context.palette;
    final selected = this.selected;
    final radius = BorderRadius.circular(AppLayout.inkFieldRadius.r);
    return Material(
      color: core.page,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: invalid ? ScratchpadPalette.of(context).issue : core.line,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _pick(context, ref),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: AppLayout.inkFieldPadH.w,
            vertical: AppLayout.inkFieldPadV.h,
          ),
          child: Row(
            children: [
              if (selected == null)
                Icon(
                  Iconsax.location_copy,
                  size: AppLayout.gap16.sp,
                  color: core.faint,
                )
              else
                PremiumServerIcon(
                  size: AppLayout.gap20.w,
                  flagCode: selected.flagCode,
                ),
              SizedBox(width: AppLayout.gap8.w),
              Expanded(
                child: Text(
                  selected?.name ?? l10n.scratchpadPickLocation,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: selected == null
                      ? InkInput.text(core).copyWith(color: core.faint)
                      : InkInput.text(core),
                ),
              ),
              Icon(
                DirectionalGlyph.chevron(context),
                size: AppLayout.gap16.sp,
                color: core.faint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToggleField extends StatelessWidget {
  const _ToggleField({
    required this.label,
    required this.value,
    required this.onChanged,
    this.hint,
  });

  final String label;
  final String? hint;
  final bool value;
  final ValueChanged<Object> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = SettingsPalette.of(context);
    final hint = this.hint;
    return Row(
      children: [
        Expanded(
          child: Padding(
            padding: EdgeInsetsDirectional.only(start: AppLayout.gap4.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: AppLayout.textBase.sp,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
                if (hint != null) ...[
                  SizedBox(height: AppLayout.gap2.h),
                  Text(
                    hint,
                    style: TextStyle(
                      fontSize: AppLayout.textMd.sp,
                      color: palette.textTertiary,
                      height: 1.3,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        SettingsSwitch(value: value, onChanged: onChanged),
      ],
    );
  }
}

class _TextField extends StatefulWidget {
  const _TextField({
    required this.initial,
    required this.keyboard,
    required this.accent,
    required this.onChanged,
    this.hint,
    this.invalid = false,
    this.monospace = false,
    this.digitsOnly = false,
    this.icon,
  });

  final String initial;
  final String? hint;
  final TextInputType keyboard;
  final Color accent;
  final bool invalid;
  final bool monospace;
  final bool digitsOnly;
  final IconData? icon;
  final ValueChanged<Object> onChanged;

  @override
  State<_TextField> createState() => _TextFieldState();
}

class _TextFieldState extends State<_TextField> {
  late final _controller = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final core = context.palette;
    final base = InkInput.text(core);
    return TextField(
      controller: _controller,
      keyboardType: widget.keyboard,
      autocorrect: false,
      enableSuggestions: false,
      // Keys, addresses and hosts read left to right in every language.
      textDirection: widget.monospace || widget.digitsOnly
          ? TextDirection.ltr
          : null,
      inputFormatters: [
        if (widget.digitsOnly) FilteringTextInputFormatter.digitsOnly,
      ],
      style: widget.monospace
          ? base.copyWith(
              fontFamily: 'monospace',
              fontFamilyFallback: const ['Menlo', 'Courier'],
            )
          : base,
      onChanged: widget.onChanged,
      decoration: InkInput.decoration(
        core,
        accent: widget.accent,
        hint: widget.hint,
        invalid: widget.invalid,
        prefixIcon: widget.icon == null
            ? null
            : Icon(widget.icon, size: AppLayout.gap16.sp),
      ),
    );
  }
}
