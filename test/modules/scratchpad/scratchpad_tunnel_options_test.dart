import 'dart:convert';

import 'package:begzar/core/data/local/secure_storage/flutter_secure_storage_provider.dart';
import 'package:begzar/core/providers/analytics_provider.dart';
import 'package:begzar/modules/connection/di/connection_providers.dart';
import 'package:begzar/modules/scratchpad/data/dtos/scratchpad_profile_dto.dart';
import 'package:begzar/modules/scratchpad/domain/entities/chain_plan.dart';
import 'package:begzar/modules/scratchpad/domain/entities/scratchpad_profile.dart';
import 'package:begzar/modules/scratchpad/domain/entities/source_kind.dart';
import 'package:begzar/modules/scratchpad/presentation/controllers/scratchpad_notifier.dart';
import 'package:begzar/modules/settings/di/settings_providers.dart';
import 'package:begzar/modules/settings/presentation/controllers/settings_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/memory_keyed_storage.dart';
import '../../support/recording_analytics.dart';
import '../connection/connection_test_doubles.dart';

/// Scratchpad, while it is on, decides how traffic comes in, and the options
/// every connect and every check of the live tunnel read say so.
void main() {
  const plan = ChainPlan(
    chain: ScratchpadChain(id: 'c'),
    hops: [TunnelHop(ChainHop(id: 'w', kind: SourceKind.warp))],
    traffic: TrafficPlan(),
  );

  Future<bool> proxyOnlyWith({
    required bool enabled,
    required InboundMode inbound,
    bool settingsProxyOnly = false,
  }) async {
    final connections = FakeConnectionRepository();
    final storage = MemoryKeyedStorage({
      'settings_proxy_only': '$settingsProxyOnly',
      'scratchpad_profile': jsonEncode(
        ScratchpadProfileDto.toJson(
          ScratchpadProfile(
            enabled: enabled,
            traffic: TrafficPlan(inbound: inbound),
          ),
        ),
      ),
    });
    final container = ProviderContainer(
      overrides: [
        connectionRepositoryProvider.overrideWithValue(connections),
        flutterSecureStorageProvider.overrideWithValue(storage),
        experimentalSupportedProvider.overrideWithValue(true),
        analyticsServiceProvider.overrideWithValue(RecordingAnalytics()),
      ],
    );
    addTearDown(container.dispose);
    await container.read(settingsProvider.notifier).ensureLoaded();
    await container.read(scratchpadProvider.notifier).ensureLoaded();

    await container.read(connectionServiceProvider).connectChain(plan);
    return connections.connectOptions.single.proxyOnly;
  }

  test('local proxy only reaches the connect as Proxy Only', () async {
    expect(
      await proxyOnlyWith(enabled: true, inbound: InboundMode.proxy),
      isTrue,
    );
  });

  test('whole device overrides a Proxy Only left on in Settings', () async {
    expect(
      await proxyOnlyWith(
        enabled: true,
        inbound: InboundMode.tun,
        settingsProxyOnly: true,
      ),
      isFalse,
    );
  });

  test('switched off, Settings decides as before', () async {
    expect(
      await proxyOnlyWith(
        enabled: false,
        inbound: InboundMode.proxy,
        settingsProxyOnly: true,
      ),
      isTrue,
    );
  });
}
