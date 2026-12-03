import 'dart:math' as math;

import 'package:begzar/core/theme/app_palette.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Draws a ring around whatever has focus while the app is driven by keys:
/// a TV remote's arrows, or a keyboard.
///
/// Every control here is styled for a finger, and Material's own focus tint
/// is a faint wash that does not read from across a room. So the ring is
/// drawn once, over the whole app, around the focused widget's box, rather
/// than taught to each control: a button, a switch, a text field or a tile
/// gets it alike, and a new control gets it without asking. A square box gets
/// a circle, which is what the home dial is.
///
/// It follows the focused widget as it scrolls or animates by measuring it
/// after each frame the app draws anyway, and asks for a frame only when the
/// box moved. A touch hides it, because Flutter's highlight mode turns to
/// touch.
class FocusRingOverlay extends StatefulWidget {
  const FocusRingOverlay({super.key, required this.child});

  final Widget child;

  /// How far outside the focused box the ring is drawn, and how thick.
  static const gap = 3.0;
  static const stroke = 2.5;

  @override
  State<FocusRingOverlay> createState() => _FocusRingOverlayState();
}

class _FocusRingOverlayState extends State<FocusRingOverlay> {
  final _ring = ValueNotifier<_Ring?>(null);
  final _key = GlobalKey();
  bool _tracking = false;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_track);
    FocusManager.instance.addHighlightModeListener(_onHighlightMode);
    _track();
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_track);
    FocusManager.instance.removeHighlightModeListener(_onHighlightMode);
    _ring.dispose();
    super.dispose();
  }

  void _onHighlightMode(FocusHighlightMode _) => _track();

  /// Measures after the next frame, and again after every frame while
  /// something has focus. Only a focus change asks for that frame: the
  /// follow-up measures wait for frames the app draws anyway, so a still
  /// screen with a focused control draws nothing.
  void _track() {
    _follow();
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  void _follow() {
    if (_tracking) return;
    _tracking = true;
    SchedulerBinding.instance.addPostFrameCallback(_measure);
  }

  void _measure(Duration _) {
    _tracking = false;
    if (!mounted) return;
    final rect = _focusedRect();
    if (rect != _ring.value) _ring.value = rect;
    if (rect != null) _follow();
  }

  _Ring? _focusedRect() {
    if (FocusManager.instance.highlightMode != FocusHighlightMode.traditional) {
      return null;
    }
    final node = FocusManager.instance.primaryFocus;
    // A scope is where focus lives, not something the user chose.
    if (node == null || node is FocusScopeNode) return null;
    final context = node.context;
    final host = _key.currentContext?.findRenderObject();
    if (context == null || host is! RenderBox || !host.hasSize) return null;
    final box = _controlBox(context);
    if (box == null || !box.attached || !box.hasSize) return null;

    final transform = box.getTransformTo(host);
    final rect = MatrixUtils.transformRect(transform, Offset.zero & box.size);
    // Something as large as the screen is a page that took focus, not a
    // control; a ring around the whole screen says nothing.
    final screen = Offset.zero & host.size;
    if (rect.width * rect.height > screen.width * screen.height * 0.6) {
      return null;
    }
    if (!rect.overlaps(screen)) return null;
    // A TV draws the app scaled down, and the ring's corner with it.
    final scale = box.size.width == 0 ? 1.0 : rect.width / box.size.width;
    return _Ring(rect, scale);
  }

  /// The box the user sees as the control. A text field's focus is its text
  /// alone; the field is the decoration drawn round it.
  RenderBox? _controlBox(BuildContext context) {
    RenderObject? target = context.findRenderObject();
    var depth = 0;
    context.visitAncestorElements((element) {
      if (element.widget is InputDecorator) {
        target = element.findRenderObject();
        return false;
      }
      return ++depth < 24;
    });
    final box = target;
    return box is RenderBox ? box : null;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      key: _key,
      textDirection: TextDirection.ltr,
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: RepaintBoundary(
              child: CustomPaint(
                painter: _RingPainter(_ring, context.palette.accent),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Where the ring goes, and the scale the control is drawn at there.
@immutable
class _Ring {
  const _Ring(this.rect, this.scale);

  final Rect rect;
  final double scale;

  @override
  bool operator ==(Object other) =>
      other is _Ring && other.rect == rect && other.scale == scale;

  @override
  int get hashCode => Object.hash(rect, scale);
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.ring, this.color) : super(repaint: ring);

  final ValueNotifier<_Ring?> ring;
  final Color color;

  /// The corner a long box is drawn with; a square one is drawn round.
  static const _corner = 14.0;

  @override
  void paint(Canvas canvas, Size size) {
    final ring = this.ring.value;
    if (ring == null) return;
    final outer = ring.rect.inflate(FocusRingOverlay.gap);
    final radius = (outer.width - outer.height).abs() < 2
        ? outer.shortestSide / 2
        : math.min(
            _corner * ring.scale + FocusRingOverlay.gap,
            outer.shortestSide / 2,
          );
    final shape = RRect.fromRectAndRadius(outer, Radius.circular(radius));

    canvas.drawRRect(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = FocusRingOverlay.stroke * 3
        ..color = color.withValues(alpha: 0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    canvas.drawRRect(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = FocusRingOverlay.stroke
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.color != color || old.ring != ring;
}
