// Global long-term memory preferences.
//
// Wave CY.18: memory is no longer a single overwriteable summary —
// each chat keeps a CHAIN of branch-aware [MemoryCheckpoint]s
// (see lib/services/memory.dart). The settings here drive every
// chat's auto-summariser:
//   - Auto-checkpoint frequency (autoEvery)
//       N messages between checkpoints. 0 disables the auto-trigger
//       across all chats — manual "Summarise now" still works.
//   - Target words per checkpoint (memoryLimit)
//       Interpolated into the {{words}} placeholder in the summary
//       prompt. Acts as a soft cap on each checkpoint's length so
//       the chain stays bounded as the chat grows.
//   - Summary Prompt (summaryPrompt)
//       The system prompt the summariser uses. Supports {{words}}.
//
// The per-chat Memory screen (screens/memory_screen.dart) shows the
// actual checkpoint chain and lets the user retry / delete entries
// or toggle memory off for that single chat.

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../state/app_store.dart';
import '../theme.dart';
import '../widgets/how_it_works_card.dart';

class LongTermMemoryScreen extends StatefulWidget {
  const LongTermMemoryScreen({super.key});

  @override
  State<LongTermMemoryScreen> createState() => _LongTermMemoryScreenState();
}

class _LongTermMemoryScreenState extends State<LongTermMemoryScreen> {
  late MemorySettings _draft;
  late TextEditingController _promptCtl;

  @override
  void initState() {
    super.initState();
    final store = context.read<AppStore>();
    final src = store.memorySettings;
    _draft = MemorySettings(
      autoEvery: src.autoEvery,
      memoryLimit: src.memoryLimit,
      summaryPrompt: src.summaryPrompt,
      newChatsEnabled: src.newChatsEnabled,
      providerId: src.providerId,
    );
    _promptCtl = TextEditingController(text: src.summaryPrompt);
  }

  @override
  void dispose() {
    _promptCtl.dispose();
    super.dispose();
  }

  void _commit() {
    _draft.summaryPrompt = _promptCtl.text;
    context.read<AppStore>().updateMemorySettings(_draft);
  }

