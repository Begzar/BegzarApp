import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the app runs on a TV: a wide screen across a room, driven by a
/// remote's arrows and its select button rather than a finger.
///
/// Read once, before the first frame, because it decides the orientation and
/// the layout the first frame is drawn in. `main` overrides it with the
/// answer; anything left at the default is a phone.
final isTelevisionProvider = Provider<bool>((ref) => false);

/// The same answer for a widget that has no provider container, as a shared
/// control may not: the app shell puts it above everything it draws, and
/// anything outside that (a test, say) reads as a phone.
class TelevisionScope extends InheritedWidget {
  const TelevisionScope({
    super.key,
    required this.isTelevision,
    required super.child,
  });

  final bool isTelevision;

  static bool of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<TelevisionScope>()
          ?.isTelevision ??
      false;

  @override
  bool updateShouldNotify(TelevisionScope oldWidget) =>
      isTelevision != oldWidget.isTelevision;
}

/// Asks Android whether this is a TV. Every other platform, and an Android
/// that cannot answer, is not one.
Future<bool> loadIsTelevision() async {
  if (kIsWeb || !Platform.isAndroid) return false;
  try {
    const channel = MethodChannel('cloud.begzar.begzar/device_info');
    return await channel.invokeMethod<bool>('isTelevision') ?? false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}

/// How a TV is laid out.
///
/// A TV is 960×540 logical pixels. It keeps the phone's sizes, one design
/// unit to a logical pixel, rather than growing them with the screen; the
/// nav is a rail at the start edge, and each tab is the phone app on a
/// [phone]-sized screen, scaled down whole to the TV's height.
abstract final class TelevisionLayout {
  static const scale = 1.0;

  static Size designSize(Size screen) => screen / scale;

  /// The phone each tab is laid out on: the design's width, and a phone's
  /// height less its status bar and the bottom nav bar the rail replaces.
  static const phone = Size(393, 720);
}
