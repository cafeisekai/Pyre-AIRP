// Wave CY.18: full-screen long-term memory inspector & control.
//
// Replaces the cramped bottom-sheet from earlier waves. Each chat's
// memory is now a CHAIN of branch-aware [MemoryCheckpoint]s instead of
// a single overwriteable string, so the screen renders one card per
// checkpoint with per-checkpoint Retry / Delete actions plus a global
// "Summarise now" button at the bottom.
//
// The screen filters checkpoints to only those VALID for the current
// branch — orphaned checkpoints from other branches (the user navigated
// back via the chat-tree to a divergence point) are hidden but stay on
// disk, so re-visiting the original branch restores its full memory.

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../models/models.dart';
import '../services/memory.dart' as ltm;
import '../state/app_store.dart';
import '../theme.dart';
import '../widgets/empty_state.dart';

class MemoryScreen extends StatefulWidget {
  final String chatId;
  const MemoryScreen({super.key, required this.chatId});

  @override
  State<MemoryScreen> createState() => _MemoryScreenState();
}

class _MemoryScreenState extends State<MemoryScreen> {
  bool _summarising = false;
  final Set<String> _retrying = <String>{};

  /// Wave CY.18.24: single in-flight lock shared by Summarise-now AND
  /// per-checkpoint Retry. Spam-clicking both used to fire two parallel
  /// LLM calls that raced applyCheckpoint/replaceCheckpoint and
  /// produced duplicate anchors. `_summarising` and `_retrying` are
  /// kept separately for the per-button spinner UI, but no mutation
  /// proceeds while ANY of them is in flight.
  bool get _anyMemoryWorkInFlight =>
      _summarising || _retrying.isNotEmpty;

  Chat? _liveChat(AppStore store) {
    for (final c in store.chats) {
      if (c.id == widget.chatId) return c;
    }
    return null;
  }

  Future<void> _runManualSummarise() async {
    if (_anyMemoryWorkInFlight) {
      _toast('Operasi memori lain sedang berjalan — tunggu sampai selesai sebelum memulai yang lain.');
      return;
    }
    final store = context.read<AppStore>();
    final chat = _liveChat(store);
    if (chat == null) return;
    // Codex review 2026-07-15: honour the per-chat preferred provider — the
    // manual "Summarise now" used the GLOBAL one while auto-summarise (chat
    // screen) already used the chat's, silently sending this chat's history
    // to a different backend.
    final provider = store.chatPrimaryProvider(chat);
    if (provider == null) {
      _toast('Tidak ada penyedia API aktif — atur satu di Lainnya → API.');
      return;
    }
    setState(() => _summarising = true);
    final ckpt = await ltm.generateCheckpoint(
      chat: chat,
      provider: ltm.resolveMemoryProvider(
          chatProvider: provider,
          providers: store.providers,
          memorySettings: store.memorySettings,
        ),
      settings: store.modelSettings,
      memorySettings: store.memorySettings,
    );
    if (!mounted) return;
    setState(() => _summarising = false);
    if (ckpt == null) {
      // C1: distinguish "lock held by auto-summarise from chat screen" from a
      // genuine LLM error.  isCheckpointInFlight is still true when the auto
      // path is the lock holder and our call returned immediately.
      if (ltm.isCheckpointInFlight(chat.id)) {
        _toast('Checkpoint sedang dibuat — tunggu sampai selesai, lalu coba lagi.');
      } else {
        _toast('Tidak bisa meringkas — error penyedia atau chat terlalu pendek.');
      }
      return;
    }
    // Wave CY.18.24: respect memoryEnabled flipped to false
    // mid-flight. The toggle could happen while the LLM call was
    // running; persisting an unwanted checkpoint anyway is wasted
    // work that the user explicitly opted out of.
    if (!chat.memoryEnabled) {
      _toast('Memori dinonaktifkan saat meringkas — checkpoint dibuang.');
      return;
    }
    ltm.applyCheckpoint(chat, ckpt);
    store.touchChat(chat); // F1: checkpoint add syncs
    setState(() {});
  }

