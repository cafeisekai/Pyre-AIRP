// Tema: mode terang/gelap/OLED/sistem, warna benih, dan simpan/muat pilihan.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pyre/models/models.dart' show UiPrefs;
import 'package:pyre/theme.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() {
    EmberColors.debugPlatformBrightness = null;
    EmberColors.systemSeed = null;
  });

  test('id tak dikenal (termasuk tema v1) mengikuti sistem', () {
    for (final id in ['', 'moonlit', 'ember', 'hearth', 'x']) {
      expect(paletteById(id).id, 'sistem');
    }
  });

  test('"sistem" mengikuti mode perangkat, yang lain tetap', () {
    Brightness b(String id, Brightness p) =>
        paletteById(id, platform: p).brightness;
    for (final p in Brightness.values) {
      expect(b('sistem', p), p);
      expect(b('terang', p), Brightness.light);
      expect(b('gelap', p), Brightness.dark);
      expect(b('oled', p), Brightness.dark);
    }
  });

  test('OLED berlatar hitam murni dan panelnya tetap terbedakan', () {
    final p = paletteById('oled');
    expect(p.bgDeep, Colors.black);
    expect(p.scheme.surface, Colors.black);
    expect(p.bgPanel, isNot(Colors.black));
    expect(p.bgElevated, isNot(p.bgPanel));
  });

  test('teks terbaca di setiap tema dan benih', () {
    for (final id in kThemeModes.keys) {
      for (final seed in [kDefaultSeed, const Color(0xFFB8860B), Colors.red]) {
        final p = paletteById(id, seed: seed);
        for (final bg in [p.bgDeep, p.bgPanel, p.bgElevated]) {
          expect(_contrast(p.textHigh, bg), greaterThan(7), reason: id);
          expect(_contrast(p.textMid, bg), greaterThan(4.5), reason: id);
          expect(_contrast(p.success, bg), greaterThan(4.5), reason: id);
          expect(_contrast(p.textDim, bg), greaterThan(3), reason: id);
        }
        expect(_contrast(p.onPrimary, p.primary), greaterThan(4.5));
      }
    }
  });

  test('aksen mengalahkan warna wallpaper, wallpaper mengalahkan bawaan', () {
    Color primary({int? accent}) {
      EmberColors.applyTheme(themeId: 'gelap', accentArgb: accent);
      return EmberColors.primary;
    }

    final bawaan = primary();
    EmberColors.systemSeed = const Color(0xFF00897B);
    final wallpaper = primary();
    expect(wallpaper, isNot(bawaan));
    expect(primary(accent: 0xFFC94A4A), isNot(wallpaper));
    expect(primary(accent: kDefaultSeed.toARGB32()), bawaan);
  });

  test('perubahan mode sistem langsung berlaku', () {
    EmberColors.debugPlatformBrightness = Brightness.light;
    EmberColors.applyTheme(themeId: 'sistem');
    expect(EmberColors.active.brightness, Brightness.light);
    EmberColors.debugPlatformBrightness = Brightness.dark;
    EmberColors.applyTheme(themeId: 'sistem');
    expect(EmberColors.active.brightness, Brightness.dark);
  });

  test('UiPrefs: bawaan, simpan-muat, dan nilai rusak', () {
    final d = UiPrefs.fromJson(const {});
    expect((d.activeThemeId, d.accentArgb), ('sistem', null));
    expect(d.toJson().containsKey('activeThemeId'), isFalse);
    expect(d.toJson().containsKey('accentArgb'), isFalse);
    final r = UiPrefs.fromJson(
        UiPrefs(activeThemeId: 'oled', accentArgb: 0xFFABCDEF).toJson());
    expect((r.activeThemeId, r.accentArgb), ('oled', 0xFFABCDEF));
    final bad = UiPrefs.fromJson({'activeThemeId': 42, 'accentArgb': 'red'});
    expect((bad.activeThemeId, bad.accentArgb), ('sistem', null));
  });

  test('foregroundOnAccent: gelap di warna terang, putih di warna gelap', () {
    expect(foregroundOnAccent(const Color(0xFFFFC84A)), Colors.black87);
    expect(foregroundOnAccent(const Color(0xFF6750A4)), Colors.white);
  });
}
