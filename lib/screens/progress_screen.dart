// Tab Progres: keadaan terkini tiap tokoh di satu chat, bisa diubah langsung.
// Datanya Live Sheet (lib/services/live_sheet.dart), yang juga dikirim ke model.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/chat_persona.dart';
import '../services/live_sheet.dart' as lsheet;
import '../services/memory.dart' show storyTimeIn;
import '../state/app_store.dart';
import '../theme.dart';
import '../widgets/avatar.dart';
import '../widgets/confirm_dialog.dart';
import '../widgets/empty_state.dart';
import 'live_sheet_settings_screen.dart';

const Map<String, IconData> _profileIcons = {
  'umur': LucideIcons.cake,
  'tinggi': LucideIcons.ruler,
  'berat': LucideIcons.weight,
  'pekerjaan': LucideIcons.briefcase,
  'pendidikan': LucideIcons.graduationCap,
  'status hubungan': LucideIcons.heart,
  'tempat tinggal': LucideIcons.house,
  'keuangan': LucideIcons.wallet,
};

IconData _sectionIcon(LiveSheetSection s) => switch (s) {
      LiveSheetSection.profile => LucideIcons.idCard,
      LiveSheetSection.appearance => LucideIcons.scanFace,
      LiveSheetSection.clothing => LucideIcons.shirt,
      LiveSheetSection.conditions => LucideIcons.activity,
      LiveSheetSection.possessions => LucideIcons.backpack,
      LiveSheetSection.relations => LucideIcons.users,
      LiveSheetSection.plans => LucideIcons.calendarClock,
      LiveSheetSection.facts => LucideIcons.notebookPen,
    };

/// Urutan kartu di bawah profil.
const _sectionOrder = [
  LiveSheetSection.relations,
  LiveSheetSection.plans,
  LiveSheetSection.conditions,
  LiveSheetSection.possessions,
  LiveSheetSection.clothing,
  LiveSheetSection.appearance,
  LiveSheetSection.facts,
];

(String, String) _split(String text) {
  final i = text.indexOf(':');
  return i <= 0
      ? ('', text)
      : (text.substring(0, i).trim(), text.substring(i + 1).trim());
}

class ProgressScreen extends StatefulWidget {
  final String chatId;
  const ProgressScreen({super.key, required this.chatId});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  bool _busy = false;
  String? _selected; // nama, karena id entitas bisa berbeda antar snapshot

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Chat? _chat(AppStore store) =>
      store.chats.where((c) => c.id == widget.chatId).firstOrNull;

  Iterable<Character> _characters(AppStore store, Chat chat) =>
      chat.characterIds
          .map((id) => chat.characterSnapshots[id] ?? store.characterById(id))
          .whereType<Character>();

  Iterable<Persona> _personas(AppStore store, Chat chat) => {
        for (final id in chat.effectivePersonaIds)
          if (id != kExplicitNoPersonaId) store.personaById(id),
        chatPersonaFor(store, chat),
      }.whereType<Persona>();

  void _setEnabled(AppStore store, Chat chat, bool on) {
    chat.liveSheetEnabled = on;
    if (on) {
      lsheet.ensureLiveSheetSeed(
        chat: chat,
        personaNames: [for (final p in _personas(store, chat)) p.name],
        characters: _characters(store, chat),
      );
    }
    store.touchChat(chat);
  }

  String? _cardText(AppStore store, Chat chat, LiveSheetEntity e) {
    final text = switch (e.kind) {
      LiveSheetEntityKind.user => _personas(store, chat)
          .where((p) => p.name == e.name)
          .firstOrNull
          ?.description,
      LiveSheetEntityKind.char => _characters(store, chat)
          .where((c) => c.name == e.name)
          .firstOrNull
          ?.description,
      LiveSheetEntityKind.npc => null,
    };
    return text == null || text.trim().isEmpty ? null : text;
  }

  String? _avatar(AppStore store, Chat chat, LiveSheetEntity e) =>
      switch (e.kind) {
        LiveSheetEntityKind.user => _personas(store, chat)
            .where((p) => p.name == e.name)
            .firstOrNull
            ?.avatar,
        LiveSheetEntityKind.char => _characters(store, chat)
            .where((c) => c.name == e.name)
            .firstOrNull
            ?.avatar,
        LiveSheetEntityKind.npc => null,
      };

  // ─── model ────────────────────────────────────────────────────────────────

