import 'package:begzar/core/data/local/secure_storage/flutter_secure_storage_provider.dart';
import 'package:begzar/core/providers/analytics_provider.dart';
import 'package:begzar/modules/settings/domain/entities/dns_server.dart';
import 'package:begzar/modules/settings/domain/entities/proxy_exposure.dart';
import 'package:begzar/modules/settings/presentation/controllers/settings_notifier.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/memory_keyed_storage.dart';
import '../../../../support/recording_analytics.dart';

Future<ProviderContainer> _container(RecordingAnalytics analytics) async {
  final container = ProviderContainer(
    overrides: [
      flutterSecureStorageProvider.overrideWithValue(MemoryKeyedStorage()),
      analyticsServiceProvider.overrideWithValue(analytics),
    ],
  );
  addTearDown(container.dispose);
  await container.read(settingsProvider.notifier).ensureLoaded();
  return container;
}

void main() {
  group('SettingsNotifier', () {
    test('should record each toggle under its own name', () async {
      final analytics = RecordingAnalytics();
      final container = await _container(analytics);
      final settings = container.read(settingsProvider.notifier);

      await settings.setProxyOnly(true);
      await settings.setBypassLan(false);
      await settings.setAppExclude(true);
      await settings.setKillSwitch(true);

      expect(analytics.callsTo(#logSettingChanged), [
        {#setting: 'proxy_only', #value: 'on'},
        {#setting: 'bypass_lan', #value: 'off'},
        {#setting: 'app_exclude', #value: 'on'},
        {#setting: 'kill_switch', #value: 'on'},
      ]);
      expect(container.read(settingsProvider).killSwitch, isTrue);
    });

    test('should record the connection mode', () async {
      final analytics = RecordingAnalytics();
      final container = await _container(analytics);

      await container
          .read(settingsProvider.notifier)
          .setConnectionMode(ExposureMode.tunnel);

      expect(container.read(settingsProvider).exposure.tunnel, isTrue);
      expect(analytics.callsTo(#logSettingChanged), [
        {#setting: 'connection_mode', #value: 'tunnel'},
      ]);
    });

    // The resolver a user types is theirs; which kind it was is all analytics
    // needs.
    test('should record a resolver the user named as custom', () async {
      final analytics = RecordingAnalytics();
      final container = await _container(analytics);

      final refused = await container
          .read(settingsProvider.notifier)
          .setDnsServers(primary: '1.1.1.1');

      expect(refused, isNull);
      expect(analytics.callsTo(#logSettingChanged), [
        {#setting: 'dns', #value: 'custom'},
      ]);
    });

    test('should record the fallback resolver as default', () async {
      final analytics = RecordingAnalytics();
      final container = await _container(analytics);

      await container
          .read(settingsProvider.notifier)
          .setDnsServers(primary: '8.8.8.8');

      expect(analytics.callsTo(#logSettingChanged), [
        {#setting: 'dns', #value: 'default'},
      ]);
    });

    // Whether a secondary is set, never its address.
    test('should record a secondary being set and cleared', () async {
      final analytics = RecordingAnalytics();
      final container = await _container(analytics);
      final notifier = container.read(settingsProvider.notifier);

      await notifier.setDnsServers(primary: '8.8.8.8', secondary: '8.8.4.4');
      await notifier.setDnsServers(primary: '8.8.8.8', secondary: '1.0.0.1');
      await notifier.setDnsServers(primary: '8.8.8.8');

      expect(analytics.callsTo(#logSettingChanged), [
        {#setting: 'dns', #value: 'default'},
        {#setting: 'dns_secondary', #value: 'on'},
        {#setting: 'dns', #value: 'default'},
        {#setting: 'dns', #value: 'default'},
        {#setting: 'dns_secondary', #value: 'off'},
      ]);
      expect(container.read(settingsProvider).secondaryDns, isNull);
    });

    test('should record nothing for a resolver it refused', () async {
      final analytics = RecordingAnalytics();
      final container = await _container(analytics);

      final notifier = container.read(settingsProvider.notifier);

      expect(
        await notifier.setDnsServers(primary: 'not-an-address'),
        DnsField.primary,
      );
      expect(
        await notifier.setDnsServers(primary: '1.1.1.1', secondary: '1.1'),
        DnsField.secondary,
      );
      expect(analytics.callsTo(#logSettingChanged), isEmpty);
    });
  });
}