  Future<bool> _retryCheckpoint(MemoryCheckpoint target) async {
    if (_anyMemoryWorkInFlight) {
      _toast('Operasi memori lain sedang berjalan — tunggu sampai selesai sebelum memulai yang lain.');
      return false;
    }
    final store = context.read<AppStore>();
    final chat = _liveChat(store);
    if (chat == null) return false;
    // Codex review 2026-07-15: per-chat provider (same as _runManualSummarise).
    final provider = store.chatPrimaryProvider(chat);
    if (provider == null) {
      _toast('Tidak ada penyedia API aktif — atur satu di Lainnya → API.');
      return false;
    }
    // Wave CY.18.24: clarify the failure mode when the checkpoint is
    // not on the current branch anymore (regenerate refuses to act
    // on stale data). Pre-Wave the user saw "provider error" which
    // pointed them at the API.
    final stillValid = ltm
        .findValidCheckpoints(chat)
        .any((c) => c.id == target.id);
    if (!stillValid) {
      _toast('Checkpoint ini tidak ada di cabang saat ini — kembali ke cabang tempat ia berasal lewat pohon chat, atau hapus dari sini.');
      return false;
    }
    setState(() => _retrying.add(target.id));
    final replacement = await ltm.regenerateCheckpoint(
      chat: chat,
      target: target,
      provider: ltm.resolveMemoryProvider(
          chatProvider: provider,
          providers: store.providers,
          memorySettings: store.memorySettings,
        ),
      settings: store.modelSettings,
      memorySettings: store.memorySettings,
    );
    if (!mounted) return false;
    setState(() => _retrying.remove(target.id));
    if (replacement == null) {
      // C1: distinguish "lock held by auto-summarise from chat screen" from
      // a genuine LLM error (same pattern as _runManualSummarise).
      if (ltm.isCheckpointInFlight(chat.id)) {
        _toast('Checkpoint sedang dibuat — tunggu sampai selesai, lalu coba lagi.');
      } else {
        _toast('Tidak bisa membuat ulang — error penyedia.');
      }
      return false;
    }
    ltm.replaceCheckpoint(chat, replacement);
    store.touchChat(chat); // F1: checkpoint retry syncs
    setState(() {});
    return true;
  }

