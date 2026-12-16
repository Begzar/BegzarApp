import 'dart:async';
import 'dart:math';
import 'dart:ui' show ImageFilter;

import 'package:begzar/l10n/app_localizations.dart';
import 'package:flutter/material.dart';

/// The home title while a connect runs: one playful word at a time, drawn at
/// random and replaced every [interval].
///
/// A word leaves upward as the next rises into its place, both through a soft
/// blur. With animations turned off in the system they only cross-fade. A
/// screen reader hears what is happening, "Connecting", and not the words.
class ConnectingWords extends StatefulWidget {
  const ConnectingWords({super.key, required this.style, this.random});

  final TextStyle style;

  /// Pinned by tests; unseeded otherwise.
  final Random? random;

  static const interval = Duration(seconds: 7);

  /// The current language's words.
  static List<String> of(AppLocalizations l10n) =>
      l10n.connectingWords.split('|');

  @override
  State<ConnectingWords> createState() => _ConnectingWordsState();
}

class _ConnectingWordsState extends State<ConnectingWords> {
  static const _swap = Duration(milliseconds: 600);

  /// How far a word travels, in its own heights, and how soft it is at the
  /// far end.
  static const _travel = 0.6;
  static const _blur = 6.0;

  late final Random _random = widget.random ?? Random();
  late final Timer _timer;
  List<String> _words = const [];
  String _word = '';

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(
      ConnectingWords.interval,
      (_) => setState(_pickNext),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _words = ConnectingWords.of(context.l10n);
    if (!_words.contains(_word)) _pickNext();
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  /// Any word but the one on screen, so every change is seen as one.
  void _pickNext() {
    final others = [
      for (final word in _words)
        if (word != _word) word,
    ];
    _word = others[_random.nextInt(others.length)];
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);

    return Semantics(
      label: context.l10n.conn_connecting,
      excludeSemantics: true,
      child: AnimatedSwitcher(
        duration: _swap,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, animation) => still
            ? FadeTransition(opacity: animation, child: child)
            : _Drift(animation: animation, child: child),
        // One line however long the word, shrunk to fit rather than broken
        // in the middle.
        child: FittedBox(
          key: ValueKey(_word),
          fit: BoxFit.scaleDown,
          child: Text(_word, maxLines: 1, style: widget.style),
        ),
      ),
    );
  }
}

class _Drift extends AnimatedWidget {
  const _Drift({required Animation<double> animation, required this.child})
    : super(listenable: animation);

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final animation = listenable as Animation<double>;
    final away = 1 - animation.value;
    final leaving = animation.status == AnimationStatus.reverse;
    final blur = away * _ConnectingWordsState._blur;

    return FractionalTranslation(
      translation: Offset(
        0,
        (leaving ? -away : away) * _ConnectingWordsState._travel,
      ),
      child: Opacity(
        opacity: animation.value,
        child: ImageFiltered(
          enabled: away > 0,
          imageFilter: ImageFilter.blur(
            sigmaX: blur,
            sigmaY: blur,
            tileMode: TileMode.decal,
          ),
          child: child,
        ),
      ),
    );
  }
}
