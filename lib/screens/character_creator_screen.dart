// Wave CY.18.32: unified Character Creator settings screen.
//
// This screen consolidates what used to be two separate More entries:
//   - "Character Creator prompt" (Wave CY.18.10 — your additions
//     textarea + read-only base prompts)
//   - "Character Creator help" (Wave G — how the creator works,
//     model recommendations)
//
// And ALSO pulls in:
//   - "About Me" (Wave CY.18.30 — was on the Profile screen, but
//     conceptually belongs here next to "Your additions" since both
//     feed the architect's system prompt). Profile keeps the avatar
//     + username; this screen owns the creator-context fields.
//
// Layout, top to bottom:
//   1. Recommended models banner (DeepSeek V4 Pro for the creator;
//      Qwen 3.6 Plus Uncensored for vision) — front and centre so
//      users don't burn hours on a bad model before realising why
//      the experience is awful.
//   2. Your additions card — custom architect rules, debounce-saved.
//   3. Architect prompt preset — the active forkable CreatorPreset
//      with a button to manage/fork it (opens CreatorPresetsScreen).
//   4. How it works — collapsible help with the rest of the content
//      from the old standalone help screen (phases, attach buttons,
//      tips, troubleshooting).
//
// Wave CY.18.108: the old read-only base-prompt viewers (sections that
// just displayed kCardAssistantPrompt etc. behind ExpansionTiles) were
// removed. The forkable CreatorPreset (Wave 107) — previously its own
// "Creator Prompts" More entry — replaces them: the user sees the
// active preset and forks/edits it here instead of merely reading the
// shipped prompts. The runtime already swaps the base architect prompt
// from the active preset (`_architectPromptForSession`), so this is a
// pure UI/navigation consolidation.
//
// The screen is one ListView so everything scrolls naturally. No tabs
// (over-engineering for ~4 sections), no separate sub-screens beyond
// the preset manager (which is shared with nothing else now).

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/creator_schema.dart' show CreatorDescriptionSize;
import '../services/token_estimate.dart';
import '../state/app_store.dart';
import '../theme.dart';
import '../widgets/how_it_works_card.dart';
import '../widgets/setting_slider.dart';
import 'creator_presets_screen.dart';

class CharacterCreatorScreen extends StatefulWidget {
  const CharacterCreatorScreen({super.key});

  @override
  State<CharacterCreatorScreen> createState() =>
      _CharacterCreatorScreenState();
}

class _CharacterCreatorScreenState extends State<CharacterCreatorScreen> {
  late final TextEditingController _additionsCtl;
  Timer? _additionsDebounce;

  @override
  void initState() {
    super.initState();
    final store = context.read<AppStore>();
    _additionsCtl = TextEditingController(
        text: store.modelSettings.creatorPromptAddendum);
  }

  @override
  void dispose() {
    // Flush any pending debounced edits before tearing down so a fast
    // exit doesn't drop the tail keystrokes.
    _additionsDebounce?.cancel();
    final store = context.read<AppStore>();
    final pendingAdditions = _additionsCtl.text;
    if (store.modelSettings.creatorPromptAddendum != pendingAdditions) {
      final ms = store.modelSettings;
      ms.creatorPromptAddendum = pendingAdditions;
      store.updateModelSettings(ms);
    }
    _additionsCtl.dispose();
    super.dispose();
  }

