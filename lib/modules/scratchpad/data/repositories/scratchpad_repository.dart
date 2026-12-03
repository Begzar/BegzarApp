import 'package:begzar/modules/scratchpad/data/datasources/scratchpad_storage.dart';
import 'package:begzar/modules/scratchpad/data/dtos/scratchpad_profile_dto.dart';
import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';

/// Loads and saves the Scratchpad profile.
class ScratchpadRepository {
  ScratchpadRepository(this._storage);

  final ScratchpadStorage _storage;

  /// The stored profile, or null when nothing was stored or storage could
  /// not be read. A profile that cannot be read is never a reason to fail:
  /// Scratchpad then starts as it does on a new install, from its default.
  Future<ScratchpadProfile?> load() async {
    try {
      final json = await _storage.read();
      return json == null ? null : ScratchpadProfileDto.fromJson(json);
    } catch (_) {
      return null;
    }
  }

  /// Saves [profile]. A failed write is dropped: the profile in memory is
  /// still what the next connect reads.
  Future<void> save(ScratchpadProfile profile) async {
    try {
      await _storage.write(ScratchpadProfileDto.toJson(profile));
    } catch (_) {}
  }
}
