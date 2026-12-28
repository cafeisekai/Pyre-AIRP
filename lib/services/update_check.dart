// Pembaruan dalam aplikasi: cek rilis GitHub, unduh APK, lalu serahkan ke
// pemasang Android. APK disimpan sampai versi barunya benar-benar berjalan,
// jadi pemasangan yang batal atau ditahan Play Protect bisa diulang tanpa
// mengunduh lagi.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

import 'secure_keys.dart';

const String kUpdateRepo = 'cafeisekai/Pyre-AIRP';

/// Slot token GitHub di penyimpanan aman; tidak ikut cadangan.
const String kUpdateTokenSlot = 'github-pembaruan';

class UpdateInfo {
  final int build;
  final String latestVersion;
  final String notes;

  /// Alamat API aset; dengan `Accept: application/octet-stream` isinya APK.
  final String assetUrl;
  final int size;
  final String? sha256;
  const UpdateInfo({
    required this.build,
    required this.latestVersion,
    this.notes = '',
    this.assetUrl = '',
    this.size = 0,
    this.sha256,
  });
}

/// PURE. Rilis GitHub → [UpdateInfo], atau null bila bukan rilis APK kita.
/// Nomor build dari tag `build-<n>` = versionCode APK-nya.
UpdateInfo? parseRelease(Object? json) {
  if (json is! Map) return null;
  final build = RegExp(r'^build-(\d+)$').firstMatch('${json['tag_name']}');
  final assets = json['assets'];
  if (build == null || assets is! List) return null;
  final apk = assets
      .whereType<Map>()
      .where((a) => '${a['name']}'.endsWith('.apk'))
      .firstOrNull;
  if (apk == null) return null;
  final digest = '${apk['digest']}';
  return UpdateInfo(
    build: int.parse(build.group(1)!),
    latestVersion:
        RegExp(r'\d+\.\d+\.\d+').stringMatch('${json['name']}') ??
            'build ${build.group(1)}',
    notes: json['body'] is String ? (json['body'] as String).trim() : '',
    assetUrl: '${apk['url']}',
    size: apk['size'] is int ? apk['size'] as int : 0,
    sha256: digest.startsWith('sha256:') ? digest.substring(7) : null,
  );
}

bool shouldShowUpdateNotice(UpdateInfo? update, String? dismissedVersion) =>
    update != null && update.latestVersion != dismissedVersion;

enum UpdateStage { idle, checking, latest, available, downloading, ready }

class AppUpdate extends ChangeNotifier {
  AppUpdate({
    http.Client Function()? client,
    Future<Directory> Function()? folder,
    Future<int> Function()? currentBuild,
    Future<String> Function()? token,
    Future<bool> Function(String path)? installer,
  })  : _client = client ?? http.Client.new,
        _folder = folder ?? _defaultFolder,
        _currentBuild = currentBuild ?? _packageBuild,
        _token = token ?? (() => SecureKeys.read(kUpdateTokenSlot)),
        _installer = installer ?? _systemInstall;

  static final AppUpdate instance = AppUpdate();

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  final http.Client Function() _client;
  final Future<Directory> Function() _folder;
  final Future<int> Function() _currentBuild;
  final Future<String> Function() _token;
  final Future<bool> Function(String) _installer;

  static Future<Directory> _defaultFolder() async =>
      Directory('${(await getApplicationSupportDirectory()).path}/pembaruan');
  static Future<int> _packageBuild() async =>
      int.tryParse((await PackageInfo.fromPlatform()).buildNumber) ?? 0;
  static Future<bool> _systemInstall(String path) async =>
      await const MethodChannel('pyre/system')
          .invokeMethod<bool>('install', path) ??
      false;

  UpdateStage stage = UpdateStage.idle;
  UpdateInfo? info;
  String? error;

  /// 0–1 selama mengunduh.
  double progress = 0;
  http.Client? _running;

  void _set(UpdateStage s, {String? error}) {
    stage = s;
    this.error = error;
    notifyListeners();
  }

  Future<File> _apk(int build) async =>
      File('${(await _folder()).path}/pyre-$build.apk');

  /// Hapus APK yang versinya sudah berjalan (atau lebih lama).
  Future<void> cleanUp() async {
    final dir = await _folder();
    if (!await dir.exists()) return;
    final current = await _currentBuild();
    await for (final f in dir.list()) {
      final build = RegExp(r'pyre-(\d+)\.apk').firstMatch(f.path)?.group(1);
      if (build != null && int.parse(build) <= current) await f.delete();
    }
  }

  Map<String, String> _headers(String token, String accept) => {
        'Accept': accept,
        if (token.isNotEmpty) 'Authorization': 'Bearer $token',
      };

