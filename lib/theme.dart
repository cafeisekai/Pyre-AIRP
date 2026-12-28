import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/material.dart';

/// Satu set warna aplikasi, diturunkan dari satu warna benih (Material 3).
class EmberPalette {
  final String id;
  final ColorScheme scheme;
  final Color bgDeep;
  final Color bgPanel;
  final Color bgElevated;
  final Color stroke;

  const EmberPalette._({
    required this.id,
    required this.scheme,
    required this.bgDeep,
    required this.bgPanel,
    required this.bgElevated,
    required this.stroke,
  });

  factory EmberPalette.fromSeed(
    Color seed, {
    required String id,
    required Brightness brightness,
    bool oled = false,
  }) {
    final s = ColorScheme.fromSeed(seedColor: seed, brightness: brightness);
    if (!oled) {
      return EmberPalette._(
        id: id,
        scheme: s,
        bgDeep: s.surface,
        bgPanel: s.surfaceContainer,
        bgElevated: s.surfaceContainerHigh,
        stroke: s.outlineVariant,
      );
    }
    // OLED: latar hitam murni, panel dinaikkan setengah langkah saja.
    Color dim(Color c, double t) => Color.lerp(Colors.black, c, t)!;
    final panel = dim(s.surfaceContainer, 0.55);
    final elevated = dim(s.surfaceContainerHigh, 0.7);
    return EmberPalette._(
      id: id,
      scheme: s.copyWith(
        surface: Colors.black,
        surfaceContainerLowest: Colors.black,
        surfaceContainerLow: dim(s.surfaceContainerLow, 0.5),
        surfaceContainer: panel,
        surfaceContainerHigh: elevated,
        surfaceContainerHighest: dim(s.surfaceContainerHighest, 0.8),
      ),
      bgDeep: Colors.black,
      bgPanel: panel,
      bgElevated: elevated,
      stroke: dim(s.outlineVariant, 0.7),
    );
  }

  Brightness get brightness => scheme.brightness;
  Color get primary => scheme.primary;
  Color get onPrimary => scheme.onPrimary;
  Color get primaryDim => scheme.secondary;
  Color get textHigh => scheme.onSurface;
  Color get textMid => scheme.onSurfaceVariant;
  Color get textDim => scheme.outline;
  Color get danger => scheme.error;
  Color get success => brightness == Brightness.dark
      ? const Color(0xFF7BDA9B)
      : const Color(0xFF1B6C3E);
}

/// Pilihan tema di layar Tampilan. Id lama dari v1 jatuh ke [kDefaultThemeId].
const Map<String, String> kThemeModes = {
  'sistem': 'Ikuti sistem',
  'terang': 'Terang',
  'gelap': 'Gelap',
  'oled': 'OLED (hitam)',
};
const String kDefaultThemeId = 'sistem';

/// Warna benih bila pengguna tidak memilih aksen dan perangkat tidak
/// menyediakan warna dari wallpaper.
const Color kDefaultSeed = Color(0xFF6750A4);

/// Palet untuk [id]. [platform] hanya dipakai oleh tema "ikuti sistem".
EmberPalette paletteById(
  String id, {
  Color? seed,
  Brightness platform = Brightness.dark,
}) {
  final known = kThemeModes.containsKey(id) ? id : kDefaultThemeId;
  final brightness = switch (known) {
    'terang' => Brightness.light,
    'sistem' => platform,
    _ => Brightness.dark,
  };
  return EmberPalette.fromSeed(
    seed ?? kDefaultSeed,
    id: known,
    brightness: brightness,
    oled: known == 'oled',
  );
}

/// Warna aplikasi. Setiap widget membaca `EmberColors.*`; [applyTheme]
/// mengganti seluruhnya pada pembangunan ulang berikutnya.
class EmberColors {
  EmberColors._();

  static EmberPalette active = paletteById(kDefaultThemeId);

  /// Warna benih dari wallpaper (Android 12+), diisi saat aplikasi dimulai.
  static Color? systemSeed;

  static Color get primary => active.primary;
  static Color get onPrimary => active.onPrimary;
  static Color get primaryDim => active.primaryDim;
  static Color get bgDeep => active.bgDeep;
  static Color get bgPanel => active.bgPanel;
  static Color get bgElevated => active.bgElevated;
  static Color get stroke => active.stroke;
  static Color get textHigh => active.textHigh;
  static Color get textMid => active.textMid;
  static Color get textDim => active.textDim;
  static Color get danger => active.danger;
  static Color get success => active.success;
  static Color get onDanger => active.scheme.onError;

