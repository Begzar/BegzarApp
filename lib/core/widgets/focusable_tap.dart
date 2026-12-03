import 'package:flutter/widgets.dart';

/// A tap target a remote or a keyboard can reach and press as well as a
/// finger.
///
/// A bare `GestureDetector` answers taps only: it never takes focus, so on a
/// TV it cannot be reached with the arrows, and select does nothing. This one
/// is the same detector, put in focus order, and runs [onTap] on select,
/// Enter or Space too. `FocusRingOverlay` draws the ring around it. A null
/// [onTap] takes it out of focus order, as a disabled control should be.
class FocusableTap extends StatelessWidget {
  const FocusableTap({
    super.key,
    required this.onTap,
    required this.child,
    this.behavior,
    this.autofocus = false,
  }) : _gesture = true;

  /// Keys only, for a control whose touch is already handled around it, as
  /// the home dial's press-and-release is.
  const FocusableTap.keys({
    super.key,
    required this.onTap,
    required this.child,
    this.autofocus = false,
  }) : behavior = null,
       _gesture = false;

  final VoidCallback? onTap;
  final Widget child;
  final HitTestBehavior? behavior;
  final bool autofocus;
  final bool _gesture;

  @override
  Widget build(BuildContext context) {
    final onTap = this.onTap;
    return FocusableActionDetector(
      enabled: onTap != null,
      autofocus: autofocus,
      actions: {
        if (onTap != null)
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              onTap();
              return null;
            },
          ),
      },
      child: _gesture
          ? GestureDetector(behavior: behavior, onTap: onTap, child: child)
          : child,
    );
  }
}