  Future<UpdateInfo?> check() async {
    if (stage == UpdateStage.checking || stage == UpdateStage.downloading) {
      return info;
    }
    _set(UpdateStage.checking);
    final client = _client();
    try {
      final token = await _token();
      final r = await client
          .get(
              Uri.parse(
                  'https://api.github.com/repos/$kUpdateRepo/releases/latest'),
              headers: _headers(token, 'application/vnd.github+json'))
          .timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) {
        _set(UpdateStage.idle, error: _httpError(r.statusCode, token));
        return null;
      }
      final found = parseRelease(jsonDecode(utf8.decode(r.bodyBytes)));
      if (found == null || found.build <= await _currentBuild()) {
        info = null;
        _set(UpdateStage.latest);
        return null;
      }
      info = found;
      _set(await (await _apk(found.build)).exists()
          ? UpdateStage.ready
          : UpdateStage.available);
      return found;
    } catch (e) {
      debugPrint('[AppUpdate] $e');
      _set(UpdateStage.idle, error: 'Tidak bisa menghubungi GitHub.');
      return null;
    } finally {
      client.close();
    }
  }

  String _httpError(int code, String token) => switch (code) {
        401 => 'Token GitHub salah atau kedaluwarsa.',
        403 || 429 => 'GitHub menolak permintaan ini. Coba lagi nanti.',
        404 when token.isEmpty => 'Repo ini privat. Isi token GitHub dulu.',
        404 => 'Rilis tidak ditemukan. Periksa izin token.',
        _ => 'GitHub menjawab HTTP $code.',
      };

  /// Unduh, melanjutkan sisa unduhan sebelumnya bila ada.
  Future<void> download() async {
    final target = info;
    if (target == null || stage == UpdateStage.downloading) return;
    progress = 0;
    _set(UpdateStage.downloading);
    final client = _running = _client();
    try {
      final apk = await _apk(target.build);
      await apk.parent.create(recursive: true);
      final part = File('${apk.path}.part');
      var have = await part.exists() ? await part.length() : 0;
      if (target.size > 0 && have >= target.size) {
        await part.delete();
        have = 0;
      }
      final token = await _token();
      final range = {if (have > 0) 'Range': 'bytes=$have-'};
      var res = await client.send(http.Request('GET', Uri.parse(target.assetUrl))
        ..followRedirects = false
        ..headers.addAll({
          ..._headers(token, 'application/octet-stream'),
          ...range,
        }));
      final location = res.headers['location'];
      if (res.isRedirect && location != null) {
        // Penyimpanan berkasnya situs lain: token tidak ikut dikirim.
        await res.stream.drain<void>();
        res = await client.send(http.Request('GET', Uri.parse(location))
          ..headers.addAll(range));
      }
      if (res.statusCode != 200 && res.statusCode != 206) {
        return _set(UpdateStage.available,
            error: _httpError(res.statusCode, token));
      }
      if (res.statusCode == 200) have = 0;
      final out = part.openWrite(
          mode: have > 0 ? FileMode.append : FileMode.write);
      var shown = 0.0;
      try {
        await for (final chunk
            in res.stream.timeout(const Duration(seconds: 30))) {
          out.add(chunk);
          have += chunk.length;
          if (target.size > 0) progress = (have / target.size).clamp(0, 1);
          if (progress - shown >= 0.01) {
            shown = progress;
            notifyListeners();
          }
        }
      } finally {
        await out.close();
      }
      final intact = (target.size == 0 || have == target.size) &&
          (target.sha256 == null ||
              '${await sha256.bind(part.openRead()).first}' == target.sha256);
      if (!intact) {
        await part.delete();
        return _set(UpdateStage.available,
            error: 'Unduhan rusak. Coba unduh lagi.');
      }
      await part.rename(apk.path);
      _set(UpdateStage.ready);
    } catch (e) {
      debugPrint('[AppUpdate] $e');
      _set(UpdateStage.available,
          error: _running == null
              ? null
              : 'Unduhan terputus. Ketuk Unduh untuk melanjutkan.');
    } finally {
      _running = null;
      client.close();
    }
  }

  void cancel() {
    final c = _running;
    _running = null;
    c?.close();
  }

  Future<void> install() async {
    final target = info;
    if (target == null || stage != UpdateStage.ready) return;
    final apk = await _apk(target.build);
    if (!await apk.exists()) return _set(UpdateStage.available);
    try {
      final opened = await _installer(apk.path);
      _set(UpdateStage.ready,
          error: opened
              ? null
              : 'Izinkan Pyre memasang aplikasi, lalu ketuk Pasang lagi.');
    } catch (e) {
      debugPrint('[AppUpdate] $e');
      _set(UpdateStage.ready, error: 'Pemasang Android tidak bisa dibuka.');
    }
  }
}

/// Pemeriksaan saat aplikasi dibuka. Tanpa token tidak ada permintaan jaringan.
Future<UpdateInfo?> checkForUpdate() async {
  if (!AppUpdate.supported) return null;
  try {
    await AppUpdate.instance.cleanUp();
    if ((await SecureKeys.read(kUpdateTokenSlot)).isEmpty) return null;
    return await AppUpdate.instance.check();
  } catch (e) {
    debugPrint('[AppUpdate] $e');
    return null;
  }
}
