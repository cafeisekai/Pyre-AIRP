import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../state/app_store.dart';
import '../theme.dart';

/// First-run onboarding. Shown once when the user opens Pyre on a
/// fresh install with no provider configured.
///
/// Wave CY.18.39: collapsed from a 3-step flow (welcome → provider
/// picker → paste key) into a SINGLE welcome screen. The old picker
/// step felt forced and the paste-key step duplicated work that the
/// API Connections screen already handles better. New users now see
/// a single overview of what Pyre is + a "Get started" button that
/// drops them straight into the app.
///
/// A quiet implied-consent line sits under the Get started button —
/// no checkbox, no gate. Continuing accepts the Terms of Use and
/// Privacy Policy, which live in full under More -> About Pyre.
class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  bool _busy = false;

  void _getStarted() {
    if (_busy) return;
    setState(() => _busy = true);
    context.read<AppStore>().markOnboardingSeen();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 16),
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: EmberColors.primary.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  LucideIcons.flame,
                  color: EmberColors.primary,
                  size: 30,
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Selamat datang di Pyre',
                style:
                    TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              Text(
                'Frontend roleplay yang kuat dan privat. Kamu membawa AI-nya — Pyre adalah antarmukanya.',
                style: TextStyle(
                  color: EmberColors.textMid,
                  fontSize: 14,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 24),
              Expanded(
                child: ListView(
                  children: [
                    _bulletRow(
                      LucideIcons.keyRound,
                      'Pakai kuncimu sendiri',
                      'Aplikasi berbicara langsung ke penyedia AI pilihanmu, tanpa perantara.',
                    ),
                    _bulletRow(
                      LucideIcons.shield,
                      'Data tetap di perangkat ini',
                      'Karakter, chat, dan kunci API semuanya lokal.',
                    ),
                    _bulletRow(
                      LucideIcons.slidersHorizontal,
                      'Dibuat untuk roleplay',
                      'Impor kartu SillyTavern, chat grup, preset, lorebook, dan varian bercabang.',
                    ),
                    _bulletRow(
                      LucideIcons.compass,
                      'Jelajahi kartu',
                      'Buka botbooru.com di dalam aplikasi dan impor karakter sekali ketuk.',
                    ),
                    _bulletRow(
                      LucideIcons.sparkles,
                      'Alat lengkap',
                      'Creator berbantuan AI, checkpoint yang mengikuti cabang, progres tokoh, Skrip, dan waktu dinamis.',
                    ),
                    _bulletRow(
                      LucideIcons.circleCheck,
                      'Atur sekali saja',
                      'Tambahkan penyedia di Lainnya → Koneksi API, ambil atau buat satu kartu, lalu mulai. Prompt bawaannya sudah disetel.',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _busy ? null : _getStarted,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: _busy
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Mulai',
                            style: TextStyle(fontSize: 15)),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Text(
                'Dengan melanjutkan, kamu menyetujui Ketentuan Penggunaan dan Kebijakan Privasi.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: EmberColors.textMid,
                  fontSize: 11,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bulletRow(IconData icon, String title, String body) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: EmberColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  body,
                  style: TextStyle(
                    color: EmberColors.textMid,
                    fontSize: 12,
                    height: 1.45,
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
