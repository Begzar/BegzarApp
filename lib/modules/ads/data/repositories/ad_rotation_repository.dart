import 'dart:io' show Platform;
import 'dart:math';

import 'package:begzar/core/data/local/secure_storage/app_secure_storage.dart';
import 'package:begzar/core/services/macos_permissions_service.dart';
import 'package:begzar/modules/ads/domain/ad_rotation.dart';
import 'package:flutter/foundation.dart';

/// Counts each [AdMoment] across restarts, and says what its turn shows.
class AdRotationRepository {
  AdRotationRepository({required AppKeyedStorage storage}) : _storage = storage;

  final AppKeyedStorage _storage;

  /// What this run has counted to, so a store that will not answer still
  /// alternates, and two moments at once never read the same number.
  final Map<AdMoment, int> _counted = {};

  static String keyOf(AdMoment moment) => switch (moment) {
    AdMoment.launch => 'ad_rotation_launches',
    AdMoment.connect => 'ad_rotation_connects',
    AdMoment.failedConnect => 'ad_rotation_failed_connects',
  };

  bool get _storageReady =>
      kIsWeb ||
      !Platform.isMacOS ||
      MacOsPermissionsService.instance.canUseKeychain;

  /// Counts one more [moment] and returns what it is spent on.
  Future<AdTurn> next(AdMoment moment) async {
    final stored = await _read(moment);
    final count = max(stored, _counted[moment] ?? 0) + 1;
    _counted[moment] = count;
    await _write(moment, count);
    return adTurnFor(moment, count);
  }

  Future<int> _read(AdMoment moment) async {
    if (!_storageReady) return 0;
    try {
      return int.tryParse(await _storage.read(key: keyOf(moment)) ?? '') ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<void> _write(AdMoment moment, int count) async {
    if (!_storageReady) return;
    try {
      await _storage.write(key: keyOf(moment), value: '$count');
    } catch (_) {
      // The turn is taken either way; only a restart would repeat it.
    }
  }
}
