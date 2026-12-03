import 'dart:convert';

import 'package:begzar/core/data/local/secure_storage/app_secure_storage.dart';

/// Where the Scratchpad profile is kept: the app's secure storage, since a
/// custom WARP or MASQUE profile holds the user's private keys.
class ScratchpadStorage {
  ScratchpadStorage({required AppKeyedStorage storage}) : _storage = storage;

  static const _key = 'scratchpad_profile';

  final AppKeyedStorage _storage;

  /// The stored profile as JSON, or null when there is none or it does not
  /// read as JSON.
  Future<Map<String, Object?>?> read() async {
    final raw = await _storage.read(key: _key);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map ? decoded.cast<String, Object?>() : null;
    } on FormatException {
      return null;
    }
  }

  Future<void> write(Map<String, Object?> json) =>
      _storage.write(key: _key, value: jsonEncode(json));
}
