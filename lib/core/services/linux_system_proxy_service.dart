import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:begzar/core/services/system_proxy_service.dart';
import 'package:flutter/foundation.dart';

/// Runs [program] with [arguments] and answers its output, trimmed, or null
/// when it is missing, fails or does not answer in time.
typedef CommandRunner =
    Future<String?> Function(String program, List<String> arguments);

/// A Linux desktop's proxy settings.
///
/// Desktops keep them in one of two places: GNOME's settings
/// (`org.gnome.system.proxy`), which GNOME, most other desktops, GTK and GIO
/// apps and browsers follow, and KDE's `kioslaverc`, which Plasma, Qt and KDE
/// apps and browsers on KDE follow. Every one this machine has is set, so a
/// browser finds the proxy wherever it looks.
///
/// What each held before is written to a file before anything is changed, and
/// [clearProxy] puts it back from that file. The file outlives the app, so a
/// run that ended without clearing (a crash, a kill) is undone by the next
/// launch's [clearProxy] rather than leaving the desktop pointed at a port
/// nothing answers on.
class LinuxSystemProxyService implements SystemProxyService {
  LinuxSystemProxyService({List<DesktopProxyStore>? stores, File? savedFile})
    : _stores = stores,
      _savedFile = savedFile ?? _defaultSavedFile();

  List<DesktopProxyStore>? _stores;
  final File _savedFile;

  List<DesktopProxyStore> get _available =>
      _stores ??= DesktopProxyStore.onThisMachine();

  @override
  bool get isSupported => _available.isNotEmpty;

  static File _defaultSavedFile() {
    final env = kIsWeb ? const <String, String>{} : Platform.environment;
    final state = env['XDG_STATE_HOME'] ?? '${env['HOME'] ?? '.'}/.local/state';
    return File('$state/begzar/system-proxy-before.json');
  }

  @override
  Future<bool> setProxy({required String host, required int port}) async {
    final stores = _available;
    if (stores.isEmpty) return false;
    // A file already there holds the desktop's own settings from before an
    // earlier set; what is in force now is ours, and not worth keeping.
    if (!await _savedFile.exists()) {
      final before = <String, Map<String, String?>>{};
      for (final store in stores) {
        final values = await store.read();
        // Nothing is changed that could not be put back.
        if (values == null) return false;
        before[store.id] = values;
      }
      try {
        await _savedFile.parent.create(recursive: true);
        await _savedFile.writeAsString(jsonEncode(before));
      } catch (_) {
        return false;
      }
    }
    for (final store in stores) {
      if (!await store.point(host, port)) {
        await clearProxy();
        return false;
      }
    }
    return true;
  }

  @override
  Future<bool> clearProxy() async {
    final stores = _available;
    if (stores.isEmpty) return false;
    final Map<String, dynamic> before;
    try {
      if (!await _savedFile.exists()) return true;
      before =
          jsonDecode(await _savedFile.readAsString()) as Map<String, dynamic>;
    } catch (_) {
      return false;
    }
    var ok = true;
    for (final store in stores) {
      final values = before[store.id];
      if (values is! Map) continue;
      final restored = await store.restore(
        values.map((key, value) => MapEntry('$key', value as String?)),
      );
      if (!restored) ok = false;
    }
    if (ok) {
      try {
        await _savedFile.delete();
      } catch (_) {}
    }
    return ok;
  }
}

/// One place a desktop keeps its proxy settings.
abstract class DesktopProxyStore {
  /// The key its values are kept under in the saved file.
  String get id;

  /// Every value [point] changes, as the store holds it; null for a value it
  /// does not hold. Null for the whole read when the store cannot be read.
  Future<Map<String, String?>?> read();

  /// Points the store's HTTP and HTTPS proxy at `host:port`.
  Future<bool> point(String host, int port);

  /// Writes back what [read] answered.
  Future<bool> restore(Map<String, String?> values);

  /// The stores this machine has.
  static List<DesktopProxyStore> onThisMachine({
    CommandRunner run = runCommand,
  }) {
    if (kIsWeb || !Platform.isLinux) return const [];
    final env = Platform.environment;
    return [
      if (GnomeProxyStore.installed()) GnomeProxyStore(run: run),
      if (KdeProxyStore.inUse(env)) ?KdeProxyStore.installed(run: run),
    ];
  }

  static Future<String?> runCommand(
    String program,
    List<String> arguments,
  ) async {
    try {
      final result = await Process.run(
        program,
        arguments,
      ).timeout(const Duration(seconds: 5));
      return result.exitCode == 0 ? '${result.stdout}'.trim() : null;
    } catch (_) {
      return null;
    }
  }

  /// Whether [program] is an executable on PATH, found without running it.
  static bool onPath(String program) {
    final path = Platform.environment['PATH'] ?? '';
    for (final dir in path.split(':')) {
      if (dir.isEmpty) continue;
      if (File('$dir/$program').existsSync()) return true;
    }
    return false;
  }
}

/// GNOME's proxy settings, through `gsettings`. Values are kept as gsettings
/// prints them, which is also what it takes back.
class GnomeProxyStore implements DesktopProxyStore {
  GnomeProxyStore({required CommandRunner run}) : _run = run;

  final CommandRunner _run;

  static const _proxy = 'org.gnome.system.proxy';
  static const _http = 'org.gnome.system.proxy.http';
  static const _https = 'org.gnome.system.proxy.https';

