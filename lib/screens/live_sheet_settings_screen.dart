// Wave CY.18.202 — global Live Sheet settings screen.
//
// Single source of truth for the GLOBAL Live Sheet knobs stored on
// `store.liveSheetSettings` (currently the auto-update cadence). Both
// entry points open THIS screen so there is no duplicated editor:
//   • Chat Settings hub  → "Live Sheet"
//   • The per-chat Live Sheet editor's gear icon (live_sheet_screen.dart)
//
// The per-chat enable toggle + entity editing stays on the per-chat
// LiveSheetScreen — this screen only owns the global settings + a short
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
      appBar: AppBar(title: const Text('Live Sheet')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          // ── How it works ──────────────────────────────────────────────
          // Wave CY.18.206: rich, structured explainer (shared renderer /
          // styling, collapsed by default). Copy kept accurate to
          // live_sheet.dart + the LiveSheet model (5 sections: appearance,
          // clothing, conditions, possessions, facts; locked facts; per-
          // entity seed; authoritative re-injection every turn).
          const HowItWorksCard(
            title: 'Cara kerja Live Sheet',
            subtitle: 'Apa itu, cara melacak, kontrol.',
            sections: [
              HowItWorksSection('Apa itu', [
                HowItWorksBlock.paragraph(
                    'Live Sheet mencatat **keadaan terkini tiap karakter** di satu chat: penampilan, pakaian, kondisi, barang, dan fakta penting. Bila berbeda dengan kartu karakter, catatan inilah yang dipakai.'),
              ]),
              HowItWorksSection('Cara kerja', [
                HowItWorksBlock.bullet(
                    'Nyalakan per chat lewat menu chat → Live Sheet, lalu pilih siapa yang dilacak.'),
                HowItWorksBlock.bullet(
                    'AI memperbarui catatan tiap beberapa giliran dan hanya menulis yang berubah.'),
                HowItWorksBlock.bullet(
                    'Kamu bisa menambah, mengubah, atau menghapus fakta kapan saja.'),
                HowItWorksBlock.bullet(
                    '**Fakta terkunci** tidak pernah diubah AI.'),
              ]),
              HowItWorksSection('Pengaturan', [
                HowItWorksBlock.bullet(
                    '**Perbarui otomatis tiap N giliran** berlaku untuk semua chat. Isi 0 untuk memperbarui secara manual saja.'),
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
              title: const Text('Chat baru mulai dengan Live Sheet aktif'),
              subtitle: const Text(
                  'Saat nonaktif, chat baru dimulai dengan pelacakan status dimatikan. Chat yang sudah ada dan sakelar per-chat tidak terpengaruh; "Perbarui status sekarang" manual selalu berfungsi.'),
            ),
          ),
          // ── Auto-update cadence ───────────────────────────────────────
          SliderCard(
            label: 'Perbarui otomatis tiap',
            subtitle: _autoEvery <= 0
                ? 'Pembaruan otomatis nonaktif — pakai "Perbarui status sekarang" secara manual.'
                : 'Pyre memperbarui sheet tiap $_autoEvery giliran karakter. 0 menonaktifkan pembaruan otomatis.',
            value: _autoEvery.toDouble(),
            min: 0,
            max: 30,
            divisions: 30,
            display: _autoEvery <= 0 ? 'off' : '$_autoEvery turns',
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