  /// Penyedia siap pakai, atau null dengan pesan penjelas.
  ApiProvider? _ready(AppStore store, Chat chat) {
    if (lsheet.isLiveSheetInFlight(chat.id)) {
      _toast('Progres sedang diperbarui. Coba sebentar lagi.');
      return null;
    }
    final provider = store.chatPrimaryProvider(chat);
    if (provider == null) _toast('Atur penyedia dulu.');
    return provider;
  }

  Future<void> _update(AppStore store, Chat chat) async {
    final provider = _ready(store, chat);
    final active = lsheet.activeLiveSheetSnapshot(chat);
    if (provider == null || active == null || _busy) return;
    setState(() => _busy = true);
    try {
      if (active.entities.every((e) => !e.hasAnyFact)) {
        for (final e in active.entities.toList()) {
          if (!await _seed(store, chat, e, provider)) return;
        }
        // Semua pesan sudah tercatat; pembaruan berikutnya mulai dari sini.
        lsheet.reanchorSnapshotToLatest(chat, active);
        store.touchChat(chat);
        return _toast('Progres diisi dari cerita.');
      }
      if (!lsheet.liveSheetHasNewMessages(chat)) {
        return _toast('Sudah terbaru.');
      }
      final errors = lsheet.LiveSheetErrors.log.length;
      final next = await lsheet.generateLiveSheetUpdate(
        chat: chat,
        provider: provider,
        settings: store.modelSettings,
        liveSheetSettings: store.liveSheetSettings,
      );
      if (next == null) {
        return _toast(lsheet.LiveSheetErrors.log.length > errors
            ? 'Gagal memperbarui: ${lsheet.LiveSheetErrors.log.first}'
            : 'Balasan model tidak terbaca. Coba lagi.');
      }
      final same = lsheet.sameLiveSheetFacts(active, next);
      lsheet.appendLiveSheetSnapshot(chat, next);
      store.touchChat(chat);
      _toast(same ? 'Tidak ada perubahan berarti.' : 'Progres diperbarui.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _seed(AppStore store, Chat chat, LiveSheetEntity e,
      ApiProvider provider) async {
    final seeded = await lsheet.seedLiveSheetEntity(
      chat: chat,
      entityName: e.name,
      kind: e.kind,
      cardDescription: _cardText(store, chat, e),
      provider: provider,
      settings: store.modelSettings,
      liveSheetSettings: store.liveSheetSettings,
    );
    if (seeded == null) {
      _toast('Gagal mengisi progres ${e.name}.');
      return false;
    }
    e.sections
        .addAll(lsheet.mergeSeedSections(existing: e.sections, seeded: seeded));
    store.touchChat(chat);
    return true;
  }

  Future<void> _refill(AppStore store, Chat chat, LiveSheetEntity e) async {
    final provider = _ready(store, chat);
    if (provider == null || _busy) return;
    setState(() => _busy = true);
    try {
      await _seed(store, chat, e, provider);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // ─── tokoh ────────────────────────────────────────────────────────────────

  Future<void> _addNpc(
      AppStore store, Chat chat, LiveSheetSnapshot active) async {
    final name = await _askText(context,
        title: 'Tambah tokoh', label: 'Nama', action: 'Tambah');
    if (name == null || name.text.isEmpty) return;
    if (active.entities
        .any((e) => e.name.toLowerCase() == name.text.toLowerCase())) {
      return _toast('${name.text} sudah ada.');
    }
    active.entities.add(LiveSheetEntity(
        id: newId('lse'), name: name.text, kind: LiveSheetEntityKind.npc));
    store.touchChat(chat);
    setState(() => _selected = name.text);
  }

  Future<void> _remove(AppStore store, Chat chat, LiveSheetSnapshot active,
      LiveSheetEntity e) async {
    final ok = await confirmDelete(context,
        title: 'Hapus ${e.name} dari progres?',
        message: 'Semua catatan tentangnya di chat ini ikut terhapus.');
    if (!ok || !mounted) return;
    active.entities.removeWhere((x) => x.id == e.id);
    store.touchChat(chat);
    setState(() => _selected = null);
  }

  // ─── fakta ────────────────────────────────────────────────────────────────

  /// Ubah [fact], atau tambah bila null. [key] terisi = baris profil tetap.
  Future<void> _edit(AppStore store, Chat chat, LiveSheetEntity e,
      LiveSheetSection section,
      {LiveSheetFact? fact, String? key, String initial = ''}) async {
    final facts = e.sections[section]!;
    final result = await _askText(
      context,
      title: key ?? section.title,
      label: switch (section) {
        LiveSheetSection.relations => 'Nama: hubungan dan keadaannya',
        LiveSheetSection.profile when key == null => 'Judul: isi',
        _ => 'Isi',
      },
      initial: fact == null
          ? initial
          : key == null
              ? fact.text
              : _split(fact.text).$2,
      locked: fact?.locked ?? false,
      canLock: true,
      canDelete: fact != null,
      action: 'Simpan',
    );
    if (result == null) return;
    if (result.text.isEmpty) {
      facts.remove(fact);
    } else {
      final text = key == null ? result.text : '$key: ${result.text}';
      if (fact == null) {
        facts.add(LiveSheetFact(text: text, locked: result.locked));
      } else {
        fact
          ..text = text
          ..locked = result.locked;
      }
    }
    store.touchChat(chat);
  }

  // ─── tampilan ─────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final chat = _chat(store);
    if (chat == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Progres')),
        body: const Center(child: Text('Chat tidak ditemukan.')),
      );
    }
    final active =
        chat.liveSheetEnabled ? lsheet.activeLiveSheetSnapshot(chat) : null;
    final entities = active?.entities ?? const <LiveSheetEntity>[];
    final entity =
        entities.where((e) => e.name == _selected).firstOrNull ??
            entities
                .where((e) => e.kind == LiveSheetEntityKind.char)
                .firstOrNull ??
            entities.firstOrNull;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Progres'),
        actions: [
          if (active != null)
            _busy
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : IconButton(
                    icon: const Icon(LucideIcons.refreshCw),
                    tooltip: 'Perbarui dari cerita',
                    onPressed: () => _update(store, chat),
                  ),
          PopupMenuButton<VoidCallback>(
            icon: const Icon(LucideIcons.ellipsisVertical),
            tooltip: 'Opsi',
            onSelected: (f) => f(),
            itemBuilder: (_) => [
              if (active != null) ...[
                PopupMenuItem(
                  value: () => unawaited(_addNpc(store, chat, active)),
                  child: const Text('Tambah tokoh'),
                ),
                if (entity != null && !_busy) ...[
                  PopupMenuItem(
                    value: () => unawaited(_refill(store, chat, entity)),
                    child: Text('Isi ulang ${entity.name}'),
                  ),
                  PopupMenuItem(
                    value: () =>
                        unawaited(_remove(store, chat, active, entity)),
                    child: Text('Hapus ${entity.name}'),
                  ),
                ],
                PopupMenuItem(
                  value: () => _setEnabled(store, chat, false),
                  child: const Text('Matikan di chat ini'),
                ),
              ],
              PopupMenuItem(
                value: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => const LiveSheetSettingsScreen())),
                child: const Text('Pengaturan'),
              ),
            ],
          ),
        ],
      ),
      body: active == null
          ? EmptyState(
              icon: LucideIcons.chartNoAxesColumnIncreasing,
              title: 'Progres belum aktif',
              subtitle:
                  'Catat umur, pekerjaan, hubungan, rencana, dan perubahan lain '
                  'tiap tokoh, supaya cerita tetap nyambung.',
              ctaLabel: 'Aktifkan',
              onCta: () => _setEnabled(store, chat, true),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
              children: [
                if (entities.length > 1)
                  _EntityPicker(
                    entities: entities,
                    selected: entity,
                    avatarOf: (e) => _avatar(store, chat, e),
                    onSelect: (e) => setState(() => _selected = e.name),
                  ),
                if (entity != null) ..._entityView(store, chat, entity),
              ],
            ),
    );
  }

  List<Widget> _entityView(AppStore store, Chat chat, LiveSheetEntity e) {
    final profile = e.sections[LiveSheetSection.profile]!;
    final byKey = {for (final f in profile) _split(f.text).$1.toLowerCase(): f};
    final fromCard =
        lsheet.profileFromCard(_cardText(store, chat, e) ?? '');
    final extra = [
      for (final f in profile)
        if (!kProfileKeys
            .any((k) => k.toLowerCase() == _split(f.text).$1.toLowerCase()))
          f,
    ];
    final history = lsheet.progressHistory(chat, e.name);
    return [
      _Panel(
        icon: _sectionIcon(LiveSheetSection.profile),
        title: LiveSheetSection.profile.title,
        onAdd: () => _edit(store, chat, e, LiveSheetSection.profile),
        child: LayoutBuilder(
          builder: (_, box) {
            final width = (box.maxWidth - 8) / 2;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final k in kProfileKeys)
                  _ProfileTile(
                    width: width,
                    label: k,
                    fact: byKey[k.toLowerCase()],
                    fallback: fromCard[k],
                    onTap: () => _edit(store, chat, e, LiveSheetSection.profile,
                        key: k,
                        fact: byKey[k.toLowerCase()],
                        initial: fromCard[k] ?? ''),
                  ),
                for (final f in extra)
                  _ProfileTile(
                    width: width,
                    label: _split(f.text).$1,
                    fact: f,
                    onTap: () => _edit(
                        store, chat, e, LiveSheetSection.profile, fact: f),
                  ),
              ],
            );
          },
        ),
      ),
      for (final s in _sectionOrder)
        _Panel(
          icon: _sectionIcon(s),
          title: s.title,
          onAdd: () => _edit(store, chat, e, s),
          child: e.sections[s]!.isEmpty
              ? null
              : Column(
                  children: [
                    for (final f in e.sections[s]!)
                      _FactRow(
                        fact: f,
                        keyed: s.keyed,
                        onTap: () => _edit(store, chat, e, s, fact: f),
                      ),
                  ],
                ),
        ),
      if (history.isNotEmpty)
        _Panel(
          icon: LucideIcons.history,
          title: 'Perjalanan',
          child: Column(
            children: [
              for (final h in history.take(30))
                _HistoryRow(
                    change: h, when: storyTimeIn(chat, h.messageIndex)),
            ],
          ),
        ),
    ];
  }
}

