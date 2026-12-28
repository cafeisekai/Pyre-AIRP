// Wave CY.18.202 — global Live Sheet settings screen.
//
// Single source of truth for the GLOBAL Live Sheet knobs stored on
// `store.liveSheetSettings` (currently the auto-update cadence). Both
// entry points open THIS screen so there is no duplicated editor:
//   • Chat Settings hub  → "Live Sheet"
//   • The per-chat Live Sheet editor's gear icon (progress_screen.dart)
//
// The per-chat enable toggle + entity editing stays on the per-chat
// ProgressScreen — this screen only owns the global settings + a short
// "How it works" explainer.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_store.dart';
import '../widgets/how_it_works_card.dart';
import '../widgets/setting_slider.dart';

class LiveSheetSettingsScreen extends StatefulWidget {
  const LiveSheetSettingsScreen({super.key});

  @override
  State<LiveSheetSettingsScreen> createState() =>
      _LiveSheetSettingsScreenState();
}

class _LiveSheetSettingsScreenState extends State<LiveSheetSettingsScreen> {
  late int _autoEvery;
  late bool _newChatsEnabled;

  @override
  void initState() {
    super.initState();
    final ls = context.read<AppStore>().liveSheetSettings;
    _autoEvery = ls.autoEvery;
    _newChatsEnabled = ls.newChatsEnabled;
  }

  void _commit() {
    final store = context.read<AppStore>();
    // H-4: mutating store.liveSheetSettings.* in place then calling a bare
    // notifyAndPersist() never bumps settingsMtime, so this global settings
    // unit saved locally but never propagated to a paired device. Route
    // through the updateLiveSheetSettings funnel (app_store.dart), which
    // stamps settingsMtime via _touchSettings.
    final ls = store.liveSheetSettings;
    ls.autoEvery = _autoEvery;
    ls.newChatsEnabled = _newChatsEnabled;
    store.updateLiveSheetSettings(ls);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Progres tokoh')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          const HowItWorksCard(
            title: 'Cara kerja progres',
            subtitle: 'Apa yang dicatat dan kapan.',
            sections: [
              HowItWorksSection('Isi', [
                HowItWorksBlock.paragraph(
                    'Umur, pekerjaan, hubungan, barang, rencana, dan perubahan lain tiap tokoh. Bila berbeda dengan kartu, catatan inilah yang dipakai AI.'),
              ]),
              HowItWorksSection('Pembaruan', [
                HowItWorksBlock.bullet(
                    'Dicatat bersama checkpoint memori, jadi biasanya tanpa panggilan tambahan.'),
                HowItWorksBlock.bullet(
                    'Buka lewat ikon grafik di atas chat; ketuk isinya untuk mengubah.'),
                HowItWorksBlock.bullet('Isi yang dikunci tidak diubah AI.'),
              ]),
            ],
          ),
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: SwitchListTile(
              value: _newChatsEnabled,
              onChanged: (v) {
                setState(() => _newChatsEnabled = v);
                _commit();
              },
              title: const Text('Aktif di chat baru'),
              subtitle: const Text(
                  'Chat yang sudah ada tidak berubah.'),
            ),
          ),
          // ── Auto-update cadence ───────────────────────────────────────
          SliderCard(
            label: 'Perbarui otomatis tiap',
            subtitle: _autoEvery <= 0
                ? 'Hanya diperbarui lewat tombol di layar Progres.'
                : 'Setiap $_autoEvery balasan karakter. 0 = manual.',
            value: _autoEvery.toDouble(),
            min: 0,
            max: 30,
            divisions: 30,
            display: _autoEvery <= 0 ? 'manual' : '$_autoEvery balasan',
            onChanged: (v) {
              setState(() => _autoEvery = v.round());
            },
            onChangeEnd: (_) => _commit(),
          ),
        ],
      ),
    );
  }
}