  /// Wave CY.18.3: open a roomy editor dialog for [target]'s summary
  /// text so the user can fix small mistakes (typos, a misplaced
  /// comma, a missing detail) without burning a full regeneration.
  /// Preserves id / anchor / pathHash so chain validity is unchanged.
  Future<bool> _editCheckpoint(MemoryCheckpoint target) async {
    // C3: guard destructive/edit ops against an in-flight summarise or retry.
    // A retry in flight + an edit on the same checkpoint → replaceCheckpoint
    // would later overwrite the user's manual edit with the LLM result.
    if (_anyMemoryWorkInFlight) {
      _toast('Operasi memori lain sedang berjalan — tunggu sampai selesai sebelum mengubah.');
      return false;
    }
    final store = context.read<AppStore>();
    final chat = _liveChat(store);
    if (chat == null) return false;
    final ctl = TextEditingController(text: target.summary);
    final result = await showDialog<String?>(
      context: context,
      builder: (d) {
        return Dialog(
          backgroundColor: EmberColors.bgPanel,
          insetPadding: const EdgeInsets.symmetric(
              horizontal: 16, vertical: 32),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(d).size.height * 0.85,
              maxWidth: 720,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Icon(LucideIcons.pencil,
                          size: 18, color: EmberColors.primary),
                      SizedBox(width: 8),
                      Text(
                        'Ubah checkpoint',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Perbaiki salah ketik atau kekeliruan kecil tanpa membuat ulang. Jangkar dan validitas cabang tetap sama.',
                    style: TextStyle(
                        color: EmberColors.textMid,
                        fontSize: 12,
                        height: 1.35),
                  ),
                  const SizedBox(height: 14),
                  Expanded(
                    child: TextField(
                      controller: ctl,
                      autofocus: true,
                      maxLines: null,
                      expands: true,
                      keyboardType: TextInputType.multiline,
                      textAlignVertical: TextAlignVertical.top,
                      style: const TextStyle(fontSize: 13, height: 1.45),
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        alignLabelWithHint: true,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Spacer(),
                      TextButton(
                        onPressed: () => Navigator.pop(d),
                        child: const Text('Batal'),
                      ),
                      SizedBox(width: 8),
                      ElevatedButton(
                        onPressed: () => Navigator.pop(d, ctl.text),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: EmberColors.primary,
                          foregroundColor: EmberColors.onPrimary,
                        ),
                        child: const Text('Simpan'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
    ctl.dispose();
    if (!mounted || result == null) return false;
    final trimmed = result.trim();
    if (trimmed.isEmpty) {
      _toast('Checkpoint tidak boleh kosong — pakai Hapus jika ingin membuangnya.');
      return false;
    }
    if (trimmed == target.summary.trim()) return false; // no-op
    ltm.replaceCheckpoint(
      chat,
      MemoryCheckpoint(
        id: target.id,
        summary: trimmed,
        anchorMessageIdx: target.anchorMessageIdx,
        pathHash: target.pathHash,
        // 2026-07-13: carry the content fingerprint too — dropping it (the
        // pre-fix behaviour) silently downgraded an edited checkpoint to
        // "always content-valid" (the '' back-compat path), losing the
        // round-12/14 stale-context protection.
        contentHash: target.contentHash,
        createdAt: target.createdAt,
      ),
    );
    store.touchChat(chat); // F1: checkpoint edit syncs
    setState(() {});
    return true;
  }

  /// 2026-07-13 (community request): write a checkpoint BY HAND — no LLM.
  /// The user picks which message it covers up to (default: the latest) and
  /// types the summary. Uses the same hash plumbing as generated checkpoints
  /// (buildManualCheckpoint), so branch/edit validity works identically.
  Future<void> _writeManualCheckpoint() async {
    if (_anyMemoryWorkInFlight) {
      _toast('Operasi memori lain sedang berjalan — tunggu sampai selesai dulu.');
      return;
    }
    final store = context.read<AppStore>();
    final chat = _liveChat(store);
    if (chat == null) return;
    if (chat.messages.isEmpty) {
      _toast('Belum ada pesan — checkpoint butuh pesan untuk dijadikan jangkar.');
      return;
    }
    final ctl = TextEditingController();
    var anchor = chat.messages.length - 1;
    final result = await showDialog<String?>(
      context: context,
      builder: (d) {
        return Dialog(
          backgroundColor: EmberColors.bgPanel,
          insetPadding:
              const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(d).size.height * 0.85,
              maxWidth: 720,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
              child: StatefulBuilder(
                builder: (d2, setLocal) {
                  // Preview of the anchor message so "up to message N" is a
                  // real thing on screen, not an abstract number.
                  final m = chat.messages[anchor];
                  final preview = m.text.replaceAll('\n', ' ');
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Icon(LucideIcons.squarePen,
                              size: 20, color: EmberColors.primary),
                          const SizedBox(width: 8),
                          const Text(
                            'Tulis checkpoint',
                            style: TextStyle(
                                fontSize: 16, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Ringkasanmu sendiri, tanpa AI. Mencakup cerita sampai pesan yang kamu pilih di bawah.',
                        style: TextStyle(
                            color: EmberColors.textMid,
                            fontSize: 12,
                            height: 1.35),
                      ),
                      const SizedBox(height: 14),
                      Expanded(
                        child: TextField(
                          controller: ctl,
                          autofocus: true,
                          maxLines: null,
                          expands: true,
                          keyboardType: TextInputType.multiline,
                          textAlignVertical: TextAlignVertical.top,
                          style: const TextStyle(fontSize: 13, height: 1.45),
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            hintText:
                                'Apa yang terjadi sejauh ini, dengan kata-katamu…',
                            alignLabelWithHint: true,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Mencakup sampai pesan ${anchor + 1} dari ${chat.messages.length}',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600),
                      ),
                      Text(
                        preview.length > 80
                            ? '${preview.substring(0, 80)}…'
                            : preview,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: EmberColors.textMid, fontSize: 11),
                      ),
                      Slider(
                        value: anchor.toDouble(),
                        min: 0,
                        max: (chat.messages.length - 1).toDouble(),
                        divisions: chat.messages.length > 1
                            ? chat.messages.length - 1
                            : null,
                        activeColor: EmberColors.primary,
                        onChanged: chat.messages.length > 1
                            ? (v) => setLocal(() => anchor = v.round())
                            : null,
                      ),
                      Row(
                        children: [
                          const Spacer(),
                          TextButton(
                            onPressed: () => Navigator.pop(d),
                            child: const Text('Batal'),
                          ),
                          SizedBox(width: 8),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(d, ctl.text),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: EmberColors.primary,
                              foregroundColor: EmberColors.onPrimary,
                            ),
                            child: const Text('Simpan'),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        );
      },
    );
    ctl.dispose();
    if (!mounted || result == null) return;
    if (result.trim().isEmpty) {
      _toast('Checkpoint tidak boleh kosong.');
      return;
    }
    // One checkpoint per anchor — a second one would ALSO feed the recap and
    // double-cover the same span. Edit the existing one instead.
    final clash = ltm
        .findValidCheckpoints(chat)
        .any((c) => c.anchorMessageIdx == anchor);
    if (clash) {
      _toast('Sudah ada checkpoint di pesan itu — ubah atau hapus saja.');
      return;
    }
    final ckpt = ltm.buildManualCheckpoint(
      chat: chat,
      anchorMessageIdx: anchor,
      summary: result,
    );
    if (ckpt == null) return; // guarded above; belt-and-braces
    ltm.applyCheckpoint(chat, ckpt);
    store.touchChat(chat); // F1: checkpoint add syncs
    setState(() {});
  }

  Future<bool> _deleteCheckpoint(MemoryCheckpoint target) async {
    // C3: guard against concurrent summarise/retry — a retry in flight + delete
    // of its target → the retry's replaceCheckpoint lands after deletion, silently
    // re-inserting a checkpoint the user just deleted.
    if (_anyMemoryWorkInFlight) {
      _toast('Operasi memori lain sedang berjalan — tunggu sampai selesai sebelum menghapus.');
      return false;
    }
    final store = context.read<AppStore>();
    final chat = _liveChat(store);
    if (chat == null) return false;
    final ok = await showDialog<bool>(
          context: context,
          builder: (d) => AlertDialog(
            backgroundColor: EmberColors.bgPanel,
            title: const Text('Hapus checkpoint?'),
            content: Text(
              'Ringkasan ini akan dihapus dari rantai. Peringkasan otomatis berikutnya akan meringkas ulang rentang yang sama dari awal.',
              style: TextStyle(color: EmberColors.textMid),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(d, false),
                child: const Text('Batal'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(d, true),
                style:
                    TextButton.styleFrom(foregroundColor: EmberColors.danger),
                child: const Text('Hapus'),
              ),
            ],
          ),
        ) ??
        false;
    if (!ok || !mounted) return false;
    ltm.deleteCheckpoint(chat, target.id);
    store.touchChat(chat); // F1: checkpoint delete syncs
    setState(() {});
    return true;
  }

  Future<void> _wipeAll() async {
    // C3: guard against concurrent summarise/retry — wiping while a summarise
    // is in flight means the in-flight checkpoint would be appended to an empty
    // chain after the wipe, defeating the user's intent.
    if (_anyMemoryWorkInFlight) {
      _toast('Operasi memori lain sedang berjalan — tunggu sampai selesai sebelum membersihkan.');
      return;
    }
    final store = context.read<AppStore>();
    final chat = _liveChat(store);
    if (chat == null) return;
    final ok = await showDialog<bool>(
          context: context,
          builder: (d) => AlertDialog(
            backgroundColor: EmberColors.bgPanel,
            title: const Text('Bersihkan semua checkpoint?'),
            content: Text(
              'Setiap checkpoint di setiap cabang chat ini akan dihapus. Model akan kehilangan rekapnya sampai kamu meringkas ulang.',
              style: TextStyle(color: EmberColors.textMid),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(d, false),
                child: const Text('Batal'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(d, true),
                style:
                    TextButton.styleFrom(foregroundColor: EmberColors.danger),
                child: const Text('Bersihkan'),
              ),
            ],
          ),
        ) ??
        false;
    if (!ok || !mounted) return;
    ltm.wipeAllCheckpoints(chat);
    store.touchChat(chat); // F1: wipe-all syncs
    setState(() {});
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(msg)));
  }

  String _anchorLabel(Chat chat, MemoryCheckpoint c) {
    // Wave CY.18.24: guard against an empty message list — `length - 1`
    // is -1 and `clamp(0, -1)` returns -1 → label says "through
    // message 0" which is nonsense. Bail to a neutral phrase.
    if (chat.messages.isEmpty) return 'sebelum pesan apa pun';
    if (c.anchorMessageIdx < 0) return 'sebelum pesan 1';
    final idx = c.anchorMessageIdx.clamp(0, chat.messages.length - 1);
    return 'sampai pesan ${idx + 1}';
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final chat = _liveChat(store);
    if (chat == null) {
      return const Scaffold(
        body: Center(child: Text('Chat tidak ditemukan.')),
      );
    }
    final valid = ltm.findValidCheckpoints(chat);
    final orphanedCount = ltm.countOrphanedCheckpoints(chat);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Checkpoint'),
        actions: [
          if (chat.memoryCheckpoints.isNotEmpty)
            IconButton(
              tooltip: 'Bersihkan semua',
              icon: const Icon(LucideIcons.brushCleaning),
              onPressed: _wipeAll,
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'Checkpoint sadar-cabang — masing-masing meringkas sepotong percakapan dan dimasukkan kembali ke model agar ia ingat melampaui jendela bergulir. Mengulang pesan lama membuat cabang baru, dan checkpoint tetap terikat ke cabang tempat ia dibuat.',
              style: TextStyle(
                color: EmberColors.textMid,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ),
          SwitchListTile(
            title: const Text('Peringkas otomatis'),
            subtitle: Text(
              'Nonaktif = tidak ada checkpoint otomatis dan yang sudah ada tidak dikirim ke model. "Ringkas sekarang" tetap berfungsi.',
              style: TextStyle(
                  color: EmberColors.textMid, fontSize: 11, height: 1.4),
            ),
            value: chat.memoryEnabled,
            activeThumbColor: EmberColors.primary,
            onChanged: (v) {
              chat.memoryEnabled = v;
              store.touchChat(chat); // F1: memoryEnabled toggle syncs
              setState(() {});
            },
          ),
          Divider(color: EmberColors.stroke, height: 1),
          // Wave CY.18.24: surface the cap-N notice when the chain
          // is longer than `kMaxCheckpointsInPrompt`. The runtime
          // injects only the most recent N at chat-time, so older
          // checkpoints stop influencing the model — without UI
          // feedback the user can't tell why narrative continuity
          // appears to start in the middle of the story.
          if (valid.length > ltm.kMaxCheckpointsInPrompt)
            Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.fromLTRB(16, 8, 16, 8),
              color: EmberColors.primary.withValues(alpha: 0.10),
              child: Text(
                'Hanya ${ltm.kMaxCheckpointsInPrompt} checkpoint terbaru yang dikirim ke model tiap giliran — ${valid.length - ltm.kMaxCheckpointsInPrompt} yang lebih lama masih tampil di sini tapi tidak lagi membentuk rekap. Pertimbangkan mengubah atau menghapus yang lama bila cerita sudah melewatinya.',
                style: TextStyle(
                    color: EmberColors.primary,
                    fontSize: 11,
                    height: 1.4),
              ),
            ),
          // #8: persistent orphan notice — ALWAYS visible when checkpoints
          // exist on OTHER branches (their anchor was re-rolled/edited/deleted
          // so they don't apply to the current branch). Shown even when the
          // current branch DOES have valid checkpoints, so the count is never
          // hidden behind a non-empty list. Nothing is lost — navigating back
          // to a branch via the chat tree makes its checkpoints valid again.
          if (orphanedCount > 0)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              color: EmberColors.textMid.withValues(alpha: 0.10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(LucideIcons.split,
                      size: 15, color: EmberColors.textMid),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '$orphanedCount checkpoint ada di cabang lain chat ini dan tidak ditampilkan di sini. Aman di penyimpanan — buka kembali cabang tempat ia dibuat (lewat pohon chat) untuk melihatnya lagi.',
                      style: TextStyle(
                          color: EmberColors.textMid,
                          fontSize: 11,
                          height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: valid.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(24),
                    child: EmptyState(
                      icon: LucideIcons.brain,
                      // The orphan case is carried by the persistent banner
                      // above; keep the empty state to the "how it works"
                      // teaching message so the two never duplicate.
                      title: orphanedCount > 0
                          ? 'Tidak ada checkpoint di cabang ini'
                          : 'Belum ada checkpoint',
                      subtitle: 'Peringkas otomatis menulis checkpoint baru setiap 20-an pesan. Kamu juga bisa mengetuk "Ringkas sekarang" di bawah untuk memaksanya.',
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                    itemCount: valid.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final c = valid[i];
                      final retrying = _retrying.contains(c.id);
                      return _CheckpointCard(
                        index: i + 1,
                        total: valid.length,
                        checkpoint: c,
                        anchorLabel: _anchorLabel(chat, c),
                        retrying: retrying,
                        onOpen: () {
                          Navigator.of(context).push(MaterialPageRoute(
                            builder: (_) => _CheckpointDetailScreen(
                              chatId: widget.chatId,
                              checkpointId: c.id,
                              index: i + 1,
                              total: valid.length,
                              anchorLabel: _anchorLabel(chat, c),
                              onRetry: _retryCheckpoint,
                              onEdit: _editCheckpoint,
                              onDelete: _deleteCheckpoint,
                            ),
                          ));
                        },
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      // C4: gate on _anyMemoryWorkInFlight (not just
                      // _summarising) so the button visibly disables and shows
                      // "Summarising…" while a per-checkpoint Retry runs too.
                      icon: _anyMemoryWorkInFlight
                          ? SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: EmberColors.onPrimary),
                            )
                          : const Icon(LucideIcons.plus, size: 18),
                      label: Text(
                        _anyMemoryWorkInFlight
                            ? 'Meringkas…'
                            : 'Ringkas sekarang',
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: EmberColors.primary,
                        foregroundColor: EmberColors.onPrimary,
                      ),
                      onPressed:
                          _anyMemoryWorkInFlight ? null : _runManualSummarise,
                    ),
                  ),
                  // 2026-07-13 (community request): hand-written checkpoint —
                  // quiet secondary action under the primary one.
                  TextButton.icon(
                    icon: Icon(LucideIcons.squarePen,
                        size: 18, color: EmberColors.textMid),
                    label: Text(
                      'Tulis sendiri',
                      style: TextStyle(
                          color: EmberColors.textMid, fontSize: 13),
                    ),
                    onPressed: _anyMemoryWorkInFlight
                        ? null
                        : _writeManualCheckpoint,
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

/// Wave CY.18.9: compact 4-line preview. Tap opens
/// [_CheckpointDetailScreen] for the full text + retry / edit /
/// delete controls — keeping the list scannable for chats with many
/// checkpoints instead of letting one entry dominate the screen.
class _CheckpointCard extends StatelessWidget {
  final int index;
  final int total;
  final MemoryCheckpoint checkpoint;
  final String anchorLabel;
  final bool retrying;
  final VoidCallback onOpen;

  const _CheckpointCard({
    required this.index,
    required this.total,
    required this.checkpoint,
    required this.anchorLabel,
    required this.retrying,
    required this.onOpen,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: EmberColors.bgElevated,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: onOpen,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: EmberColors.stroke, width: 1),
          ),
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.brain,
                      size: 16, color: EmberColors.primary),
                  const SizedBox(width: 6),
                  Text(
                    'Checkpoint $index dari $total',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600),
                  ),
                  const Spacer(),
                  if (retrying)
                    const SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  else
                    Text(
                      anchorLabel,
                      style: TextStyle(
                          color: EmberColors.textMid, fontSize: 11),
                    ),
                ],
              ),
              SizedBox(height: 8),
              Text(
                checkpoint.summary,
                maxLines: 4,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: EmberColors.textHigh,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              SizedBox(height: 4),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  'Ketuk untuk membaca · ubah · coba lagi',
                  style: TextStyle(
                      color: EmberColors.textDim, fontSize: 10),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Wave CY.18.9: full-screen view of a single checkpoint. Scrollable
/// for long recaps, with the per-checkpoint action bar (Retry / Edit
/// / Delete) at the bottom. Pop returns to the list; mutations
/// happen in-place on the underlying chat (the parent [MemoryScreen]
/// will re-fetch from the store on its next build).
class _CheckpointDetailScreen extends StatefulWidget {
  final String chatId;
  final String checkpointId;
  final int index;
  final int total;
  final String anchorLabel;
  final Future<bool> Function(MemoryCheckpoint) onRetry;
  final Future<bool> Function(MemoryCheckpoint) onEdit;
  final Future<bool> Function(MemoryCheckpoint) onDelete;

  const _CheckpointDetailScreen({
    required this.chatId,
    required this.checkpointId,
    required this.index,
    required this.total,
    required this.anchorLabel,
    required this.onRetry,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  State<_CheckpointDetailScreen> createState() =>
      _CheckpointDetailScreenState();
}

class _CheckpointDetailScreenState extends State<_CheckpointDetailScreen> {
  bool _retrying = false;

  MemoryCheckpoint? _resolve(AppStore store) {
    Chat? chat;
    for (final c in store.chats) {
      if (c.id == widget.chatId) {
        chat = c;
        break;
      }
    }
    if (chat == null) return null;
    for (final c in chat.memoryCheckpoints) {
      if (c.id == widget.checkpointId) return c;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<AppStore>();
    final ckpt = _resolve(store);
    if (ckpt == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Checkpoint')),
        body: const Center(child: Text('Checkpoint sudah tidak ada.')),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text('Checkpoint ${widget.index} dari ${widget.total}'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(
              children: [
                Icon(LucideIcons.brain,
                    size: 14, color: EmberColors.primary),
                SizedBox(width: 6),
                Text(
                  widget.anchorLabel,
                  style: TextStyle(
                      color: EmberColors.textMid, fontSize: 12),
                ),
              ],
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: SelectableText(
                ckpt.summary,
                style: TextStyle(
                  color: EmberColors.textHigh,
                  fontSize: 14,
                  height: 1.5,
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
              child: Row(
                children: [
                  Expanded(
                    child: ElevatedButton.icon(
                      onPressed: _retrying
                          ? null
                          : () async {
                              setState(() => _retrying = true);
                              await widget.onRetry(ckpt);
                              if (mounted) {
                                setState(() => _retrying = false);
                              }
                            },
                      icon: _retrying
                          ? SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: EmberColors.onPrimary),
                            )
                          : const Icon(LucideIcons.refreshCw, size: 16),
                      label: Text(_retrying ? 'Mencoba lagi…' : 'Coba lagi'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: EmberColors.primary,
                        foregroundColor: EmberColors.onPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => widget.onEdit(ckpt),
                      icon: const Icon(LucideIcons.pencil, size: 16),
                      label: const Text('Ubah'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: EmberColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Builder(
                      builder: (btnCtx) => OutlinedButton.icon(
                        onPressed: () async {
                          final removed = await widget.onDelete(ckpt);
                          if (!removed) return;
                          if (!btnCtx.mounted) return;
                          Navigator.of(btnCtx).pop();
                        },
                        icon: const Icon(LucideIcons.trash2, size: 16),
                        label: const Text('Hapus'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: EmberColors.danger,
                        ),
                      ),
                    ),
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