  void _scheduleAdditionsCommit() {
    _additionsDebounce?.cancel();
    _additionsDebounce = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      final store = context.read<AppStore>();
      final ms = store.modelSettings;
      ms.creatorPromptAddendum = _additionsCtl.text;
      store.updateModelSettings(ms);
    });
  }

  void _clearAdditions() {
    setState(() => _additionsCtl.text = '');
    _additionsDebounce?.cancel();
    final store = context.read<AppStore>();
    final ms = store.modelSettings;
    ms.creatorPromptAddendum = '';
    store.updateModelSettings(ms);
  }

  @override
  Widget build(BuildContext context) {
    final additionsTokens = formatApproxTokens(_additionsCtl.text);
    final hasAdditions = _additionsCtl.text.trim().isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan Creator'),
        actions: [
          if (hasAdditions)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: TextButton(
                onPressed: _clearAdditions,
                child: const Text('Hapus tambahan'),
              ),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        children: [
          // 1. Recommended models banner — sits at the very top so
          //    nobody misses it. Two distinct recommendations: one
          //    for the architect text model (the creator side), one
          //    for the vision model (image analysis).
          const _ModelRecommendationsBanner(),
          const SizedBox(height: 14),

          // 2. Your additions — custom architect rules appended at
          //    the end of the system prompt.
          //
          // Wave CY.18.36: the About Me card that used to sit here
          // moved to the Profile screen — it's now pure personal bio,
          // not architect context. The architect customisation lives
          // entirely in this card.
          _YourAdditionsCard(
            controller: _additionsCtl,
            onChanged: (_) {
              _scheduleAdditionsCommit();
              setState(() {});
            },
            tokens: additionsTokens,
          ),
          const SizedBox(height: 16),

          // Wave CY.18.192: the creator sampling knobs (max tokens +
          // three temperatures) moved here from the deleted Model
          // Settings screen. They only affect calls made inside the
          // Creator (design chat, image analysis, sheet update), so
          // they belong next to the architect customisation rather than
          // mixed in with the chat sampling defaults (now on Presets).
          // Collapsed by default — most users never need to touch them.
          const _GenerationSettingsCard(),
          const SizedBox(height: 16),

          // 3. Architect prompt preset — the active forkable
          //    CreatorPreset. Wave CY.18.108: replaces the old
          //    read-only base-prompt viewers. Shows which preset the
          //    Creator runs on and lets the user fork/edit it (opens
          //    the shared CreatorPresetsScreen manager).
          _SectionHeader('Architect prompt'),
          const SizedBox(height: 6),
          const _ArchitectPresetCard(),

          const SizedBox(height: 8),

          // 4. How it works — collapsible help. Content lifted from
          //    the old standalone help screen, minus the now-redundant
          //    "Provider sign-up links" button (Bug #8 — value unclear,
          //    most users find their own way to a provider site).
          _HowItWorksCard(),
        ],
      ),
    );
  }
}

/// Section header used between cards. Small uppercase label, primary
/// colour, matches the existing inline header style elsewhere.
class _SectionHeader extends StatelessWidget {
  final String text;
  const _SectionHeader(this.text);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, top: 4, bottom: 4),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(
          color: EmberColors.primary,
          fontWeight: FontWeight.w700,
          fontSize: 11,
          letterSpacing: 1.2,
        ),
      ),
    );
  }
}

