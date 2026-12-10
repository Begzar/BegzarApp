import 'dart:io' show Platform;

import 'package:begzar/core/data/local/secure_storage/flutter_secure_storage_provider.dart';
import 'package:begzar/modules/scratchpad/data/datasources/scratchpad_storage.dart';
import 'package:begzar/modules/scratchpad/data/repositories/scratchpad_repository.dart';
import 'package:begzar/modules/scratchpad/domain/chain_rules.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';

final scratchpadRepositoryProvider = Provider<ScratchpadRepository>(
  (ref) => ScratchpadRepository(
    ScratchpadStorage(storage: ref.watch(flutterSecureStorageProvider)),
  ),
);

/// What a chain may hold on this device. A provider, so a test can pin it,
/// and so the editor and the connect path apply the same limits.
///
/// Only iOS is limited: its packet tunnel is an app extension the system
/// ends at about 50 MB. The macOS tunnel is a system extension, with no such
/// ceiling.
final chainLimitsProvider = Provider<ChainLimits>(
  (ref) => !kIsWeb && Platform.isIOS ? ChainLimits.apple : ChainLimits.none,
);
