// About Pyre — full screen, merged with Privacy.
//
// A single full screen reachable from More → About Pyre that folds
// together:
//
//   1. Hero — what Pyre is (BYOK, on-device, RP-friendly).
//   2. Privacy — a short static statement: Pyre collects nothing.
//      No analytics, no telemetry, no crash reports leave the device.
//   3. Legal & support — links to the hosted Privacy Policy, ToS,
//      help/support email.
//   4. Version footer.

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/stability_mode.dart';
import '../theme.dart';

// Mirrors more_screen.dart placeholders. When these get real hosted
// URLs, both surfaces must be updated together.
//
// TODO(before-first-release): host these. See more_screen.dart for
// the same TODO with hosting options.
const _privacyPolicyUrl = 'https://pyrechat.app/legal/privacy-policy/';
const _termsOfServiceUrl = 'https://pyrechat.app/legal/terms-of-use/';
const _supportUrl = 'https://pyrechat.app/help/faq/';
const _koFiUrl = 'https://ko-fi.com/pyredevs';

class AboutPyreScreen extends StatefulWidget {
  const AboutPyreScreen({super.key});

  @override
  State<AboutPyreScreen> createState() => _AboutPyreScreenState();
}

class _AboutPyreScreenState extends State<AboutPyreScreen> {
  // Windows-only "Stability mode" toggle state. Reflects the real on-disk
  // marker file (StabilityMode.isEnabled), not a cached value.
  bool _stabilityOn = false;

  // Version shown in the footer. Read at runtime from PackageInfo (same source
  // update_check.dart uses) so it always matches pubspec.yaml and can never
  // drift like a hard-coded string. Empty until the async load completes.
  String _version = '';

  @override
  void initState() {
    super.initState();
    if (StabilityMode.supported) {
      _stabilityOn = StabilityMode.isEnabled();
    }
    PackageInfo.fromPlatform().then((info) {
      if (!mounted) return;
      setState(() => _version = info.version);
    }).catchError((_) {
      // Leave _version empty → footer shows a bare "Pyre" rather than a wrong
      // number. Non-fatal.
    });
  }

