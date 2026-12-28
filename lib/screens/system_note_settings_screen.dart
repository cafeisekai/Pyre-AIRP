// System note — global settings screen (Pyre 1.1.3).
//
// "Add system note" inserts a one-off `/sys` system-role instruction into the
// transcript. It's a power-user feature most people never need, so it's HIDDEN
// from the chat input's ⋮ menu by default; this screen is the single toggle
// that surfaces it. Opened from the Chat Settings hub → "System note". The flag
// lives on `ChatSettings.systemNoteEnabled`, so it persists and rides the
// existing synced-settings unit with the rest of the chat settings.
//
// Styled like the Guide / Live Sheet / Script settings screens (a "How it
// works" explainer + a single toggle Card).

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_store.dart';
import '../theme.dart';
import '../widgets/how_it_works_card.dart';

class SystemNoteSettingsScreen extends StatelessWidget {
  const SystemNoteSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final enabled = context.watch<AppStore>().chatSettings.systemNoteEnabled;
    return Scaffold(
      appBar: AppBar(title: const Text('Catatan sistem')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          // ── How it works ──────────────────────────────────────────────
          const HowItWorksCard(
            title: 'Cara kerja catatan sistem',
            subtitle: 'Instruksi sekali pakai ke model, di tengah chat.',
            sections: [
              HowItWorksSection('Apa itu', [
                HowItWorksBlock.paragraph(
                    '**Catatan sistem** menyisipkan instruksi langsung untuk model di tengah chat, sama seperti perintah `/sys`. Misalnya: "gambarkan ruangannya lebih rinci".'),
                HowItWorksBlock.paragraph(
                    'Berbeda dari **Panduan**, catatan ini tersimpan di riwayat dan dikirim ulang tiap giliran sampai kamu menghapusnya.'),
              ]),
              HowItWorksSection('Kenapa mati secara bawaan', [
                HowItWorksBlock.paragraph(
                    'Agar menu input tetap ringkas. Perintah `/sys` tetap berfungsi walau sakelar ini mati.'),
              ]),
            ],
          ),
          const SizedBox(height: 8),
          // ── Enable toggle ─────────────────────────────────────────────
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: SwitchListTile(
              title: const Text('Tampilkan "Tambah catatan sistem"',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                'Menambahkan aksi "catatan sistem" ke menu ⋮ input chat, di samping Menyamar dan Tambah OOC. Perintah /sys tetap berfungsi.',
                style: TextStyle(color: EmberColors.textMid, fontSize: 12),
              ),
              value: enabled,
              activeThumbColor: EmberColors.primary,
              onChanged: (v) {
                final store = context.read<AppStore>();
                store.updateChatSettings(
                    store.chatSettings.copyWith(systemNoteEnabled: v));
              },
            ),
          ),
        ],
      ),
    );
  }
}
