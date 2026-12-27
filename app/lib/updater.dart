import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

const _releases = 'https://api.github.com/repos/TAKIGOKUL/personal-job-finder-radar/releases?per_page=20';

class Release {
  const Release(this.build, this.name, this.url, this.size, this.sha256);
  final int build;
  final String name, url;
  final int size;
  final String? sha256;

  /// The newest app release (tags look like app-v1.0.12) that has an APK.
  static Release? newest(List<dynamic> releases) {
    Release? best;
    for (final r in releases.cast<Map<String, dynamic>>()) {
      final m = RegExp(r'^app-v([\d.]+)\.(\d+)$').firstMatch('${r['tag_name']}');
      if (m == null || r['draft'] == true) continue;
      final apk = (r['assets'] as List).cast<Map<String, dynamic>>().where((a) => '${a['name']}'.endsWith('.apk') && a['state'] == 'uploaded').firstOrNull;
      final build = int.parse(m[2]!);
      if (apk == null || (best != null && build <= best.build)) continue;
      final digest = '${apk['digest'] ?? ''}';
      best = Release(build, '${m[1]}.$build', apk['browser_download_url'] as String, apk['size'] as int, digest.startsWith('sha256:') ? digest.substring(7) : null);
    }
    return best;
  }
}

enum UpdateState { idle, checking, current, available, downloading, ready, failed }

/// Looks for a newer APK on GitHub Releases. It downloads only when asked, and never the same build twice.
class Updater extends ChangeNotifier {
  static const _ch = MethodChannel('job_radar/install');
  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  UpdateState state = UpdateState.idle;
  String version = '';
  int build = 0;
  Release? release;
  double progress = 0;
  String? error;

  void _to(UpdateState s, [String? e]) {
    state = s;
    error = e;
    notifyListeners();
  }

  Future<File> _file(Release r) async => File('${(await getTemporaryDirectory()).path}/updates/job-radar-${r.build}.apk');

  DateTime? _checked;
  bool _askedPermission = false;

  /// Back in the app: carries on after the install permission, or looks for a newer version now and then.
  Future<void> resumed() async {
    if (_askedPermission) {
      _askedPermission = false;
      return install(asked: true);
    }
    if (_checked != null && DateTime.now().difference(_checked!).inMinutes >= 30) await check();
  }

  Future<void> check() async {
    if (state == UpdateState.checking || state == UpdateState.downloading) return;
    final info = await PackageInfo.fromPlatform();
    version = info.version;
    build = int.tryParse(info.buildNumber) ?? 0;
    if (!supported) return notifyListeners();
    _to(UpdateState.checking);
    try {
      final r = await http.get(Uri.parse(_releases), headers: {'Accept': 'application/vnd.github+json'}).timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) throw Exception('GitHub answered ${r.statusCode}');
      _checked = DateTime.now();
      release = Release.newest(jsonDecode(r.body) as List);
      if (release == null || release!.build <= build) {
        await _clean(null);
        return _to(UpdateState.current);
      }
      final f = await _file(release!);
      _to(await f.exists() && await _valid(f, release!) ? UpdateState.ready : UpdateState.available);
    } catch (e) {
      _to(UpdateState.failed, 'Couldn’t check for updates: $e');
    }
  }

  Future<bool> _valid(File f, Release r) async {
    if (await f.length() != r.size) return false;
    return r.sha256 == null || (await sha256.bind(f.openRead()).first).toString() == r.sha256;
  }

  /// Removes old downloads, except the file called [keep].
  Future<void> _clean(String? keep) async {
    final dir = Directory('${(await getTemporaryDirectory()).path}/updates');
    if (!await dir.exists()) return;
    await for (final f in dir.list()) {
      if (f.path != keep) await f.delete();
    }
  }

  /// Downloads the newest version, then opens the installer.
  Future<void> download() async {
    // The offer may be old by now, so look again first.
    if (_checked == null || DateTime.now().difference(_checked!).inMinutes >= 5) {
      await check();
      if (state == UpdateState.ready) return install();
      if (state != UpdateState.available) return;
    }
    final r = release;
    if (r == null || state == UpdateState.downloading) return;
    progress = 0;
    _to(UpdateState.downloading);
    final client = http.Client();
    try {
      final f = await _file(r), part = File('${f.path}.part');
      await _clean(null);
      await f.parent.create(recursive: true);
      final res = await client.send(http.Request('GET', Uri.parse(r.url)));
      if (res.statusCode != 200) throw Exception('GitHub answered ${res.statusCode}');
      final out = part.openWrite();
      var got = 0, shown = 0;
      await for (final chunk in res.stream.timeout(const Duration(seconds: 30))) {
        out.add(chunk);
        got += chunk.length;
        final pct = got * 100 ~/ r.size;
        if (pct != shown) {
          shown = pct;
          progress = got / r.size;
          notifyListeners();
        }
      }
      await out.close();
      if (!await _valid(part, r)) throw Exception('the file arrived damaged');
      await part.rename(f.path);
      _to(UpdateState.ready);
      await install();
    } catch (e) {
      _to(UpdateState.failed, 'Download failed: $e');
    } finally {
      client.close();
    }
  }

  /// Opens Android's installer. Android accepts the update only if it is signed with this app's key.
  Future<void> install({bool asked = false}) async {
    try {
      final ok = await _ch.invokeMethod<bool>('install', {'path': (await _file(release!)).path, 'quiet': asked});
      if (ok == false) {
        _askedPermission = !asked;
        _to(UpdateState.ready, 'Allow installs from Job Radar in Android’s settings, then come back here.');
      }
    } on PlatformException catch (e) {
      _to(UpdateState.ready, 'Couldn’t open the installer: ${e.message}');
    }
  }
}