  void _restore() {
    setState(() {
      _draft = MemorySettings();
      _promptCtl.text = _draft.summaryPrompt;
    });
    _commit();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Checkpoint'),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            child: OutlinedButton(
              onPressed: _restore,
              child: const Text('Pulihkan'),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          // Wave CY.18.206: rich, structured "How it works" explainer —
          // same shared renderer / styling as the Character Creator card.
          // Collapsed by default. Copy is kept accurate to memory.dart
          // (branch-aware checkpoint chain, story-style recap, auto-
          // continue on truncation, near-top injection).
          const HowItWorksCard(
            title: 'Cara kerja Checkpoint',
            subtitle: 'Apa itu, cara rekap dibangun, kontrol.',
            sections: [
              HowItWorksSection('Apa itu', [
                HowItWorksBlock.paragraph(
                    'Cerita panjang tidak muat di jendela konteks. Pyre merangkum pesan lama secara berkala dan mengirim rangkuman itu sebagai ingatan, sehingga token tetap hemat.'),
              ]),
              HowItWorksSection('Cara kerja', [
                HowItWorksBlock.bullet(
                    'Tiap N pesan dibuat satu **checkpoint**: kelanjutan rangkuman, fakta tetap, dan status cerita (yang sudah terjadi, sedang berlangsung, baru rencana, dan barang yang dimiliki).'),
                HowItWorksBlock.bullet(
                    'Beberapa pesan terakhir yang sudah dirangkum tetap dikirim utuh, supaya kelanjutannya mulus.'),
                HowItWorksBlock.bullet(
                    'Tiap cabang chat punya checkpoint sendiri.'),
                HowItWorksBlock.bullet(
                    'Rangkuman yang terpotong otomatis diminta dilanjutkan.'),
              ]),
              HowItWorksSection('Pengaturan', [
                HowItWorksBlock.bullet(
                    '**Frekuensi**: jumlah pesan baru sebelum checkpoint berikutnya. 0 mematikan yang otomatis.'),
                HowItWorksBlock.bullet(
                    '**Target kata**: batas lunak panjang tiap checkpoint.'),
                HowItWorksBlock.bullet(
                    '**Prompt ringkasan** mendukung {{words}}.'),
              ]),
              HowItWorksSection('Kontrol per chat', [
                HowItWorksBlock.paragraph(
                    'Buka menu chat → Checkpoint untuk mengubah isi, mencoba lagi, merangkum sekarang, atau mematikannya. Teks yang kamu ubah itulah yang dipakai.'),
              ]),
            ],
          ),
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Model untuk memori'),
                  const SizedBox(height: 4),
                  Text(
                    'Ringkasan dan "Siapa Tahu Apa" memakai model ini, '
                    'terpisah dari model chat. Pilih model murah tanpa '
                    'penalaran. Tambahkan entri API baru bila perlu.',
                    style: TextStyle(
                      color: EmberColors.textMid,
                      fontSize: 12,
                    ),
                  ),
                  Builder(builder: (ctx) {
                    final provs = ctx.read<AppStore>().providers;
                    final cur = provs.any((p) => p.id == _draft.providerId)
                        ? _draft.providerId!
                        : '';
                    return DropdownButton<String>(
                      isExpanded: true,
                      value: cur,
                      items: [
                        const DropdownMenuItem(
                          value: '',
                          child: Text('Sama dengan model chat'),
                        ),
                        for (final p in provs)
                          DropdownMenuItem(
                            value: p.id,
                            child: Text(
                              '${p.name} · ${p.model}',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) {
                        setState(() => _draft.providerId =
                            (v == null || v.isEmpty) ? null : v);
                        _commit();
                      },
                    );
                  }),
                ],
              ),
            ),
          ),
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: SwitchListTile(
              value: _draft.newChatsEnabled,
              onChanged: (v) {
                setState(() => _draft.newChatsEnabled = v);
                _commit();
              },
              title: const Text('Chat baru mulai dengan Checkpoint aktif'),
              subtitle: const Text(
                  'Saat nonaktif, chat baru dimulai dengan checkpoint otomatis dimatikan. Chat yang sudah ada dan sakelar per-chat tidak terpengaruh; "Ringkas sekarang" manual selalu berfungsi.'),
            ),
          ),
          _SliderCard(
            label: 'Frekuensi checkpoint otomatis',
            // 2026-07-04 (Gui: "não dispara quando devia"): honest unit — the
            // counter counts CHARACTER replies, not every message (a run of
            // your own messages/OOC never trips it).
            subtitle:
                'Buat checkpoint baru setiap N balasan karakter (pesanmu sendiri tidak dihitung). Isi 0 untuk MEMATIKAN checkpoint otomatis di semua chat — kamu tetap bisa membuatnya manual dengan "Ringkas sekarang".',
            value: _draft.autoEvery.toDouble(),
            min: 0,
            max: 60,
            divisions: 60,
            display: _draft.autoEvery.toString(),
            onChanged: (v) => setState(() => _draft.autoEvery = v.round()),
            onChangeEnd: (_) => _commit(),
          ),
          _SliderCard(
            label: 'Target kata per checkpoint',
            subtitle:
                'Batas lunak panjang tiap checkpoint. Dimasukkan ke placeholder {{words}} pada prompt di bawah.',
            value: _draft.memoryLimit.toDouble(),
            min: 100,
            max: 5000,
            divisions: 49,
            display: _draft.memoryLimit.toString(),
            onChanged: (v) =>
                setState(() => _draft.memoryLimit = v.round()),
            onChangeEnd: (_) => _commit(),
          ),
          // Wave CY.18.202: the Live Sheet cadence slider that lived here
          // (Wave 174) moved to its own screen — Chat Settings → Live
          // Sheet — so the global Live Sheet knob has a single home.
          Card(
            margin: const EdgeInsets.symmetric(vertical: 6),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Prompt Ringkasan',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Prompt sistem yang dikirim ke model saat membuat checkpoint. Mendukung {{words}}.',
                    style: TextStyle(
                        color: EmberColors.textMid, fontSize: 12),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _promptCtl,
                    maxLines: 8,
                    minLines: 4,
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (_) => _commit(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SliderCard extends StatelessWidget {
  final String label;
  final String subtitle;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String display;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;

  const _SliderCard({
    required this.label,
    required this.subtitle,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.display,
    required this.onChanged,
    this.onChangeEnd,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        style: TextStyle(
                            color: EmberColors.textMid, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  display,
                  style: TextStyle(
                    color: EmberColors.textMid,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                trackHeight: 3,
                thumbShape:
                    const RoundSliderThumbShape(enabledThumbRadius: 8),
              ),
              child: Slider(
                // Bug 4 fix: clamp to [min,max] before handing to Material
                // Slider — a synced/hand-edited value outside range trips
                // Slider's assert (debug crash) or mis-renders (release).
                // We clamp the DISPLAYED value only; the stored setting is
                // intentionally left unchanged so the user can see it in
                // the label and decide whether to keep or adjust it.
                value: value.clamp(min, max),
                min: min,
                max: max,
                divisions: divisions,
                activeColor: EmberColors.primary,
                onChanged: onChanged,
                onChangeEnd: onChangeEnd,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
