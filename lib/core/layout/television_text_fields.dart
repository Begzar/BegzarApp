import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Text fields under a TV remote.
///
/// A text field keeps every arrow for its caret, so a remote that reached one
/// could never leave it; and Android puts the on-screen keyboard up the
/// moment a field takes focus, where it takes the arrows too. On a TV, up and
/// down leave the field for the control above or below, the keyboard stays
/// down while the remote passes through, and select on the field brings it
/// up to type. Left and right still move the caret.
abstract final class TelevisionTextFields {
  static var _installed = false;

  static void install() {
    if (_installed) return;
    _installed = true;
    FocusManager.instance.addEarlyKeyEventHandler(_onKey);
    FocusManager.instance.addListener(_onFocus);
  }

  /// The field the focused node belongs to, if the focus is a field's own.
  static EditableTextState? _focusedField() {
    final node = FocusManager.instance.primaryFocus;
    final field = node?.context?.findAncestorStateOfType<EditableTextState>();
    if (field == null || field.widget.focusNode != node) return null;
    return field;
  }

  static void _onFocus() {
    if (_focusedField() == null) return;
    // After the frame, when the field has opened its input connection and
    // asked for the keyboard.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (_focusedField() == null) return;
      SystemChannels.textInput.invokeMethod<void>('TextInput.hide');
    });
  }

  static KeyEventResult _onKey(KeyEvent event) {
    final field = _focusedField();
    if (field == null) return KeyEventResult.ignored;
    final key = event.logicalKey;
    final isDown = event is KeyDownEvent || event is KeyRepeatEvent;

    final direction = switch (key) {
      LogicalKeyboardKey.arrowUp => TraversalDirection.up,
      LogicalKeyboardKey.arrowDown => TraversalDirection.down,
      _ => null,
    };
    if (direction != null) {
      if (isDown) field.widget.focusNode.focusInDirection(direction);
      return KeyEventResult.handled;
    }
    if (key == LogicalKeyboardKey.select) {
      if (isDown) SystemChannels.textInput.invokeMethod<void>('TextInput.show');
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }
}