  /// Peringatan yang bukan galat.
  static Color get warning => active.brightness == Brightness.dark
      ? const Color(0xFFE9A35A)
      : const Color(0xFF8A5100);

  /// Latar snackbar galat dan teks di atasnya.
  static Color get errorBox => active.scheme.errorContainer;
  static Color get onErrorBox => active.scheme.onErrorContainer;

  @visibleForTesting
  static Brightness? debugPlatformBrightness;

  /// [accentArgb] menjadi warna benih; null = warna wallpaper atau bawaan.
  static void applyTheme({required String themeId, int? accentArgb}) {
    active = paletteById(
      themeId,
      seed: accentArgb != null ? Color(accentArgb) : systemSeed,
      platform: debugPlatformBrightness ??
          PlatformDispatcher.instance.platformBrightness,
    );
  }
}

/// Warna teks/ikon yang terbaca DI ATAS [accent] sembarang (mis. swatch).
Color foregroundOnAccent(Color accent) =>
    ThemeData.estimateBrightnessForColor(accent) == Brightness.light
        ? Colors.black87
        : Colors.white;

/// [ThemeData] dari palet aktif; dipanggil ulang tiap kali tema berubah.
ThemeData emberTheme() {
  final p = EmberColors.active;
  final s = p.scheme;
  final base = ThemeData(useMaterial3: true, colorScheme: s);
  TextStyle style(double size, double line, FontWeight w) =>
      TextStyle(fontSize: size, height: line / size, fontWeight: w);
  RoundedRectangleBorder rounded(double r) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(r));
  OutlineInputBorder field(BorderSide side) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(16), borderSide: side);
  final pill = ElevatedButton.styleFrom(
    backgroundColor: s.primary,
    foregroundColor: s.onPrimary,
    elevation: 0,
    shape: const StadiumBorder(),
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
  );

  return base.copyWith(
    scaffoldBackgroundColor: p.bgDeep,
    appBarTheme: AppBarTheme(
      backgroundColor: p.bgDeep,
      foregroundColor: p.textHigh,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle:
          style(22, 28, FontWeight.w700).copyWith(color: p.textHigh),
    ),
    navigationBarTheme: NavigationBarThemeData(
      height: 72,
      backgroundColor: p.bgPanel,
      indicatorColor: s.secondaryContainer,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final on = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 12,
          fontWeight: on ? FontWeight.w700 : FontWeight.w500,
          color: on ? p.textHigh : p.textMid,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            color: states.contains(WidgetState.selected)
                ? s.onSecondaryContainer
                : p.textMid,
            size: 22,
          )),
    ),
    dividerColor: p.stroke,
    dividerTheme: DividerThemeData(color: p.stroke, thickness: 1, space: 1),
    cardTheme: CardThemeData(
      color: p.bgPanel,
      elevation: 0,
      clipBehavior: Clip.antiAlias,
      shape: rounded(20),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: p.bgPanel,
      shape: rounded(28),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: p.bgPanel,
      modalBackgroundColor: p.bgPanel,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
    ),
    popupMenuTheme:
        PopupMenuThemeData(color: p.bgElevated, shape: rounded(16)),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      shape: rounded(16),
    ),
    elevatedButtonTheme: ElevatedButtonThemeData(style: pill),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
      backgroundColor: s.primaryContainer,
      foregroundColor: s.onPrimaryContainer,
      elevation: 0,
      shape: rounded(20),
    ),
    listTileTheme: ListTileThemeData(iconColor: p.textMid),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: p.bgElevated,
      border: field(BorderSide.none),
      enabledBorder: field(BorderSide.none),
      focusedBorder: field(BorderSide(color: s.primary, width: 1.5)),
    ),
    textTheme: base.textTheme
        .copyWith(
          headlineSmall: style(22, 28, FontWeight.w700),
          titleLarge: style(19, 24, FontWeight.w700),
          titleMedium: style(17, 22, FontWeight.w700),
          titleSmall: style(15, 20, FontWeight.w700),
        )
        .apply(bodyColor: p.textHigh, displayColor: p.textHigh),
  );
}
