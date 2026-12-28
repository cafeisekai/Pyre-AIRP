// Wave CY.18.202 — global Script settings screen.
//
// Single source of truth for the GLOBAL Script knobs stored on
// `store.scriptSettings` (currently the active-beats injection cap).
// Both entry points open THIS screen so there is no duplicated editor:
//   • Chat Settings hub  → "Script"
//   • The per-chat Script editor's gear icon (script_screen.dart)
//
// The per-chat beat list (plant / edit / mark done) stays on the
// per-chat ScriptScreen — this screen only owns the global settings +
// a short "How it works" explainer.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_store.dart';
import '../widgets/how_it_works_card.dart';
import '../widgets/setting_slider.dart';

class ScriptSettingsScreen extends StatefulWidget {
  const ScriptSettingsScreen({super.key});

  @override
  State<ScriptSettingsScreen> createState() => _ScriptSettingsScreenState();
}

class _ScriptSettingsScreenState extends State<ScriptSettingsScreen> {
  late int _beatsCap;

  @override
  void initState() {
    super.initState();
    _beatsCap = context.read<AppStore>().scriptSettings.beatsCap;
  }

  void _commit() {
    final store = context.read<AppStore>();
    // H-4: mutating store.scriptSettings.* in place then calling a bare
    // notifyAndPersist() never bumps settingsMtime, so this global settings
    // unit saved locally but never propagated to a paired device. Route
    // through the updateScriptSettings funnel (app_store.dart), which stamps
    // settingsMtime via _touchSettings.
    final ss = store.scriptSettings;
    ss.beatsCap = _beatsCap;
    store.updateScriptSettings(ss);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Skrip')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          // ── How it works ──────────────────────────────────────────────
          // Wave CY.18.206: rich, structured explainer (shared renderer /
          // styling, collapsed by default). Copy kept accurate to
          // story_roadmap.dart — beats are injected as SOFT direction with
          // anti-rush framing; "done" beats drop out of injection.
          const HowItWorksCard(
            title: 'Cara kerja Skrip',
            subtitle: 'Apa itu, cara mengatur tempo, kontrol.',
            sections: [
              HowItWorksSection('Apa itu', [
                HowItWorksBlock.paragraph(
                    '**Skrip** menanam kejadian yang kamu inginkan nanti. Pyre mengarahkan cerita ke sana **sedikit demi sedikit**, bukan langsung di balasan berikutnya.'),
              ]),
              HowItWorksSection('Cara kerja', [
                HowItWorksBlock.bullet(
                    'Tambahkan kejadian lewat menu chat → Skrip. Satu ide pendek per butir.'),
                HowItWorksBlock.bullet(
                    'Kejadian aktif dikirim sebagai arahan lunak: model memberi isyarat dan membangun, bukan memaksakan.'),
                HowItWorksBlock.bullet(
                    'Tandai **selesai** bila sudah terjadi; butir itu berhenti dikirim dan bisa diaktifkan lagi.'),
              ]),
              HowItWorksSection('Pengaturan', [
                HowItWorksBlock.bullet(
                    '**Jumlah arahan** membatasi berapa kejadian aktif yang dikirim sekaligus. Isi 0 untuk mengirim semuanya.'),
              ]),
            ],
          ),
          // ── Beats cap ─────────────────────────────────────────────────
          SliderCard(
            label: 'Suntikkan paling banyak N arahan',
            subtitle: _beatsCap <= 0
                ? 'Semua arahan aktif dikirim ke model tiap giliran.'
                : 'Hanya $_beatsCap arahan aktif pertama yang dikirim tiap giliran — berguna saat banyak yang antre agar jejak konteks tetap kecil. 0 mengirim semua arahan.',
            value: _beatsCap.toDouble(),
            min: 0,
            max: 20,
            divisions: 20,
            display: _beatsCap <= 0 ? 'all' : '$_beatsCap',
            onChanged: (v) {
              setState(() => _beatsCap = v.round());
            },
            onChangeEnd: (_) => _commit(),
          ),
        ],
      ),
    );
  }
}
