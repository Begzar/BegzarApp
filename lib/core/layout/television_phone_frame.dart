import 'dart:math' as math;

import 'package:begzar/core/layout/television.dart';
import 'package:flutter/widgets.dart';

/// The phone app on a TV, as it is on a phone: a tab, or a layer drawn over
/// the whole app such as the post-connect ad.
///
/// Every screen here is drawn for a phone held upright, and a TV is wide and
/// short. Rather than each screen learning a second layout, it is drawn
/// at a phone's height, [TelevisionLayout.phone], and scaled down whole to
/// the TV's. Across, it spans the whole screen, so each page's own background
/// runs edge to edge; its content keeps a phone's width in the middle,
/// because every page holds it inside a [SafeArea] and the sides are given
/// as safe padding. Sheets and pushed pages inside are the Android app
/// unchanged; the remote's focus and the ring follow the scaling.
class TelevisionPhoneFrame extends StatelessWidget {
  const TelevisionPhoneFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    const phone = TelevisionLayout.phone;
    final scale = math.min(1.0, media.size.height / phone.height);
    final frame = media.size / scale;
    final side = math.max(0.0, (frame.width - phone.width) / 2);
    final padding = EdgeInsets.symmetric(horizontal: side);

    return OverflowBox(
      minWidth: frame.width,
      maxWidth: frame.width,
      minHeight: frame.height,
      maxHeight: frame.height,
      child: Transform.scale(
        scale: scale,
        child: MediaQuery(
          data: media.copyWith(
            size: frame,
            padding: padding,
            viewPadding: padding,
            // A keyboard covers the TV; in the frame's units it covers more.
            viewInsets: media.viewInsets / scale,
          ),
          child: child,
        ),
      ),
    );
  }
}
