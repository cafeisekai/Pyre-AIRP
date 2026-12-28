// Smart provider fallback — dedicated settings home.
//
// The provider-fallback feature used to live as a lone toggle inside the
// "Advanced" expander on the API Connections screen, which made it hard
// to discover and gave it no explainer. It now has its own screen with a
// shared "How it works" card (matching Long-term Memory / Live Sheet /
// Script / Creator) plus the single master toggle.
//
// BEHAVIOUR IS UNCHANGED — the toggle binds to the exact same
// `uiPrefs.askToSwitchOnFailure` field via `setAskToSwitchOnFailure`,
// and the provider list on API Connections is still the fallback order.
// This screen only improves discoverability + explains the feature.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_store.dart';
import '../theme.dart';
import '../widgets/how_it_works_card.dart';

class SmartFallbackScreen extends StatelessWidget {
  const SmartFallbackScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    return Scaffold(
      appBar: AppBar(title: const Text('Cadangan penyedia otomatis')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          // ── How it works ──────────────────────────────────────────────
          const HowItWorksCard(
            title: 'Cara kerja cadangan penyedia otomatis',
            subtitle: 'Fungsinya, dan cara menonaktifkan.',
            sections: [
              HowItWorksSection('Apa itu', [
                HowItWorksBlock.paragraph(
                    'Bila penyedia **gagal atau menolak** membalas, Pyre menawarkan mencoba lagi dengan **penyedia berikutnya**.'),
              ]),
              HowItWorksSection('Cara kerja', [
                HowItWorksBlock.bullet(
                    'Selalu bertanya dulu, tidak pernah berpindah diam-diam.'),
                HowItWorksBlock.bullet(
                    'Urutannya mengikuti daftar di Koneksi API; seret untuk mengubahnya.'),
                HowItWorksBlock.bullet(
                    'Pyre mengingat penyedia yang sering menolak dan menyarankan yang paling lancar.'),
              ]),
              HowItWorksSection('Mematikan', [
                HowItWorksBlock.paragraph(
                    'Matikan sakelar di bawah; balasan yang gagal hanya menampilkan pesan galatnya.'),
              ]),
            ],
          ),
          const SizedBox(height: 8),
          // ── The single master toggle (moved verbatim from the old
          //    "Advanced" expander; same field, same setter). ────────────
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: SwitchListTile(
              value: store.uiPrefs.askToSwitchOnFailure,
              onChanged: store.setAskToSwitchOnFailure,
              title: const Text('Tanya untuk beralih penyedia saat satu gagal',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                'Saat penyedia error atau menolak, Pyre menawarkan untuk mencoba ulang balasan di penyedia lain yang sudah diatur. Nonaktif: tidak pernah bertanya.',
                style: TextStyle(
                    color: EmberColors.textMid, fontSize: 12, height: 1.4),
              ),
              activeThumbColor: EmberColors.primary,
            ),
          ),
        ],
      ),
    );
  }
}