class _EntityPicker extends StatelessWidget {
  const _EntityPicker(
      {required this.entities,
      required this.selected,
      required this.avatarOf,
      required this.onSelect});
  final List<LiveSheetEntity> entities;
  final LiveSheetEntity? selected;
  final String? Function(LiveSheetEntity) avatarOf;
  final ValueChanged<LiveSheetEntity> onSelect;

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          children: [
            for (final e in entities)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: ChoiceChip(
                  showCheckmark: false,
                  avatar: AvatarBubble(
                      dataUrl: avatarOf(e), fallback: e.name, radius: 12),
                  label: Text(switch (e.kind) {
                    LiveSheetEntityKind.user when e.name == 'You' => 'Kamu',
                    LiveSheetEntityKind.user => '${e.name} (kamu)',
                    _ => e.name,
                  }),
                  selected: identical(e, selected),
                  onSelected: (_) => onSelect(e),
                ),
              ),
          ],
        ),
      );
}

/// Kartu satu bagian; [child] null = belum ada isi, hanya judul dan tombol.
class _Panel extends StatelessWidget {
  const _Panel(
      {required this.icon, required this.title, this.onAdd, this.child});
  final IconData icon;
  final String title;
  final VoidCallback? onAdd;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(top: 8),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                height: 44,
                child: Row(
                  children: [
                    Icon(icon,
                        size: 18,
                        color: child == null
                            ? EmberColors.textMid
                            : EmberColors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(title,
                          style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: child == null
                                  ? EmberColors.textMid
                                  : EmberColors.textHigh)),
                    ),
                    if (onAdd != null)
                      IconButton(
                        icon: Icon(LucideIcons.plus,
                            size: 18, color: EmberColors.textMid),
                        tooltip: 'Tambah $title',
                        onPressed: onAdd,
                      ),
                  ],
                ),
              ),
              if (child != null)
                Padding(
                  padding: const EdgeInsets.only(right: 8, bottom: 10),
                  child: child,
                ),
            ],
          ),
        ),
      );
}

