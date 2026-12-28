// Layar Tampilan: tema, warna aksen, ukuran teks, dan tata letak.

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../state/app_store.dart';
import '../theme.dart';
// 2026-07-03: "Display" merged into this "Appearance" screen — reuse its cards.
import 'display_settings_screen.dart'
    show AppTextSizeCard, WideLayoutCard, isDesktopLikePlatform;

/// Warna benih yang ditawarkan; null = ikuti wallpaper atau bawaan.
const List<int?> _kAccentPalette = <int?>[
  null,
  0xFF6750A4, // ungu
  0xFF3F6BD6, // biru
  0xFF00897B, // toska
  0xFF3B8E4B, // hijau
  0xFFB8860B, // emas
  0xFFE0672A, // jingga
  0xFFC94A4A, // merah
  0xFFD0578F, // merah muda
];


class ThemeSettingsScreen extends StatelessWidget {
  const ThemeSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final activeId = paletteById(store.uiPrefs.activeThemeId).id;
    final accentArgb = store.uiPrefs.accentArgb;

    return Scaffold(
      // 2026-07-03: "Display" + "Theme" merged into one "Appearance" screen —
      // theme palette, accent color, app text size, and layout are all the
      // same concept (how the app looks) and now sync as one unit.
      appBar: AppBar(title: const Text('Tampilan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
        children: [
          // ── Section: Theme ───────────────────────────────────────────────
          _SectionLabel(label: 'Tema'),
          const SizedBox(height: 8),
          Card(
            margin: EdgeInsets.zero,
            child: Column(
              children: [
                for (final (i, mode) in kThemeModes.entries.indexed) ...[
                  if (i > 0)
                    Divider(
                      color: EmberColors.stroke,
                      height: 1,
                      indent: 16,
                      endIndent: 16,
                    ),
                  _ThemeTile(
                    label: mode.value,
                    palette: paletteById(
                      mode.key,
                      seed: accentArgb != null
                          ? Color(accentArgb)
                          : EmberColors.systemSeed,
                      platform: MediaQuery.platformBrightnessOf(context),
                    ),
                    isSelected: mode.key == activeId,
                    onTap: () =>
                        context.read<AppStore>().setActiveTheme(mode.key),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 20),
          // ── Section: Accent color ─────────────────────────────────────────
          _SectionLabel(label: 'Warna aksen'),
          const SizedBox(height: 4),
          Text(
            'Seluruh warna aplikasi diturunkan dari satu warna. "Otomatis" mengikuti wallpaper (Android 12 ke atas).',
            style: TextStyle(color: EmberColors.textMid, fontSize: 12, height: 1.4),
          ),
          const SizedBox(height: 10),
          Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: _AccentRow(
                selectedArgb: accentArgb,
                onPick: (argb) =>
                    context.read<AppStore>().setAccentColor(argb),
              ),
            ),
          ),
          const SizedBox(height: 20),
          // ── Section: Text size (was the "Display" screen) ────────────────
          _SectionLabel(label: 'Ukuran teks'),
          const SizedBox(height: 8),
          const AppTextSizeCard(),
          const SizedBox(height: 20),
          _SectionLabel(label: 'Suasana'),
          const SizedBox(height: 8),
          const _EffectsCard(),
          // ── Section: Layout (desktop + web only) ─────────────────────────
          if (isDesktopLikePlatform) ...[
            const SizedBox(height: 20),
            _SectionLabel(label: 'Tata letak'),
            const SizedBox(height: 8),
            const WideLayoutCard(),
          ],
        ],
      ),
    );
  }
}

class _EffectsCard extends StatelessWidget {
  const _EffectsCard();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final p = store.uiPrefs;
    return Card(
      margin: EdgeInsets.zero,
      child: Column(
        children: [
          SwitchListTile(
            title: const Text('Efek visual'),
            subtitle: const Text('Hujan, pergantian waktu, dan kabar progres.'),
            value: p.visualEffects,
            onChanged: (v) => store.setEffects(visual: v),
          ),
          SwitchListTile(
            title: const Text('Efek suara'),
            subtitle: const Text('Bunyi pendek saat waktu atau progres berubah.'),
            value: p.soundEffects,
            onChanged: (v) => store.setEffects(sound: v),
          ),
          SwitchListTile(
            title: const Text('Suara latar'),
            subtitle: const Text('Hujan, malam, dan pagi. Diam di mode senyap.'),
            value: p.ambientSound,
            onChanged: (v) => store.setEffects(ambient: v),
          ),
          if (p.soundEffects || p.ambientSound)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 8),
              child: Row(
                children: [
                  const Text('Volume'),
                  Expanded(
                    child: Slider(
                      value: p.soundVolume,
                      onChanged: (v) => store.setEffects(volume: v),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String label;
  const _SectionLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 2),
      child: Text(
        label,
        style: TextStyle(
          color: EmberColors.primary,
          fontSize: 14,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  final String label;
  final EmberPalette palette;
  final bool isSelected;
  final VoidCallback onTap;

  const _ThemeTile({
    required this.label,
    required this.palette,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        decoration: isSelected
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: EmberColors.primary,
                  width: 2,
                ),
              )
            : null,
        child: Row(
          children: [
            // Palette name + swatch preview
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _PaletteSwatchRow(palette: palette),
                ],
              ),
            ),
            const SizedBox(width: 12),
            // Check or empty placeholder
            if (isSelected)
              Icon(LucideIcons.circleCheckBig,
                  color: EmberColors.primary, size: 22)
            else
              const SizedBox(width: 22),
          ],
        ),
      ),
    );
  }
}

class _PaletteSwatchRow extends StatelessWidget {
  final EmberPalette palette;
  const _PaletteSwatchRow({required this.palette});

  @override
  Widget build(BuildContext context) {
    // 5 chips: three backgrounds, the accent, and the text color.
    final chips = [
      palette.bgDeep,
      palette.bgPanel,
      palette.bgElevated,
      palette.primary,
      palette.textHigh,
    ];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (int i = 0; i < chips.length; i++)
          Container(
            width: 28,
            height: 20,
            margin: EdgeInsets.only(right: i < chips.length - 1 ? 4 : 0),
            decoration: BoxDecoration(
              color: chips[i],
              borderRadius: BorderRadius.circular(5),
              border: Border.all(
                color: EmberColors.stroke.withValues(alpha: 0.5),
                width: 0.5,
              ),
            ),
          ),
      ],
    );
  }
}

class _AccentRow extends StatelessWidget {
  final int? selectedArgb;
  final ValueChanged<int?> onPick;

  const _AccentRow({
    required this.selectedArgb,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        for (final argb in _kAccentPalette)
          if (argb == null)
            // "Match theme" chip
            ChoiceChip(
              label: const Text('Otomatis'),
              selected: selectedArgb == null,
              selectedColor: EmberColors.primary.withValues(alpha: 0.22),
              onSelected: (_) => onPick(null),
            )
          else
            _AccentSwatch(
              color: Color(argb),
              selected: selectedArgb == argb,
              onTap: () => onPick(argb),
            ),
      ],
    );
  }
}

class _AccentSwatch extends StatelessWidget {
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _AccentSwatch({
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(
            color: selected ? EmberColors.primary : EmberColors.stroke,
            width: selected ? 3 : 1,
          ),
        ),
        child: selected
            // 2026-07-03 review (L3): accent swatches include light hues
            // (Sunflower/Sky/Seafoam) where the cream check was invisible —
            // pick the readable foreground per swatch.
            ? Icon(LucideIcons.check, size: 16, color: foregroundOnAccent(color))
            : null,
      ),
    );
  }
}
