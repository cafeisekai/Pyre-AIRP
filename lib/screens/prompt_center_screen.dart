// Pusat Prompt: semua prompt aplikasi di satu daftar. Setiap teks dibuka
// dalam keadaan hanya-baca; mengubahnya selalu didahului peringatan.

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/models.dart' show lockedDefaultPresetId;
import '../services/prompt_center.dart';
import '../state/app_store.dart';
import '../theme.dart';
import 'presets_screen.dart';

/// Prompt chat yang dibawa preset; preset lain memakai teksnya sendiri.
const _presetPrompts = {
  'chat.utama', 'chat.pengingat', 'chat.tiru', 'chat.lanjut', //
};

Future<bool> _ask(BuildContext context,
        {required String title,
        required String body,
        required String action}) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Batal')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true), child: Text(action)),
        ],
      ),
    ) ??
    false;

class PromptCenterScreen extends StatelessWidget {
  const PromptCenterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final all = kPromptGroups.values.expand((g) => g);
    final changed = all.where((d) => store.customPrompt(d.id) != null).toList();
    final preset = store.activePreset;
    final ownPreset = preset != null && preset.id != lockedDefaultPresetId;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pusat Prompt'),
        actions: [
          if (changed.isNotEmpty)
            IconButton(
              icon: const Icon(LucideIcons.rotateCcw),
              tooltip: 'Kembalikan semua ke bawaan',
              onPressed: () async {
                final ok = await _ask(context,
                    title: 'Kembalikan ${changed.length} prompt?',
                    body: 'Semua teks yang kamu ubah akan hilang:\n'
                        '${changed.map((d) => '• ${d.title}').join('\n')}',
                    action: 'Kembalikan');
                if (!ok) return;
                for (final d in changed) {
                  store.setPrompt(d.id, null);
                }
              },
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
            child: Text(
              'Teks bawaan sudah disetel untuk kebanyakan model. Ubah hanya '
              'yang perlu; semuanya bisa dikembalikan. Aturan usia tidak ada '
              'di sini karena selalu berlaku.',
              style: TextStyle(color: EmberColors.textMid, height: 1.4),
            ),
          ),
          if (ownPreset)
            Card(
              color: EmberColors.bgElevated,
              child: ListTile(
                leading:
                    Icon(LucideIcons.layers, color: EmberColors.primary),
                title: Text('Preset aktif: ${preset.name}'),
                subtitle: const Text(
                    'Prompt bertanda preset di bawah hanya berlaku untuk '
                    'preset bawaan. Ketuk untuk membuka daftar preset.'),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const PresetsScreen())),
              ),
            ),
          for (final MapEntry(key: group, value: defs)
              in kPromptGroups.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 16, 8, 6),
              child: Text(group,
                  style: TextStyle(
                      color: EmberColors.primary,
                      fontWeight: FontWeight.w600)),
            ),
            Card(
              margin: EdgeInsets.zero,
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  for (final d in defs)
                    ListTile(
                      title: Text(d.title),
                      subtitle: Text(
                          ownPreset && _presetPrompts.contains(d.id)
                              ? '${d.note} (preset bawaan)'
                              : d.note),
                      trailing: store.customPrompt(d.id) == null
                          ? Icon(LucideIcons.chevronRight,
                              size: 20, color: EmberColors.textDim)
                          : Text('Diubah',
                              style: TextStyle(
                                  color: EmberColors.primary,
                                  fontWeight: FontWeight.w600)),
                      onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => PromptEditScreen(def: d))),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class PromptEditScreen extends StatefulWidget {
  final PromptDef def;
  const PromptEditScreen({super.key, required this.def});

  @override
  State<PromptEditScreen> createState() => _PromptEditScreenState();
}

class _PromptEditScreenState extends State<PromptEditScreen> {
  late final TextEditingController _ctl;
  bool _editing = false;

  PromptDef get _def => widget.def;
  String get _saved =>
      context.read<AppStore>().customPrompt(_def.id) ?? _def.builtIn;

  @override
  void initState() {
    super.initState();
    _ctl = TextEditingController(text: _saved);
  }

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  Future<void> _startEditing() async {
    final ok = await _ask(context,
        title: 'Ubah prompt ini?',
        body: 'Perubahan langsung memengaruhi cara model menjawab dan bisa '
            'merusak format balasan. Teks bawaan tetap tersimpan, jadi bisa '
            'dikembalikan kapan saja.',
        action: 'Ubah');
    if (ok && mounted) setState(() => _editing = true);
  }

  Future<void> _save() async {
    final text = _ctl.text.trim();
    final missing = missingPromptParts(_def, text);
    if (text.isNotEmpty && missing.isNotEmpty) {
      final ok = await _ask(context,
          title: 'Ada bagian yang hilang',
          body: 'Aplikasi membutuhkan bagian ini:\n${missing.join('\n')}\n\n'
              'Tanpa itu, sebagian fitur bisa berhenti bekerja.',
          action: 'Tetap simpan');
      if (!ok) return;
    }
    if (!mounted) return;
    context
        .read<AppStore>()
        .setPrompt(_def.id, text == _def.builtIn.trim() ? null : text);
    setState(() {
      _ctl.text = _saved;
      _editing = false;
    });
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Prompt tersimpan.')));
  }

  Future<void> _restore() async {
    final ok = await _ask(context,
        title: 'Kembalikan ke bawaan?',
        body: 'Teks yang kamu ubah akan hilang.',
        action: 'Kembalikan');
    if (!ok || !mounted) return;
    context.read<AppStore>().setPrompt(_def.id, null);
    setState(() {
      _ctl.text = _def.builtIn;
      _editing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final custom = context.watch<AppStore>().customPrompt(_def.id) != null;
    return PopScope(
      canPop: !_editing || _ctl.text == _saved,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final ok = await _ask(context,
            title: 'Buang perubahan?',
            body: 'Perubahan yang belum disimpan akan hilang.',
            action: 'Buang');
        if (!ok || !context.mounted) return;
        _ctl.text = _saved;
        Navigator.pop(context);
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(_def.title),
          actions: [
            if (custom)
              IconButton(
                  icon: const Icon(LucideIcons.rotateCcw),
                  tooltip: 'Kembalikan ke bawaan',
                  onPressed: _restore),
            IconButton(
              icon: const Icon(LucideIcons.copy),
              tooltip: 'Salin teks',
              onPressed: () =>
                  Clipboard.setData(ClipboardData(text: _ctl.text)),
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                    _def.keep.isEmpty
                        ? _def.note
                        : '${_def.note} Jangan hapus '
                            '${_def.keep.join(', ')}.',
                    style: TextStyle(color: EmberColors.textMid)),
                const SizedBox(height: 12),
                Expanded(
                  child: TextField(
                    controller: _ctl,
                    readOnly: !_editing,
                    expands: true,
                    maxLines: null,
                    textAlignVertical: TextAlignVertical.top,
                    style: const TextStyle(fontSize: 13, height: 1.45),
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  icon: Icon(_editing ? LucideIcons.check : LucideIcons.pencil,
                      size: 18),
                  label: Text(_editing ? 'Simpan' : 'Ubah'),
                  onPressed: _editing ? _save : _startEditing,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