class _ProfileTile extends StatelessWidget {
  const _ProfileTile(
      {required this.width,
      required this.label,
      required this.onTap,
      this.fact,
      this.fallback});
  final double width;
  final String label;
  final LiveSheetFact? fact;
  final String? fallback;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final value = fact == null ? fallback : _split(fact!.text).$2;
    return SizedBox(
      width: width,
      child: Material(
        color: EmberColors.bgElevated,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(_profileIcons[label.toLowerCase()] ?? LucideIcons.tag,
                        size: 14, color: EmberColors.textMid),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              fontSize: 12, color: EmberColors.textMid)),
                    ),
                    if (fact?.locked ?? false)
                      Icon(LucideIcons.lock,
                          size: 12, color: EmberColors.primary),
                  ],
                ),
                const SizedBox(height: 4),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  layoutBuilder: (now, before) => Stack(
                      alignment: Alignment.centerLeft,
                      children: [...before, ?now]),
                  child: Text(
                    value ?? '–',
                    key: ValueKey(value),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        // Nilai dari kartu, belum dicatat oleh cerita.
                        color: fact == null
                            ? EmberColors.textMid
                            : EmberColors.textHigh),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FactRow extends StatelessWidget {
  const _FactRow(
      {required this.fact, required this.keyed, required this.onTap});
  final LiveSheetFact fact;
  final bool keyed;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (key, value) = keyed ? _split(fact.text) : ('', fact.text);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Expanded(
              child: Text.rich(
                TextSpan(children: [
                  if (key.isNotEmpty)
                    TextSpan(
                        text: '$key  ',
                        style: const TextStyle(fontWeight: FontWeight.w600)),
                  TextSpan(
                      text: value,
                      style: key.isEmpty
                          ? null
                          : TextStyle(color: EmberColors.textMid)),
                ]),
                style: const TextStyle(fontSize: 14, height: 1.35),
              ),
            ),
            if (fact.locked)
              Icon(LucideIcons.lock, size: 14, color: EmberColors.primary),
          ],
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.change, required this.when});
  final lsheet.ProgressChange change;
  final String? when;

  @override
  Widget build(BuildContext context) {
    final (:messageIndex, :section, :before, :after) = change;
    final mid = TextStyle(color: EmberColors.textMid);
    final (key, now) = section.keyed ? _split(after ?? before!) : ('', '');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2, right: 10),
            child: Icon(_sectionIcon(section),
                size: 14,
                color: after == null
                    ? EmberColors.textDim
                    : EmberColors.primary),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(children: [
                    TextSpan(
                        text: '${key.isEmpty ? section.title : key}: ',
                        style: mid),
                    if (before != null)
                      TextSpan(
                          text: section.keyed ? _split(before).$2 : before,
                          style: mid.copyWith(
                              decoration: TextDecoration.lineThrough)),
                    if (before != null && after != null)
                      const TextSpan(text: '  →  '),
                    if (after != null)
                      TextSpan(text: section.keyed ? now : after),
                  ]),
                  style: const TextStyle(fontSize: 13, height: 1.35),
                ),
                Text(when ?? 'Pesan ke-${messageIndex + 1}',
                    style:
                        TextStyle(fontSize: 11, color: EmberColors.textDim)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

typedef _TextResult = ({String text, bool locked});

/// Lembar isian satu baris. Teks kosong berarti hapus.
Future<_TextResult?> _askText(
  BuildContext context, {
  required String title,
  required String label,
  required String action,
  String initial = '',
  bool locked = false,
  bool canLock = false,
  bool canDelete = false,
}) =>
    showModalBottomSheet<_TextResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: EmberColors.bgPanel,
      builder: (_) => _TextSheet(
          title: title,
          label: label,
          action: action,
          initial: initial,
          locked: locked,
          canLock: canLock,
          canDelete: canDelete),
    );