  static const _keys = [
    (_proxy, 'mode'),
    (_http, 'host'),
    (_http, 'port'),
    (_https, 'host'),
    (_https, 'port'),
  ];

  /// Whether the schema is installed; a desktop without it has nothing here
  /// to set.
  static bool installed() {
    try {
      final result = Process.runSync('gsettings', ['list-schemas']);
      return result.exitCode == 0 &&
          LineSplitter.split('${result.stdout}').contains(_proxy);
    } catch (_) {
      return false;
    }
  }

  @override
  String get id => 'gnome';

  Future<String?> _gsettings(List<String> arguments) =>
      _run('gsettings', arguments);

  @override
  Future<Map<String, String?>?> read() async {
    final values = <String, String?>{};
    for (final (schema, key) in _keys) {
      final value = await _gsettings(['get', schema, key]);
      if (value == null) return null;
      values['$schema $key'] = value;
    }
    return values;
  }

  @override
  Future<bool> point(String host, int port) async {
    final quotedHost = "'$host'";
    final writes = [
      [_http, 'host', quotedHost],
      [_http, 'port', '$port'],
      [_https, 'host', quotedHost],
      [_https, 'port', '$port'],
      // Last, so the desktop never follows a half-written proxy.
      [_proxy, 'mode', "'manual'"],
    ];
    for (final write in writes) {
      if (await _gsettings(['set', ...write]) == null) return false;
    }
    return true;
  }

  @override
  Future<bool> restore(Map<String, String?> values) async {
    var ok = true;
    // The mode first, so the desktop stops following the engine before its
    // address changes back.
    final order = [
      (_proxy, 'mode'),
      ..._keys.where((k) => k != (_proxy, 'mode')),
    ];
    for (final (schema, key) in order) {
      final value = values['$schema $key'];
      if (value == null) continue;
      if (await _gsettings(['set', schema, key, value]) == null) ok = false;
    }
    return ok;
  }
}

/// KDE's proxy settings: the `Proxy Settings` group of `kioslaverc`, through
/// `kreadconfig` and `kwriteconfig` (Plasma 6's, or Plasma 5's). A value the
/// file never held is deleted again on restore, rather than left written.
class KdeProxyStore implements DesktopProxyStore {
  KdeProxyStore({
    required CommandRunner run,
    required String reader,
    required String writer,
  }) : _run = run,
       _reader = reader,
       _writer = writer;

  final CommandRunner _run;
  final String _reader;
  final String _writer;

  static const _file = 'kioslaverc';
  static const _group = 'Proxy Settings';
  static const _keys = ['ProxyType', 'httpProxy', 'httpsProxy'];

  /// What `kreadconfig` answers for a key the file does not hold.
  static const _unset = '__begzar_unset__';

  /// Whether the session is KDE's. Its tools can be installed anywhere, and
  /// writing `kioslaverc` under another desktop sets nothing anyone reads.
  static bool inUse(Map<String, String> env) =>
      (env['XDG_CURRENT_DESKTOP'] ?? '').toUpperCase().contains('KDE');

  /// The store, with whichever Plasma's tools are installed; null with none.
  static KdeProxyStore? installed({required CommandRunner run}) {
    for (final version in const ['6', '5']) {
      final reader = 'kreadconfig$version';
      final writer = 'kwriteconfig$version';
      if (DesktopProxyStore.onPath(reader) &&
          DesktopProxyStore.onPath(writer)) {
        return KdeProxyStore(run: run, reader: reader, writer: writer);
      }
    }
    return null;
  }

  @override
  String get id => 'kde';

  List<String> _at(String key) => [
    '--file',
    _file,
    '--group',
    _group,
    '--key',
    key,
  ];

  Future<bool> _write(String key, String value) async =>
      await _run(_writer, [..._at(key), value]) != null;

  /// Tells running KDE apps to read the proxy again. Plasma 5 and 6 name the
  /// signal differently; neither answering is not a failure, since a new app
  /// reads the file anyway.
  Future<void> _announce() async {
    for (final signal in const [
      'org.kde.KIO.Scheduler.reparseSlaveConfiguration',
      'org.kde.KIO.Scheduler.reparseConfiguration',
    ]) {
      await _run('dbus-send', [
        '--type=signal',
        '/KIO/Scheduler',
        signal,
        'string:',
      ]);
    }
  }

  @override
  Future<Map<String, String?>?> read() async {
    final values = <String, String?>{};
    for (final key in _keys) {
      final value = await _run(_reader, [..._at(key), '--default', _unset]);
      if (value == null) return null;
      values[key] = value == _unset ? null : value;
    }
    return values;
  }

  @override
  Future<bool> point(String host, int port) async {
    // KDE writes a proxy as its URL and port, apart.
    final proxy = 'http://$host $port';
    final ok =
        await _write('httpProxy', proxy) &&
        await _write('httpsProxy', proxy) &&
        // 1 is a manual proxy. Last, so nothing follows a half-written one.
        await _write('ProxyType', '1');
    await _announce();
    return ok;
  }

  @override
  Future<bool> restore(Map<String, String?> values) async {
    var ok = true;
    // The type first, so apps stop following the engine before its address
    // changes back.
    for (final key in ['ProxyType', ..._keys.where((k) => k != 'ProxyType')]) {
      final value = values[key];
      final done = value == null
          ? await _run(_writer, [..._at(key), '--delete']) != null
          : await _write(key, value);
      if (!done) ok = false;
    }
    await _announce();
    return ok;
  }
}
