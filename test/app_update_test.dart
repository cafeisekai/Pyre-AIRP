import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pyre/services/update_check.dart';

final _apk = List.generate(1000, (i) => i % 251);

String _release(int build, {String? digest}) => jsonEncode({
      'tag_name': 'build-$build',
      'name': 'Pyre AIRP 2.0.1 ($build)',
      'body': 'Isi rilis',
      'assets': [
        {
          'name': 'pyre-airp.apk',
          'url': 'https://api.github.com/aset/1',
          'size': _apk.length,
          'digest': 'sha256:${digest ?? sha256.convert(_apk)}',
        }
      ],
    });

void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('pembaruan'));
  tearDown(() => dir.deleteSync(recursive: true));

  final seen = <http.BaseRequest>[];
  final installed = <String>[];
  AppUpdate make(
      {int current = 16,
      int latest = 17,
      String? digest,
      String token = 'tok',
      bool allowed = true}) {
    seen.clear();
    installed.clear();
    return AppUpdate(
      folder: () async => dir,
      currentBuild: () async => current,
      token: () async => token,
      installer: (p) async {
        installed.add(p);
        return allowed;
      },
      client: () => MockClient((req) async {
        seen.add(req);
        if (req.url.path.endsWith('/latest')) {
          return token.isEmpty
              ? http.Response('{}', 404)
              : http.Response(_release(latest, digest: digest), 200);
        }
        if (req.url.host == 'api.github.com') {
          return http.Response('', 302,
              isRedirect: true, headers: {'location': 'https://berkas.test/a'});
        }
        final from = int.parse(
            RegExp(r'\d+').stringMatch(req.headers['Range'] ?? '0')!);
        return http.Response.bytes(_apk.sublist(from), from > 0 ? 206 : 200);
      }),
    );
  }

  File apk(int b) => File('${dir.path}/pyre-$b.apk');

  test('cek, lanjutkan unduhan, pasang; token hanya untuk GitHub', () async {
    File('${apk(17).path}.part').writeAsBytesSync(_apk.sublist(0, 400));
    final u = make();
    expect((await u.check())!.latestVersion, '2.0.1');
    expect(u.stage, UpdateStage.available);
    await u.download();
    expect(u.stage, UpdateStage.ready, reason: '${u.error}');
    expect(apk(17).readAsBytesSync(), _apk);
    expect(seen.last.headers['Range'], 'bytes=400-');
    expect(seen.last.headers.keys.map((k) => k.toLowerCase()),
        isNot(contains('authorization')));
    expect(seen[1].headers['Authorization'], 'Bearer tok');
    await u.install();
    expect(installed, [apk(17).path]);
    expect(apk(17).existsSync(), isTrue);
  });

  test('APK tetap ada sampai versi barunya berjalan', () async {
    apk(17).writeAsBytesSync(_apk);
    final before = make();
    await before.cleanUp();
    expect(apk(17).existsSync(), isTrue);
    await before.check();
    expect(before.stage, UpdateStage.ready); // tidak perlu unduh lagi
    await make(current: 17).cleanUp();
    expect(apk(17).existsSync(), isFalse);
  });

  test('unduhan yang isinya berbeda dibuang', () async {
    final u = make(digest: '00');
    await u.check();
    await u.download();
    expect(u.stage, UpdateStage.available);
    expect(u.error, contains('rusak'));
    expect(dir.listSync(), isEmpty);
  });

  test('versi sama, tanpa token, dan izin belum ada', () async {
    final same = make(current: 17);
    expect(await same.check(), isNull);
    expect(same.stage, UpdateStage.latest);

    final anon = make(token: '');
    await anon.check();
    expect(anon.error, contains('privat'));

    apk(17).writeAsBytesSync(_apk);
    final denied = make(allowed: false);
    await denied.check();
    await denied.install();
    expect(denied.stage, UpdateStage.ready);
    expect(denied.error, contains('Izinkan'));
  });

  test('rilis tanpa APK atau bertag lain diabaikan', () {
    expect(parseRelease({'tag_name': 'v1.0', 'assets': []}), isNull);
    expect(parseRelease({'tag_name': 'build-3', 'assets': []}), isNull);
    expect(parseRelease(null), isNull);
  });

  test('CI menamai rilis seperti yang dibaca aplikasi', () {
    final ci = File('.github/workflows/release.yml').readAsStringSync();
    String field(String name) => RegExp('$name: (.+)').firstMatch(ci)!.group(1)!;
    final version = RegExp(r'^version: ([\d.]+)', multiLine: true)
        .firstMatch(File('pubspec.yaml').readAsStringSync())!
        .group(1)!;
    String fill(String s) => s
        .replaceAll(r'${{ steps.versi.outputs.nama }}', version)
        .replaceAll(r'${{ github.run_number }}', '42');
    final info = parseRelease({
      'tag_name': fill(field('tag_name')),
      'name': fill(RegExp(r'name: (Pyre AIRP .+)').firstMatch(ci)!.group(1)!),
      'assets': [
        {'name': 'pyre-airp.apk', 'url': 'x', 'size': 1}
      ],
    });
    expect((info!.build, info.latestVersion), (42, version));
    expect(ci, contains(r'--build-number=${{ github.run_number }}'));
    expect(File('RILIS.md').existsSync(), isTrue);
  });
}