  Future<void> _setStability(bool value) async {
    await StabilityMode.setEnabled(value);
    if (!mounted) return;
    // Re-read actual state so the switch never lies if the write failed.
    setState(() => _stabilityOn = StabilityMode.isEnabled());
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          _stabilityOn
              ? 'Mode stabilitas akan berlaku saat Pyre dimulai ulang.'
              : 'Mode stabilitas dimatikan — mulai ulang Pyre untuk kembali normal.',
        ),
      ),
    );
  }

  Future<void> _open(String url) async {
    try {
      await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak bisa membuka tautan.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Tentang aplikasi')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
        children: [
          // -------- Hero --------
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: EmberColors.primary.withValues(alpha: 0.18),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(
                          LucideIcons.flame,
                          color: EmberColors.primary,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        'Pyre',
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Frontend roleplay yang kuat dan privat.',
                    style: TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 14),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'BYOK: bawa kunci API sendiri. Semua karakter, chat, preset, dan lorebook tersimpan di perangkat ini. Pyre terhubung langsung ke penyedia AI yang kamu atur — tidak ada server Pyre di antaranya.',
                    style: TextStyle(
                      color: EmberColors.textMid,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Mengimpor kartu, preset, dan lorebook SillyTavern v1/v2. Menjelajah botbooru.com di dalam aplikasi.',
                    style: TextStyle(
                      color: EmberColors.textMid,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          // -------- Privacy --------
          Padding(
            padding: EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Text(
              'Privasi',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: EmberColors.textDim,
                letterSpacing: 0.4,
              ),
            ),
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Pyre tidak mengumpulkan apa pun',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Tanpa analitik, tanpa telemetri, tanpa laporan crash — tidak ada yang keluar dari perangkatmu. Tidak ada server Pyre dan tidak ada akun.',
                    style: TextStyle(
                      color: EmberColors.textMid,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Karakter, chat, dan kuncimu hanya ada di perangkatmu — dan, bila kamu mengaktifkannya, disinkronkan langsung ke perangkat lain lewat jaringanmu sendiri.',
                    style: TextStyle(
                      color: EmberColors.textMid,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),

          // -------- Legal & support --------
          const SizedBox(height: 20),
          Padding(
            padding: EdgeInsets.fromLTRB(4, 4, 4, 8),
            child: Text(
              'Hukum & dukungan',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: EmberColors.textDim,
                letterSpacing: 0.4,
              ),
            ),
          ),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(LucideIcons.coffee,
                      color: EmberColors.primary),
                  title: const Text('Dukung Pyre'),
                  subtitle: Text(
                    'Gratis, tentu saja. Lempar secangkir kopi ke api unggun kalau mau.',
                    style: TextStyle(
                        color: EmberColors.textMid, fontSize: 12),
                  ),
                  trailing: Icon(LucideIcons.externalLink,
                      size: 18, color: EmberColors.textDim),
                  onTap: () => _open(_koFiUrl),
                ),
                Divider(
                    color: EmberColors.stroke, height: 1, indent: 16),
                ListTile(
                  leading: Icon(LucideIcons.shield,
                      color: EmberColors.primary),
                  title: const Text('Kebijakan Privasi'),
                  trailing: Icon(LucideIcons.externalLink,
                      size: 18, color: EmberColors.textDim),
                  onTap: () => _open(_privacyPolicyUrl),
                ),
                Divider(
                    color: EmberColors.stroke, height: 1, indent: 16),
                ListTile(
                  leading: Icon(LucideIcons.fileText,
                      color: EmberColors.primary),
                  title: const Text('Ketentuan Penggunaan'),
                  trailing: Icon(LucideIcons.externalLink,
                      size: 18, color: EmberColors.textDim),
                  onTap: () => _open(_termsOfServiceUrl),
                ),
                Divider(
                    color: EmberColors.stroke, height: 1, indent: 16),
                ListTile(
                  leading: Icon(LucideIcons.circleQuestionMark,
                      color: EmberColors.primary),
                  title: const Text('Bantuan & dukungan'),
                  trailing: Icon(LucideIcons.externalLink,
                      size: 18, color: EmberColors.textDim),
                  onTap: () => _open(_supportUrl),
                ),
              ],
            ),
          ),

          // -------- Troubleshooting (Windows-only) --------
          // Stability mode: an opt-in escape hatch for the rare
          // flutter_windows.dll access-violation seen when the NVIDIA GeForce
          // overlay (which hooks the DXGI present chain) is active. It steers
          // the engine onto MSAA accessibility + the low-power GPU on the next
          // launch. Default off — only flip it if Pyre crashes during heavy
          // window interaction.
          if (StabilityMode.supported) ...[
            const SizedBox(height: 20),
            Padding(
              padding: EdgeInsets.fromLTRB(4, 4, 4, 8),
              child: Text(
                'Pemecahan masalah',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: EmberColors.textDim,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SwitchListTile(
                      value: _stabilityOn,
                      onChanged: _setStability,
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 12),
                      title: const Text('Mode stabilitas'),
                      subtitle: Text(
                        'Untuk crash langka saat pemakaian berat di beberapa perangkat NVIDIA (sering saat overlay GeForce aktif). Memakai jalur grafis + aksesibilitas yang lebih aman. Berlaku setelah Pyre dimulai ulang.',
                        style: TextStyle(
                            color: EmberColors.textMid,
                            fontSize: 12,
                            height: 1.4),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(16, 2, 16, 6),
                      child: Text(
                        'Tips: jika crash berlanjut, mematikan overlay in-game NVIDIA untuk Pyre adalah solusi paling andal.',
                        style: TextStyle(
                            color: EmberColors.textDim,
                            fontSize: 11,
                            height: 1.4),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 20),
          Center(
            child: Text(
              _version.isEmpty ? 'Pyre' : 'Pyre $_version',
              style: TextStyle(color: EmberColors.textDim, fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}