class _TextSheet extends StatefulWidget {
  const _TextSheet(
      {required this.title,
      required this.label,
      required this.action,
      required this.initial,
      required this.locked,
      required this.canLock,
      required this.canDelete});
  final String title, label, action, initial;
  final bool locked, canLock, canDelete;

  @override
  State<_TextSheet> createState() => _TextSheetState();
}

class _TextSheetState extends State<_TextSheet> {
  late final _text = TextEditingController(text: widget.initial);
  late bool _locked = widget.locked;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _close(String text) =>
      Navigator.pop(context, (text: text.trim(), locked: _locked));

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
              20, 20, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(widget.title,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w600)),
              const SizedBox(height: 14),
              TextField(
                controller: _text,
                autofocus: true,
                minLines: 1,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(labelText: widget.label),
                onSubmitted: _close,
              ),
              if (widget.canLock)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Kunci'),
                  subtitle: const Text('AI tidak boleh mengubahnya.'),
                  value: _locked,
                  onChanged: (v) => setState(() => _locked = v),
                ),
              const SizedBox(height: 8),
              Row(
                children: [
                  if (widget.canDelete)
                    TextButton(
                      onPressed: () => _close(''),
                      style: TextButton.styleFrom(
                          foregroundColor: EmberColors.danger),
                      child: const Text('Hapus'),
                    ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () => _close(_text.text),
                    child: Text(widget.action),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
}
