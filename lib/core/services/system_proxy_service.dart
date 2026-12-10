import 'dart:io';

import 'package:begzar/core/services/linux_system_proxy_service.dart';
import 'package:begzar/core/services/windows_system_proxy_service.dart';
import 'package:flutter/foundation.dart';

/// The OS proxy settings, pointed at the engine while it runs and handed back
/// afterwards.
///
/// Windows sets WinINET's through its runner; a Linux desktop's through
/// `gsettings`. Everywhere else there is none to take over and every call
/// answers false.
abstract interface class SystemProxyService {
  static final SystemProxyService instance = !kIsWeb && Platform.isLinux
      ? LinuxSystemProxyService()
      : WindowsSystemProxyService.instance;

  /// Whether this platform, and on Linux this desktop, has a system proxy the
  /// app can set.
  bool get isSupported;

  /// Points the system proxy at `host:port` (HTTP and HTTPS), keeping what
  /// it was so [clearProxy] can put it back.
  Future<bool> setProxy({required String host, required int port});

  /// Puts back what [setProxy] replaced. Nothing happens when the app set
  /// nothing.
  Future<bool> clearProxy();
}
