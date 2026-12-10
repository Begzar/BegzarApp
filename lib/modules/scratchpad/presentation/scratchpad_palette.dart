import 'package:begzar/core/theme/app_palette.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:flutter/material.dart';

/// Scratchpad's colours. A source keeps one hue wherever it is drawn: its
/// card, its chip on a chain, its row in the picker.
final class ScratchpadPalette {
  const ScratchpadPalette(this._core);

  factory ScratchpadPalette.of(BuildContext context) =>
      ScratchpadPalette(context.palette);

  final AppPalette _core;

  /// MASQUE's violet, the one hue no other role in the app uses.
  static const _masqueDark = Color(0xFFB79CFF);
  static const _masqueLight = Color(0xFF6A3FC8);

  /// Psiphon's teal, apart from the connected green and the WARP amber.
  static const _psiphonDark = Color(0xFF5CC8D6);
  static const _psiphonLight = Color(0xFF0E7C8A);

  Color tone(SourceKind kind) => switch (kind) {
    SourceKind.begzarPremium => _core.premiumInk,
    SourceKind.begzarFree => _core.connectedInk,
    SourceKind.warp => _core.warningInk,
    SourceKind.masque =>
      _core.brightness == Brightness.light ? _masqueLight : _masqueDark,
    SourceKind.psiphon =>
      _core.brightness == Brightness.light ? _psiphonLight : _psiphonDark,
  };

  /// The wash behind a source's glyph.
  Color toneWash(SourceKind kind) => tone(kind).withValues(alpha: _washAlpha);
  static const _washAlpha = 0.16;

  /// The line joining one hop to the next.
  Color get connector => _core.lineStrong;

  /// The two ends of a path: the device and the internet.
  Color get terminal => _core.textSecondary;
  Color get terminalWash => _core.surfaceRaised;

  /// A chain that cannot run as it stands.
  Color get issue => _core.warningInk;

  /// The priority number on a chain.
  Color get rank => _core.accent;
  Color get rankWash => _core.accent.withValues(alpha: _washAlpha);

  /// A card lifted while it is dragged.
  Color get dragShadow => _core.shadow;
}
