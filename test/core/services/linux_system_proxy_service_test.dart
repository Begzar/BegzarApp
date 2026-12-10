import 'dart:convert';
import 'dart:io';

import 'package:begzar/core/services/linux_system_proxy_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// A `gsettings` that keeps its values in a map, as dconf would.
class _FakeGsettings {
  _FakeGsettings(this.values);

  final Map<String, String> values;
  final calls = <List<String>>[];
  bool failSets = false;

  Future<String?> call(String program, List<String> arguments) async {
    expect(program, 'gsettings');
    calls.add(arguments);
    final key = '${arguments[1]} ${arguments[2]}';
    switch (arguments.first) {
      case 'get':
        return values[key];
      case 'set':
        if (failSets) return null;
        values[key] = arguments[3];
        return '';
    }
    return null;
  }
}

Map<String, String> _desktop() => {
  'org.gnome.system.proxy mode': "'none'",
  'org.gnome.system.proxy.http host': "'proxy.lan'",
  'org.gnome.system.proxy.http port': '3128',
  'org.gnome.system.proxy.https host': "''",
  'org.gnome.system.proxy.https port': '0',
};

void main() {
  late Directory dir;
  late File saved;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('system_proxy_test');
    saved = File('${dir.path}/state/begzar/system-proxy-before.json');
  });
  tearDown(() => dir.delete(recursive: true));

  LinuxSystemProxyService service(_FakeGsettings gsettings) =>
      LinuxSystemProxyService(
        stores: [GnomeProxyStore(run: gsettings.call)],
        savedFile: saved,
      );

  test('points the desktop at the engine, then puts its own back', () async {
    final gsettings = _FakeGsettings(_desktop());
    final proxy = service(gsettings);

    expect(await proxy.setProxy(host: '127.0.0.1', port: 10809), isTrue);
    expect(gsettings.values['org.gnome.system.proxy mode'], "'manual'");
    expect(gsettings.values['org.gnome.system.proxy.http host'], "'127.0.0.1'");
    expect(gsettings.values['org.gnome.system.proxy.https port'], '10809');
    // The mode is written last, so the desktop never follows a half-set proxy.
    expect(gsettings.calls.last, [
      'set',
      'org.gnome.system.proxy',
      'mode',
      "'manual'",
    ]);
    expect(await saved.exists(), isTrue);

    expect(await proxy.clearProxy(), isTrue);
    expect(gsettings.values, _desktop());
    expect(await saved.exists(), isFalse);
  });

  test(
    'a second set keeps the desktop\'s settings, not the first set\'s',
    () async {
      final gsettings = _FakeGsettings(_desktop());
      final proxy = service(gsettings);

      await proxy.setProxy(host: '127.0.0.1', port: 10809);
      await proxy.setProxy(host: '127.0.0.1', port: 10810);
      await proxy.clearProxy();

      expect(gsettings.values, _desktop());
    },
  );

  test('a run that never cleared is undone by the next one', () async {
    final gsettings = _FakeGsettings(_desktop());
    await service(gsettings).setProxy(host: '127.0.0.1', port: 10809);

    // A new launch: a new service, the same file.
    expect(await service(gsettings).clearProxy(), isTrue);
    expect(gsettings.values, _desktop());
  });

  test('clearing with nothing set changes nothing', () async {
    final gsettings = _FakeGsettings(_desktop());

    expect(await service(gsettings).clearProxy(), isTrue);
    expect(gsettings.calls, isEmpty);
  });

  test('a desktop that refuses the change is left as it was', () async {
    final gsettings = _FakeGsettings(_desktop())..failSets = true;

    expect(
      await service(gsettings).setProxy(host: '127.0.0.1', port: 10809),
      isFalse,
    );
    expect(gsettings.values, _desktop());
  });

  test('a desktop that cannot be read is not touched', () async {
    final gsettings = _FakeGsettings({});

    expect(
      await service(gsettings).setProxy(host: '127.0.0.1', port: 10809),
      isFalse,
    );
    expect(gsettings.calls.where((c) => c.first == 'set'), isEmpty);
    expect(await saved.exists(), isFalse);
  });

  test('keeps what it replaced as gsettings wrote it', () async {
    final gsettings = _FakeGsettings(_desktop());
    await service(gsettings).setProxy(host: '127.0.0.1', port: 10809);

    final kept = jsonDecode(await saved.readAsString()) as Map;
    expect(kept['gnome']['org.gnome.system.proxy.http host'], "'proxy.lan'");
  });

  group('KDE', () {
    LinuxSystemProxyService both(_FakeGsettings gsettings, _FakeKde kde) =>
        LinuxSystemProxyService(
          stores: [
            GnomeProxyStore(run: gsettings.call),
            KdeProxyStore(
              run: kde.call,
              reader: 'kreadconfig6',
              writer: 'kwriteconfig6',
            ),
          ],
          savedFile: saved,
        );

    test('points kioslaverc at the engine as KDE writes a proxy', () async {
      final kde = _FakeKde({'ProxyType': '0'});
      final proxy = both(_FakeGsettings(_desktop()), kde);

      expect(await proxy.setProxy(host: '127.0.0.1', port: 2081), isTrue);
      expect(kde.values['ProxyType'], '1');
      expect(kde.values['httpProxy'], 'http://127.0.0.1 2081');
      expect(kde.values['httpsProxy'], 'http://127.0.0.1 2081');
      // Running KDE apps are told to read it again.
      expect(kde.signals, isNotEmpty);
    });

    test('puts back what was there, and deletes what was not', () async {
      final kde = _FakeKde({'ProxyType': '0'});
      final gsettings = _FakeGsettings(_desktop());
      final proxy = both(gsettings, kde);

      await proxy.setProxy(host: '127.0.0.1', port: 2081);
      expect(await proxy.clearProxy(), isTrue);

      expect(kde.values, {'ProxyType': '0'});
      expect(gsettings.values, _desktop());
      expect(await saved.exists(), isFalse);
    });

    test('a KDE that cannot be read leaves both desktops alone', () async {
      final kde = _FakeKde({})..failReads = true;
      final gsettings = _FakeGsettings(_desktop());

      expect(
        await both(gsettings, kde).setProxy(host: '127.0.0.1', port: 2081),
        isFalse,
      );
      expect(gsettings.values, _desktop());
      expect(kde.values, isEmpty);
    });

    test('is used only in a KDE session', () {
      expect(KdeProxyStore.inUse({'XDG_CURRENT_DESKTOP': 'KDE'}), isTrue);
      expect(KdeProxyStore.inUse({'XDG_CURRENT_DESKTOP': 'XFCE'}), isFalse);
      expect(KdeProxyStore.inUse({}), isFalse);
    });
  });
}

/// `kreadconfig` and `kwriteconfig` over one group of one file, as Plasma's
/// do: a missing key reads as the default asked for, `--delete` removes one.
class _FakeKde {
  _FakeKde(this.values);

  final Map<String, String> values;
  final signals = <List<String>>[];
  bool failReads = false;

  Future<String?> call(String program, List<String> arguments) async {
    if (program == 'dbus-send') {
      signals.add(arguments);
      return '';
    }
    String arg(String name) => arguments[arguments.indexOf(name) + 1];
    expect(arg('--file'), 'kioslaverc');
    expect(arg('--group'), 'Proxy Settings');
    final key = arg('--key');
    if (program == 'kreadconfig6') {
      if (failReads) return null;
      return values[key] ?? arg('--default');
    }
    if (program == 'kwriteconfig6') {
      if (arguments.contains('--delete')) {
        values.remove(key);
      } else {
        values[key] = arguments.last;
      }
      return '';
    }
    fail('unexpected $program');
  }
}