/// Wave CY.18.32: recommended-models banner at the top of the screen.
/// Pre-Wave this info was buried inside a long help screen — most
/// users never saw it and ended up using GPT/Claude for the Creator,
/// hitting refusals, and assuming the app was broken.
class _ModelRecommendationsBanner extends StatelessWidget {
  const _ModelRecommendationsBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: EmberColors.primary.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: EmberColors.primary.withValues(alpha: 0.45),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(LucideIcons.thumbsUp,
                  size: 18, color: EmberColors.primary),
              SizedBox(width: 8),
              Text(
                'MODEL YANG DIREKOMENDASIKAN',
                style: TextStyle(
                  color: EmberColors.primary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                  letterSpacing: 1.2,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Untuk Character Creator (layar ini):',
            style: TextStyle(
              color: EmberColors.textHigh,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: const EdgeInsets.only(left: 6),
            child: Text(
              '➤  DeepSeek V4 Pro — jauh yang terbaik. Model keluarga DeepSeek lain (V3.2, V3 chat) juga bagus. Model DI LUAR keluarga DeepSeek cenderung menolak atau tersandung pada konten kartu NSFW, bahkan dengan tambahan di bawah.',
              style: TextStyle(
                color: EmberColors.textHigh,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Untuk Vision (analisis gambar saat membuat kartu):',
            style: TextStyle(
              color: EmberColors.textHigh,
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 4),
          Padding(
            padding: EdgeInsets.only(left: 6),
            child: Text(
              '➤  Qwen 3.6 Plus Uncensored — tersedia di Venice dan NanoGPT. Hasil terbaik untuk deskripsi karakter yang klinis seperti yang diminta prompt vision Pyre.',
              style: TextStyle(
                color: EmberColors.textHigh,
                fontSize: 12.5,
                height: 1.5,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: EmberColors.bgDeep.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(LucideIcons.info,
                    size: 13, color: EmberColors.textMid),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Atur ini di Lainnya → Koneksi API. Kartu teratas memungkinkan kamu menimpa penyedia Creator dan Vision secara terpisah dari penyedia chat utama.',
                    style: TextStyle(
                      color: EmberColors.textMid,
                      fontSize: 11.5,
                      height: 1.45,
                    ),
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

/// Custom rules appended to the architect's prompt. Power-user knob.
class _YourAdditionsCard extends StatelessWidget {
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String? tokens;
  const _YourAdditionsCard({
    required this.controller,
    required this.onChanged,
    required this.tokens,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Tambahanmu',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                if (tokens != null && tokens!.isNotEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: EmberColors.bgDeep,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                          color: EmberColors.stroke, width: 1),
                    ),
                    child: Text(
                      tokens!,
                      style: TextStyle(
                        color: EmberColors.textDim,
                        fontSize: 10,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Aturan khusus yang ditambahkan ke prompt arsitek. Contoh: "Selalu jawab dalam bahasa Portugis Brasil.", "Jaga penampilan tetap PG-13 kecuali kukatakan lain.", "Jadikan skenario bawaan bersetting SMA anime."',
              style: TextStyle(
                color: EmberColors.textMid,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: controller,
              onChanged: onChanged,
              minLines: 5,
              maxLines: 10,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                hintText:
                    'Ketik aturan tambahan / panduan gaya / preferensi bahasa. Kosongkan untuk menjalankan arsitek persis seperti bawaan.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Wave CY.18.192: the creator sampling knobs, moved here from the
/// deleted Model Settings screen. These only affect calls made inside
/// the Character Creator — the regular chat ignores them entirely and
/// uses the global "Default generation" defaults (now on the Presets
/// screen). Wrapped in an [ExpansionTile], collapsed by default, since
/// the shipped defaults work for almost everyone.
///
/// Stateful: holds a working `_draft` ModelSettings (clone-mutate-commit,
/// same pattern as the old Model Settings screen) so each slider drag
/// updates instantly and persists on release. Only the four creator
/// fields are edited; everything else round-trips untouched.
class _GenerationSettingsCard extends StatefulWidget {
  const _GenerationSettingsCard();

  @override
  State<_GenerationSettingsCard> createState() =>
      _GenerationSettingsCardState();
}

class _GenerationSettingsCardState extends State<_GenerationSettingsCard> {
  late ModelSettings _draft;

  @override
  void initState() {
    super.initState();
    _draft = context.read<AppStore>().modelSettings.copy();
  }

  // Copy the four creator knobs we own onto the LIVE store object rather
  // than replacing it with `_draft`. The "Your additions" textarea on
  // this same screen debounces edits straight onto `store.modelSettings`
  // — replacing the whole object here would clobber a pending addendum
  // edit (the draft was cloned at initState with the old addendum).
  void _commit() {
    final store = context.read<AppStore>();
    final ms = store.modelSettings;
    ms.creatorMaxTokens = _draft.creatorMaxTokens;
    ms.creatorTemperature = _draft.creatorTemperature;
    ms.visionTemperature = _draft.visionTemperature;
    ms.sheetTemperature = _draft.sheetTemperature;
    ms.creatorDescriptionSize = _draft.creatorDescriptionSize;
    store.updateModelSettings(ms);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 16),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        leading: Icon(LucideIcons.slidersHorizontal, color: EmberColors.primary, size: 20),
        title: const Text('Pengaturan generasi',
            style: TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
          'Parameter sampling khusus Creator (chat, analisis gambar, pembaruan sheet). Default cocok untuk kebanyakan pengaturan.',
          style: TextStyle(color: EmberColors.textMid, fontSize: 12),
        ),
        children: [
          // Wave CY.18.265: DESIRED size of the generated Description (char +
          // persona). A soft target, NOT the token cap below.
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Ukuran deskripsi',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(
                  'Seberapa panjang Deskripsi yang ditulis Creator untuk karakter dan persona. Target lunak, bukan batas — Standar sesuai bawaan Pyre.',
                  style: TextStyle(color: EmberColors.textMid, fontSize: 12),
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: SegmentedButton<CreatorDescriptionSize>(
                    segments: const [
                      ButtonSegment(
                          value: CreatorDescriptionSize.concise,
                          label: Text('Ringkas')),
                      ButtonSegment(
                          value: CreatorDescriptionSize.standard,
                          label: Text('Standar')),
                      ButtonSegment(
                          value: CreatorDescriptionSize.detailed,
                          label: Text('Detail')),
                      ButtonSegment(
                          value: CreatorDescriptionSize.veryDetailed,
                          label: Text('Maks')),
                    ],
                    selected: {_draft.creatorDescriptionSize},
                    showSelectedIcon: false,
                    onSelectionChanged: (s) {
                      setState(() => _draft.creatorDescriptionSize = s.first);
                      _commit();
                    },
                    style: ButtonStyle(
                      backgroundColor: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.selected)
                              ? EmberColors.primary
                              : EmberColors.bgElevated),
                      foregroundColor: WidgetStateProperty.resolveWith(
                          (states) => states.contains(WidgetState.selected)
                              ? EmberColors.onPrimary
                              : EmberColors.textMid),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
          SliderCard(
            label: 'Token maks Creator',
            subtitle:
                'Batas untuk ketiga panggilan creator. Model penalaran berat (DeepSeek V4, R1) menghabiskan 3-5 ribu token hanya untuk berpikir — biarkan tinggi agar isi kartu punya ruang. Default 12000.',
            value: _draft.creatorMaxTokens.toDouble(),
            min: 1024,
            max: 32768,
            divisions: 62,
            display: _draft.creatorMaxTokens.toString(),
            onChanged: (v) =>
                setState(() => _draft.creatorMaxTokens = v.round()),
            onChangeEnd: (_) => _commit(),
          ),
          SliderCard(
            label: 'Suhu — chat creator',
            subtitle:
                'Percakapan desain dengan asisten. Default 0.95 = kreatif; lebih rendah untuk balasan lebih fokus.',
            value: _draft.creatorTemperature,
            min: 0,
            max: 2,
            divisions: 40,
            display: _draft.creatorTemperature.toStringAsFixed(2),
            onChanged: (v) => setState(() => _draft.creatorTemperature = v),
            onChangeEnd: (_) => _commit(),
          ),
          SliderCard(
            label: 'Suhu — analisis gambar',
            subtitle:
                'Panggilan vision yang mendeskripsikan gambar terlampir. Biarkan rendah (0.3-0.5) agar model mencatat apa yang terlihat, bukan mengarang.',
            value: _draft.visionTemperature,
            min: 0,
            max: 1.5,
            divisions: 30,
            display: _draft.visionTemperature.toStringAsFixed(2),
            onChanged: (v) => setState(() => _draft.visionTemperature = v),
            onChangeEnd: (_) => _commit(),
          ),
          SliderCard(
            label: 'Suhu — pembaruan sheet',
            subtitle:
                'Penggabung JSON terstruktur yang mengisi kanvas setiap giliran. Mendekati nol (0.0-0.3) menjaga keluaran tetap bisa diurai.',
            value: _draft.sheetTemperature,
            min: 0,
            max: 1,
            divisions: 20,
            display: _draft.sheetTemperature.toStringAsFixed(2),
            onChanged: (v) => setState(() => _draft.sheetTemperature = v),
            onChangeEnd: (_) => _commit(),
          ),
        ],
      ),
    );
  }
}

/// Wave CY.18.108: the active forkable architect-prompt preset, shown
/// inline in Character Creator. Replaces the three old read-only
/// `_BasePromptSection` viewers AND the standalone "Creator Prompts"
/// More entry.
///
/// Shows the active [CreatorPreset] (name + DEFAULT badge when locked +
/// a one-line preview of its character prompt) and a button that opens
/// the shared [CreatorPresetsScreen] manager to fork/edit/switch
/// presets. The locked "Pyre Default" stays read-only there; the user
/// copies it to get an editable fork. The runtime already swaps the
/// base architect prompt from whichever preset is active
/// (`_architectPromptForSession`), so this card only surfaces that
/// choice — it does not change generation behaviour.
class _ArchitectPresetCard extends StatelessWidget {
  const _ArchitectPresetCard();

  @override
  Widget build(BuildContext context) {
    // Watch the store so the active-preset name/badge refresh in place
    // after the user forks or switches presets in the manager.
    final store = context.watch<AppStore>();
    final active = store.activeCreatorPreset;
    final locked = active?.locked ?? true;
    final name = active?.name ?? 'Bawaan Pyre';
    final preview = _presetPreview(active);

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  locked ? LucideIcons.lock : LucideIcons.layers,
                  size: 18,
                  color: EmberColors.primary,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    name,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                ),
                if (locked) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: EmberColors.primary.withValues(alpha: 0.22),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                          color:
                              EmberColors.primary.withValues(alpha: 0.5)),
                    ),
                    child: Text(
                      'BAWAAN',
                      style: TextStyle(
                        color: EmberColors.primary,
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Prompt arsitek dasar (Karakter / Skenario / Ubah) yang dijalankan Creator. "Pyre Default" bawaan bersifat hanya-baca — fork ke preset kustom untuk menulis ulang prompt dasar. Tambahanmu di atas tetap ditambahkan di atas preset aktif mana pun.',
              style: TextStyle(
                color: EmberColors.textMid,
                fontSize: 12,
                height: 1.4,
              ),
            ),
            if (preview != null) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: EmberColors.bgElevated,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: EmberColors.stroke, width: 1),
                ),
                child: Text(
                  preview,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: EmberColors.textHigh,
                    fontSize: 11,
                    height: 1.4,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => const CreatorPresetsScreen()),
                ),
                icon: const Icon(LucideIcons.slidersHorizontal, size: 18),
                label: Text(locked ? 'Fork atau ganti preset'
                    : 'Kelola preset prompt'),
                style: TextButton.styleFrom(
                  foregroundColor: EmberColors.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// One-line preview of the preset's character prompt (collapsed
  /// whitespace), or null when there's nothing to show.
  static String? _presetPreview(CreatorPreset? p) {
    if (p == null) return null;
    final src = p.characterPrompt.trim();
    if (src.isEmpty) return null;
    return src.replaceAll(RegExp(r'\s+'), ' ');
  }
}

/// Wave CY.18.32: collapsible help card. Distilled from the old
/// CharacterCreatorHelpScreen, with the model-recommendation content
/// removed (it's the prominent banner at the top of this screen now)
/// and the Provider Sign-up Links button removed entirely (Bug #8 —
/// the button was a low-value extra step; people who want providers
/// can search). What stays: how the conversation phases work, attach
/// buttons, NSFW guidance, tips, and the troubleshooting bullets.
///
/// Wave CY.18.201: expanded with the "What the Character Creator is"
/// overview and "The four conversation phases" sections, moved here
/// from CharacterCreatorHelpScreen (which is now a concise tips-only
/// quick-reference). This card is now the canonical long-form docs
/// surface; the in-Creator "?" help is actionable-tips-only.
// Wave CY.18.206: this card now delegates ALL rendering to the shared
// [HowItWorksCard] widget (lib/widgets/how_it_works_card.dart) — the
// same renderer the Long-term Memory / Live Sheet / Script explainers
// use. The content below is unchanged from the previous inline version
// (just restructured into HowItWorksSection blocks), so the Creator card
// renders byte-identical to before.
class _HowItWorksCard extends StatelessWidget {
  const _HowItWorksCard();

  @override
  Widget build(BuildContext context) {
    return const HowItWorksCard(
      title: 'Cara kerja Creator',
      subtitle: 'Apa itu, fase, mode, tips, pemecahan masalah.',
      sections: [
              HowItWorksSection('Apa itu', [
                HowItWorksBlock.paragraph(
                    'Buka Pustaka → **Buat**. Creator adalah percakapan: kamu menggambarkan idenya, AI bertanya seperlunya, lalu menulis kartu lengkap.'),
              ]),
              HowItWorksSection('Alurnya', [
                HowItWorksBlock.bullet(
                    '**Obrolkan** idenya. Lembar masih kosong pada tahap ini.'),
                HowItWorksBlock.bullet(
                    '**Bangun**: bilang siap atau ketik /build. AI menulis seluruh kartu dalam beberapa tahap otomatis.'),
                HowItWorksBlock.bullet(
                    '**Periksa** di tab Lembar; ketuk kolom untuk mengubahnya sendiri.'),
                HowItWorksBlock.bullet(
                    '**Simpan**, atau minta perubahan lagi. AI hanya mengubah yang diminta.'),
              ]),
              HowItWorksSection('Yang bisa dibuat', [
                HowItWorksBlock.bullet(
                    '**Karakter**: satu tokoh.'),
                HowItWorksBlock.bullet(
                    '**Skenario**: sebuah latar dengan narator yang memerankan para NPC.'),
                HowItWorksBlock.bullet(
                    '**Lorebook** dibuat dari bagian Lorebook di Pustaka.'),
                HowItWorksBlock.bullet(
                    '**Ubah dengan AI** membuka karakter atau persona yang sudah ada.'),
              ]),
              HowItWorksSection('Instruksi tambahan', [
                HowItWorksBlock.paragraph(
                    'Kotak teks di layar ini ditambahkan ke prompt tiap sesi Creator sebagai aturan tetap.'),
              ]),
              HowItWorksSection('Bila bermasalah', [
                HowItWorksBlock.bullet(
                    'Lembar kosong setelah membangun: ketik /build lagi atau ganti model.'),
                HowItWorksBlock.bullet(
                    'Gambar gagal dianalisis: pilih penyedia vision di Koneksi API.'),
              ]),
            ],
    );
  }
}
