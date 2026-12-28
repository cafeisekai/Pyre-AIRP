// Pembaruan aplikasi: cek, unduh, pasang. Alurnya di services/update_check.dart.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../services/secure_keys.dart';
import '../services/update_check.dart';
import '../theme.dart';

class UpdateScreen extends StatefulWidget {
  const UpdateScreen({super.key, this.update});
  final AppUpdate? update;

  @override
  State<UpdateScreen> createState() => _UpdateScreenState();
}

class _UpdateScreenState extends State<UpdateScreen> {
  late final _u = widget.update ?? AppUpdate.instance;
  final _token = TextEditingController();
  String _version = '';

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final token = await SecureKeys.read(kUpdateTokenSlot);
    if (!mounted) return;
    _token.text = token;
    try {
      final p = await PackageInfo.fromPlatform();
      if (mounted) setState(() => _version = '${p.version} (${p.buildNumber})');
    } catch (_) {/* nomor versi hanya hiasan */}
  }

  @override
  void dispose() {
    _token.dispose();
    super.dispose();
  }

  Future<void> _saveAndCheck() async {
    FocusScope.of(context).unfocus();
    final ok = await SecureKeys.tryWrite(kUpdateTokenSlot, _token.text.trim());
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Token gagal disimpan.')));
    }
    await _u.check();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Pembaruan aplikasi')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
          children: [
            ListenableBuilder(listenable: _u, builder: (_, _) => _status()),
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _token,
                      obscureText: true,
                      autocorrect: false,
                      enableSuggestions: false,
                      decoration:
                          const InputDecoration(labelText: 'Token GitHub'),
                      onSubmitted: (_) => _saveAndCheck(),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'Perlu selama repo privat. Buat di GitHub: Settings > '
                      'Developer settings > Fine-grained tokens, pilih repo '
                      'Pyre-AIRP, izin Contents: Read-only. Disimpan terenkripsi '
                      'di HP ini dan tidak ikut cadangan.',
                      style: TextStyle(
                          fontSize: 12, height: 1.4, color: EmberColors.textMid),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      );

  Widget _status() {
    final info = _u.info;
    final (icon, title) = switch (_u.stage) {
      UpdateStage.idle => (LucideIcons.package, 'Pyre AIRP'),
      UpdateStage.checking => (LucideIcons.package, 'Memeriksa…'),
      UpdateStage.latest => (LucideIcons.packageCheck, 'Sudah versi terbaru'),
      UpdateStage.available => (
          LucideIcons.packageOpen,
          'Versi ${info!.latestVersion} tersedia'
        ),
      UpdateStage.downloading => (
          LucideIcons.download,
          'Mengunduh ${(_u.progress * 100).round()}%'
        ),
      UpdateStage.ready => (
          LucideIcons.packageCheck,
          'Versi ${info!.latestVersion} siap dipasang'
        ),
    };
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Icon(icon, size: 40, color: EmberColors.primary),
            const SizedBox(height: 12),
            Text(title,
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            if (_version.isNotEmpty)
              Text('Terpasang: $_version',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: EmberColors.textMid)),
            if (_u.error != null) ...[
              const SizedBox(height: 12),
              Text(_u.error!,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13, color: EmberColors.danger)),
            ],
            if (info != null && info.notes.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(info.notes,
                  maxLines: 12,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 13, height: 1.4)),
            ],
            const SizedBox(height: 16),
            if (_u.stage == UpdateStage.downloading) ...[
              LinearProgressIndicator(
                  value: _u.progress == 0 ? null : _u.progress),
              const SizedBox(height: 8),
              TextButton(onPressed: _u.cancel, child: const Text('Jeda')),
            ] else if (_u.stage == UpdateStage.ready) ...[
              FilledButton(onPressed: _u.install, child: const Text('Pasang')),
              const SizedBox(height: 8),
              Text(
                'Android bisa menawarkan pemindaian Play Protect. Berkas unduhan '
                'dihapus setelah versi baru berjalan.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: EmberColors.textMid),
              ),
            ] else if (_u.stage == UpdateStage.available)
              FilledButton(
                onPressed: _u.download,
                child: Text(info!.size == 0
                    ? 'Unduh'
                    : 'Unduh (${(info.size / 1048576).round()} MB)'),
              )
            else
              FilledButton(
                onPressed:
                    _u.stage == UpdateStage.checking ? null : _saveAndCheck,
                child: const Text('Periksa pembaruan'),
              ),
          ],
        ),
      ),
    );
  }
}
