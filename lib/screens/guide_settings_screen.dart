// Guide (guided generations) — global settings screen.
//
// Single source of truth for the GLOBAL Guide knobs stored on
// `store.guideSettings`. Opened from the Chat Settings hub → "Guide".
//
// A "guide" is a TRANSIENT, one-shot instruction injected for a single
// generation and then discarded — it is never saved to chat history and
// never syncs. The in-chat affordances (Guide the reply / Regenerate with a
// guide / Guide my message) arrive in a follow-up update; this screen owns
// the global settings + a "How it works" explainer styled like the LTM /
// Live Sheet / Script screens.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_store.dart';
import '../theme.dart';
import '../widgets/how_it_works_card.dart';

class GuideSettingsScreen extends StatefulWidget {
  const GuideSettingsScreen({super.key});

  @override
  State<GuideSettingsScreen> createState() => _GuideSettingsScreenState();
}

class _GuideSettingsScreenState extends State<GuideSettingsScreen> {
  late GuideSettings _draft;

  @override
  void initState() {
    super.initState();
    final src = context.read<AppStore>().guideSettings;
    _draft = GuideSettings(
      enabled: src.enabled,
      injectionPosition: src.injectionPosition,
      defaultPerspective: src.defaultPerspective,
      mtime: src.mtime,
    );
  }

  void _commit() => context.read<AppStore>().updateGuideSettings(_draft);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Panduan')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          // ── How it works ──────────────────────────────────────────────
          const HowItWorksCard(
            title: 'Cara kerja Panduan',
            subtitle: 'Arahkan satu balasan, atau susun pesanmu sendiri.',
            sections: [
              HowItWorksSection('Apa itu', [
                HowItWorksBlock.paragraph(
                    '**Panduan** mengarahkan satu balasan saja. Tidak disimpan di chat dan tidak berlaku untuk balasan berikutnya.'),
              ]),
              HowItWorksSection('Tiga tindakan', [
                HowItWorksBlock.bullet(
                    '**Pandu balasan**: beri instruksi singkat untuk balasan berikutnya.'),
                HowItWorksBlock.bullet(
                    '**Buat ulang dengan panduan**: buat varian baru dari balasan ini dengan arahan.'),
                HowItWorksBlock.bullet(
                    '**Pandu pesanku**: tulis garis besar, Pyre menyusunnya dengan gaya personamu. Hasilnya masuk ke kotak input untuk kamu periksa.'),
              ]),
              HowItWorksSection('Pengaturan', [
                HowItWorksBlock.bullet(
                    '**Letak panduan**: di akhir prompt, atau tepat sebelum pesan terakhirmu.'),
                HowItWorksBlock.bullet(
                    '**Sudut pandang bawaan** dipakai oleh "Pandu pesanku".'),
              ]),
              HowItWorksSection('Di mana', [
                HowItWorksBlock.paragraph(
                    'Tekan lama sebuah balasan, atau buka menu di kotak input.'),
              ]),
            ],
          ),
          const SizedBox(height: 8),
          // ── Enable toggle ─────────────────────────────────────────────
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: SwitchListTile(
              title: const Text('Aktifkan Panduan',
                  style: TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                'Tampilkan aksi Panduan di chat (arahkan balasan berikutnya, buat ulang dengan panduan, pandu pesanku). Panduan tidak pernah disimpan ke riwayat.',
                style: TextStyle(color: EmberColors.textMid, fontSize: 12),
              ),
              value: _draft.enabled,
              activeThumbColor: EmberColors.primary,
              onChanged: (v) {
                setState(() => _draft.enabled = v);
                _commit();
              },
            ),
          ),
          // ── Injection position ────────────────────────────────────────
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Posisi panduan',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    'Di mana catatan arahan sekali pakai ditempatkan dalam prompt.',
                    style:
                        TextStyle(color: EmberColors.textMid, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<GuideInjectionPosition>(
                    segments: const [
                      ButtonSegment(
                        value: GuideInjectionPosition.systemNoteAtEnd,
                        label: Text('Catatan sistem di akhir'),
                      ),
                      ButtonSegment(
                        value: GuideInjectionPosition.beforeLastUserTurn,
                        label: Text('Sebelum pesan terakhirku'),
                      ),
                    ],
                    selected: {_draft.injectionPosition},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) {
                      setState(() => _draft.injectionPosition = s.first);
                      _commit();
                    },
                    style: _segStyle(),
                  ),
                ],
              ),
            ),
          ),
          // ── Default perspective ───────────────────────────────────────
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Sudut pandang bawaan',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text(
                    'Sudut pandang yang dipakai "Pandu pesanku". Bisa diubah per pesan.',
                    style:
                        TextStyle(color: EmberColors.textMid, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  SegmentedButton<GuidePerspective>(
                    segments: const [
                      ButtonSegment(
                        value: GuidePerspective.first,
                        label: Text('Pertama'),
                      ),
                      ButtonSegment(
                        value: GuidePerspective.second,
                        label: Text('Kedua'),
                      ),
                      ButtonSegment(
                        value: GuidePerspective.third,
                        label: Text('Ketiga'),
                      ),
                    ],
                    selected: {_draft.defaultPerspective},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) {
                      setState(() => _draft.defaultPerspective = s.first);
                      _commit();
                    },
                    style: _segStyle(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Shared segmented-button styling (mirrors ChatBehaviorsScreen).
  ButtonStyle _segStyle() => ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? EmberColors.primary
              : EmberColors.bgElevated;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          return states.contains(WidgetState.selected)
              ? EmberColors.onPrimary
              : EmberColors.textMid;
        }),
      );
}
