// Pyre 1.1 (F4) — Regex (find/replace) management UI.
//
// A list of rules (enable/disable + edit + delete + add-new + import from a
// SillyTavern regex .json), and a full-screen editor with a LIVE TEST box so
// the user sees the effect of their rule immediately.
//
// All transformation is NON-DESTRUCTIVE — see services/regex_rules.dart. This
// screen only manages the rule list in AppStore.

import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/regex_rules.dart';
import '../services/regex_safety.dart';
import '../state/app_store.dart';
import '../theme.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/how_it_works_card.dart';

class RegexRulesScreen extends StatelessWidget {
  const RegexRulesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    // 2026-07-03: shown in RUN order (sortOrder; ties keep list position) —
    // the same order applyRegexRules executes, so what you see is what runs.
    final rules = regexRulesInOrder(
        store.regexRules.where((r) => !r.deleted).toList(growable: false));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Regex (cari/ganti)'),
        actions: [
          IconButton(
            icon: const Icon(Icons.file_upload_outlined),
            tooltip: 'Impor dari SillyTavern…',
            onPressed: () => _importStRegexFile(context),
          ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Aturan baru',
            onPressed: () => _openEditor(context, null),
          ),
        ],
      ),
      // Wave: the "How it works" explainer is now PERSISTENT at the top
      // (it used to be an EmptyState that vanished once a rule existed).
      // The screen is a single ListView: the card, then either an empty
      // hint or the rule list.
      body: ListView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        children: [
          const HowItWorksCard(
            title: 'Cara kerja aturan regex',
            subtitle: 'Cari/ganti langsung, tidak merusak.',
            sections: [
              HowItWorksSection('What it is', [
                HowItWorksBlock.paragraph(
                    'A **regex rule** is a find/replace that rewrites chat '
                    'text on the fly — strip a model\'s quirk, reformat '
                    'names, hide tokens, or clean up stray markup.'),
              ]),
              HowItWorksSection('Where it applies', [
                HowItWorksBlock.bullet(
                    '**Displayed text** — transforms only the chat bubble '
                    'you see.'),
                HowItWorksBlock.bullet(
                    '**Prompt sent to the model** — transforms the history '
                    'in-flight before it\'s sent.'),
                HowItWorksBlock.bullet(
                    'A rule can target **user input**, **AI output**, or '
                    'both. Pick the streams and stages in the editor.'),
              ]),
              HowItWorksSection('Non-destructive', [
                HowItWorksBlock.paragraph(
                    'Your stored messages are **never changed**. Toggling a '
                    'rule off — or deleting it — instantly reverts to the '
                    'original text. It\'s always safe to experiment.'),
              ]),
              HowItWorksSection('Building & importing', [
                HowItWorksBlock.bullet(
                    'Tap **+** to write a rule, with a **live test box** so '
                    'you see the effect as you type.'),
                HowItWorksBlock.bullet(
                    '**Import SillyTavern regex** scripts with the upload '
                    'button.'),
              ]),
            ],
          ),
          const SizedBox(height: 8),
          if (rules.isEmpty)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 4, vertical: 16),
              child: Text(
                'Belum ada aturan regex. Ketuk + untuk membuat.',
                textAlign: TextAlign.center,
                style: TextStyle(color: EmberColors.textDim, fontSize: 13),
              ),
            )
          else
            // 2026-07-03 (owner: "vale"): drag-to-reorder. Rules run top to
            // bottom and chained rules feed each other, so position is
            // behavior — the handle makes it explicit and the new order
            // syncs (sortOrder rides each record's LWW).
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: rules.length,
              // onReorderItem (vs deprecated onReorder) already adjusts
              // newIndex for the removed slot — no manual fix-up.
              onReorderItem: (oldIndex, newIndex) {
                final ordered = [for (final r in rules) r.id];
                final moved = ordered.removeAt(oldIndex);
                ordered.insert(newIndex, moved);
                context.read<AppStore>().reorderRegexRules(ordered);
              },
              itemBuilder: (context, i) {
                final r = rules[i];
                return Padding(
                  key: ValueKey(r.id),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Card(
                    margin: EdgeInsets.zero,
                    child: ListTile(
                      leading: ReorderableDragStartListener(
                        index: i,
                        child: Icon(Icons.drag_indicator,
                            color: EmberColors.textMid),
                      ),
                      title: Text(
                        r.name.isEmpty ? '(aturan tanpa nama)' : r.name,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      subtitle: Text(
                        _subtitleFor(r),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(color: EmberColors.textMid),
                      ),
                      onTap: () => _openEditor(context, r),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Switch(
                            value: r.enabled,
                            onChanged: (v) {
                              final edited = r.clone()..enabled = v;
                              context
                                  .read<AppStore>()
                                  .updateRegexRule(edited);
                            },
                          ),
                          PopupMenuButton<String>(
                            icon: Icon(Icons.more_vert,
                                color: EmberColors.textMid),
                            onSelected: (choice) async {
                              if (choice == 'edit') {
                                _openEditor(context, r);
                              } else if (choice == 'delete') {
                                final ok = await confirmDelete(
                                  context,
                                  title: 'Hapus aturan?',
                                  message:
                                      'Hapus "${r.name}"? Ini hanya menghapus aturannya — pesanmu tidak tersentuh.',
                                );
                                if (ok && context.mounted) {
                                  context
                                      .read<AppStore>()
                                      .removeRegexRule(r.id);
                                }
                              }
                            },
                            itemBuilder: (_) => const [
                              PopupMenuItem(
                                  value: 'edit', child: Text('Ubah')),
                              PopupMenuItem(
                                  value: 'delete', child: Text('Hapus')),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }

  static String _subtitleFor(RegexRule r) {
    final streamBits = <String>[];
    if (r.streams.contains(RegexStream.userInput)) streamBits.add('User');
    if (r.streams.contains(RegexStream.aiOutput)) streamBits.add('AI');
    final stageBits = <String>[];
    if (r.affectsDisplay) stageBits.add('display');
    if (r.affectsPrompt) stageBits.add('prompt');
    final flags = r.flags.isEmpty ? '' : '/${r.flags}';
    final pat = r.pattern.isEmpty ? '(empty)' : '/${r.pattern}$flags';
    return '$pat  ·  ${streamBits.join("+")}  ·  ${stageBits.join("+")}';
  }

  void _openEditor(BuildContext context, RegexRule? existing) {
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => RegexRuleEditorScreen(existing: existing),
    ));
  }

  Future<void> _importStRegexFile(BuildContext context) async {
    final store = context.read<AppStore>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['json'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final bytes = result.files.first.bytes;
      if (bytes == null) {
        messenger.showSnackBar(
          const SnackBar(content: Text('Tidak bisa membaca file.')),
        );
        return;
      }
      dynamic root;
      try {
        root = jsonDecode(utf8.decode(bytes));
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text('JSON tidak valid: $e')));
        return;
      }
      final parsed = parseStRegexScripts(root);
      if (parsed.isEmpty) {
        messenger.showSnackBar(const SnackBar(
            content: Text(
                'Tidak ada skrip regex SillyTavern di file itu (diharapkan objek skrip, array skrip, atau {regexScripts: […]}).')));
        return;
      }
      // 2026-07-03 review: skip equivalents (re-importing a file used to
      // stack duplicate rules that all ran) and surface rules the parser
      // imported DISABLED (ST-disabled or unsupported ST placements like
      // world-info/reasoning scripts).
      var added = 0;
      var skipped = 0;
      var disabledCount = 0;
      for (final r in parsed) {
        // 2026-07-13 (audit round 19, ReDoS): a catastrophic-backtracking
        // pattern arriving via import is KEPT but DISABLED — data
        // conservation over silent drops; enabling it is then a conscious
        // act (and the editor's own save probe will warn again). Counted in
        // the existing "imported disabled (review before enabling)" bucket.
        if (r.enabled && !await regexPatternIsSafe(r.pattern, r.flags)) {
          r.enabled = false;
        }
        if (store.addRegexRuleIfNew(r)) {
          added++;
          if (!r.enabled) disabledCount++;
        } else {
          skipped++;
        }
      }
      final parts = <String>[
        'Imported $added rule${added == 1 ? "" : "s"}',
        if (skipped > 0) '$skipped duplicate${skipped == 1 ? "" : "s"} skipped',
        if (disabledCount > 0)
          '$disabledCount imported disabled (review before enabling)',
      ];
      messenger.showSnackBar(SnackBar(content: Text('${parts.join(' · ')}.')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Impor gagal: $e')));
    }
  }
}

/// Full-screen editor for a single [RegexRule] plus a live TEST box.
class RegexRuleEditorScreen extends StatefulWidget {
  final RegexRule? existing;
  const RegexRuleEditorScreen({super.key, this.existing});

  @override
  State<RegexRuleEditorScreen> createState() => _RegexRuleEditorScreenState();
}

class _RegexRuleEditorScreenState extends State<RegexRuleEditorScreen> {
  late final TextEditingController _name;
  // "Find" accepts either a raw pattern OR a `/pat/flags` literal. We keep the
  // raw text the user typed and split it via parseRegexLiteral on save + in
  // the live preview.
  late final TextEditingController _find;
  late final TextEditingController _replace;
  late final TextEditingController _trim;
  late final TextEditingController _sample;

  bool _userInput = true;
  bool _aiOutput = true;
  bool _affectsDisplay = true;
  bool _affectsPrompt = true;
  bool _enabled = true;

  // Live-test stream selector.
  RegexStream _testStream = RegexStream.aiOutput;

  @override
  void initState() {
    super.initState();
    final r = widget.existing;
    _name = TextEditingController(text: r?.name ?? '');
    // Show the rule back as a `/pat/flags` literal when it has flags, else the
    // raw pattern.
    final findText = r == null
        ? ''
        : (r.flags.isEmpty ? r.pattern : '/${r.pattern}/${r.flags}');
    _find = TextEditingController(text: findText);
    _replace = TextEditingController(text: r?.replacement ?? '');
    _trim = TextEditingController(text: (r?.trimStrings ?? const []).join('\n'));
    _sample = TextEditingController(
        text: 'The quick brown fox jumps over the lazy dog.');
    _userInput = r?.streams.contains(RegexStream.userInput) ?? true;
    _aiOutput = r?.streams.contains(RegexStream.aiOutput) ?? true;
    _affectsDisplay = r?.affectsDisplay ?? true;
    _affectsPrompt = r?.affectsPrompt ?? true;
    _enabled = r?.enabled ?? true;
    // Listen so the live preview updates as the user types.
    for (final c in [_find, _replace, _trim, _sample]) {
      c.addListener(_onChanged);
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _find.dispose();
    _replace.dispose();
    _trim.dispose();
    _sample.dispose();
    super.dispose();
  }

  void _onChanged() => setState(() {});

  /// 2026-07-03 review: inline validity feedback for the Find box. The
  /// APPLY engine deliberately no-ops an invalid pattern (never crash a
  /// render), which made a typo'd rule indistinguishable from "no match" —
  /// it failed silently forever. Empty box → no error (the save gate has
  /// its own message).
  String? _findErrorText() {
    final raw = _find.text;
    if (raw.trim().isEmpty) return null;
    final lit = parseRegexLiteral(raw);
    if (lit.pattern.isEmpty) return 'Pattern is empty.';
    return regexPatternIsValid(lit.pattern, lit.flags)
        ? null
        : 'Invalid regex — this rule would never match anything.';
  }

  /// Build the in-progress rule from the current form fields (for preview /
  /// save). Always targets BOTH stages here so the live preview reflects the
  /// pattern regardless of the affects* toggles; the preview passes the chosen
  /// stage at call time.
  RegexRule _buildRuleForPreview() {
    final lit = parseRegexLiteral(_find.text);
    final trims = _trim.text
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    return RegexRule(
      name: _name.text,
      pattern: lit.pattern,
      flags: lit.flags,
      replacement: _replace.text,
      trimStrings: trims,
      streams: [
        if (_userInput) RegexStream.userInput,
        if (_aiOutput) RegexStream.aiOutput,
      ],
      // For the live preview we force BOTH stages true so the chosen-stage
      // call always sees the rule; the saved rule uses the real toggles.
      affectsDisplay: true,
      affectsPrompt: true,
      enabled: true,
    );
  }

  Future<void> _save() async {
    final lit = parseRegexLiteral(_find.text);
    final messenger = ScaffoldMessenger.of(context);
    // 2026-07-03 review: an empty pattern saves a dead rule and an invalid
    // one no-ops forever — stop at the door with a clear message instead.
    if (lit.pattern.isEmpty) {
      messenger.showSnackBar(const SnackBar(
          content:
              Text('Tambahkan pola Cari dulu — aturan kosong tidak pernah berjalan.')));
      return;
    }
    if (!regexPatternIsValid(lit.pattern, lit.flags)) {
      messenger.showSnackBar(const SnackBar(
          content: Text(
              'Perbaiki pola Cari — itu bukan regex valid, jadi aturannya tidak akan pernah berjalan.')));
      return;
    }
    // 2026-07-13 (audit round 19, ReDoS): probe the pattern in a killable
    // isolate before it can ever run against chat text — a catastrophic-
    // backtracking pattern would otherwise freeze the UI on every bubble /
    // prompt build with no way back but force-closing the app.
    if (!await regexPatternIsSafe(lit.pattern, lit.flags)) {
      messenger.showSnackBar(const SnackBar(
          content: Text(
              'Pola ini bisa membekukan aplikasi (catastrophic backtracking). Sederhanakan — hindari kuantifier bersarang seperti (a+)+.')));
      return;
    }
    if (!mounted) return;
    final trims = _trim.text
        .split('\n')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    final streams = <RegexStream>[
      if (_userInput) RegexStream.userInput,
      if (_aiOutput) RegexStream.aiOutput,
    ];
    if (streams.isEmpty) {
      // A rule with no stream would never fire — default to both rather than
      // silently saving a dead rule.
      streams
        ..add(RegexStream.userInput)
        ..add(RegexStream.aiOutput);
    }
    final store = context.read<AppStore>();
    final existing = widget.existing;
    if (existing == null) {
      store.addRegexRule(RegexRule(
        name: _name.text.trim().isEmpty ? 'Rule' : _name.text.trim(),
        pattern: lit.pattern,
        flags: lit.flags,
        replacement: _replace.text,
        trimStrings: trims,
        streams: streams,
        affectsDisplay: _affectsDisplay,
        affectsPrompt: _affectsPrompt,
        enabled: _enabled,
      ));
    } else {
      final edited = existing.clone()
        ..name = _name.text.trim().isEmpty ? 'Rule' : _name.text.trim()
        ..pattern = lit.pattern
        ..flags = lit.flags
        ..replacement = _replace.text
        ..trimStrings = trims
        ..streams = streams
        ..affectsDisplay = _affectsDisplay
        ..affectsPrompt = _affectsPrompt
        ..enabled = _enabled;
      store.updateRegexRule(edited);
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final previewRule = _buildRuleForPreview();
    final preview = applyRegexRules(
      _sample.text,
      [previewRule],
      stream: _testStream,
      stage: RegexStage.display,
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existing == null ? 'Aturan baru' : 'Ubah aturan'),
        actions: [
          TextButton(
            onPressed: _save,
            child: const Text('Simpan'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          TextField(
            controller: _name,
            decoration: const InputDecoration(
              labelText: 'Nama',
              hintText: 'mis. Hapus arahan panggung',
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _find,
            decoration: InputDecoration(
              labelText: 'Cari',
              helperText: 'Sebuah regex. Menerima /pola/flag atau pola mentah. Flag: i (abaikan huruf besar-kecil), g (ganti semua), m (multibaris), s (titik cocok dengan baris baru).',
              helperMaxLines: 3,
              errorText: _findErrorText(),
            ),
            style: const TextStyle(fontFamily: 'monospace'),
            maxLines: null,
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _replace,
            decoration: const InputDecoration(
              labelText: 'Ganti',
              helperText: 'Pakai \$1..\$9 untuk grup tangkapan dan {{match}} untuk seluruh kecocokan.',
              helperMaxLines: 2,
            ),
            style: const TextStyle(fontFamily: 'monospace'),
            maxLines: null,
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _trim,
            decoration: const InputDecoration(
              labelText: 'Pangkas string (opsional)',
              helperText: 'Satu per baris. Substring ini dibuang dari teks yang cocok di mana pun {{match}} dipakai.',
              helperMaxLines: 2,
            ),
            maxLines: null,
          ),
          const SizedBox(height: 18),
          Text('Berlaku untuk',
              style: TextStyle(
                  fontWeight: FontWeight.w600, color: EmberColors.textHigh)),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            value: _userInput,
            onChanged: (v) => setState(() => _userInput = v ?? false),
            title: const Text('Input pengguna (giliran kamu / persona)'),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            value: _aiOutput,
            onChanged: (v) => setState(() => _aiOutput = v ?? false),
            title: const Text('Keluaran AI (giliran karakter)'),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: _affectsDisplay,
            onChanged: (v) => setState(() => _affectsDisplay = v),
            title: const Text('Terapkan ke teks yang ditampilkan'),
            subtitle: const Text('Mengubah bubble chat (penyimpanan tidak tersentuh).'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: _affectsPrompt,
            onChanged: (v) => setState(() => _affectsPrompt = v),
            title: const Text('Terapkan ke prompt yang dikirim ke model'),
            subtitle:
                const Text('Mengubah riwayat saat dikirim (penyimpanan tidak tersentuh).'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            value: _enabled,
            onChanged: (v) => setState(() => _enabled = v),
            title: const Text('Aktif'),
          ),
          Divider(height: 32, color: EmberColors.stroke),
          // ── Live test box ─────────────────────────────────────────────
          Row(
            children: [
              Text('Uji',
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: EmberColors.textHigh)),
              const Spacer(),
              SegmentedButton<RegexStream>(
                segments: const [
                  ButtonSegment(
                      value: RegexStream.userInput, label: Text('Pengguna')),
                  ButtonSegment(
                      value: RegexStream.aiOutput, label: Text('AI')),
                ],
                selected: {_testStream},
                onSelectionChanged: (s) =>
                    setState(() => _testStream = s.first),
                showSelectedIcon: false,
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _sample,
            decoration: const InputDecoration(
              labelText: 'Teks contoh',
              border: OutlineInputBorder(),
            ),
            maxLines: null,
          ),
          const SizedBox(height: 10),
          Text('Hasil',
              style: TextStyle(color: EmberColors.textMid, fontSize: 12)),
          const SizedBox(height: 4),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: EmberColors.bgElevated,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: EmberColors.stroke),
            ),
            child: SelectableText(
              preview.isEmpty ? '(kosong)' : preview,
              style: TextStyle(color: EmberColors.textHigh),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Hasil menampilkan pratinjau transformasi TAMPILAN untuk aliran yang dipilih. Berlaku terlepas dari sakelar di atas agar kamu bisa melihat polanya bekerja.',
            style: TextStyle(color: EmberColors.textDim, fontSize: 11),
          ),
        ],
      ),
    );
  }
}
