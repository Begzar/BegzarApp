import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// The phone app in a wide window: a desktop's, or a tablet's on its side.
///
/// Every screen is drawn for a phone held upright. In a window wider than
/// [maxContentWidth] the page still spans it, so its own background runs edge
/// to edge, and its content keeps a phone's width in the middle: the sides
/// are given as safe padding, which every page already keeps inside with its
/// [SafeArea]. Nothing is scaled, unlike the TV's frame, because a desktop
/// window is as tall as a phone's screen or taller.
class WideContentFrame extends StatelessWidget {
  const WideContentFrame({super.key, required this.child});

  /// How wide content grows: a large phone's width, which every screen, the
  /// ad's banner included, is drawn for.
  static const maxContentWidth = 480.0;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final side = (media.size.width - maxContentWidth) / 2;
    if (side <= 0) return child;
    EdgeInsets widen(EdgeInsets insets) => insets.copyWith(
      left: math.max(insets.left, side),
      right: math.max(insets.right, side),
    );
    return MediaQuery(
      data: media.copyWith(
        padding: widen(media.padding),
        viewPadding: widen(media.viewPadding),
      ),
      child: child,
    );
  }
}
