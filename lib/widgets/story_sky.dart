import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../services/story_time.dart';
import '../theme.dart';

IconData phaseIcon(DayPhase? p) => switch (p) {
      DayPhase.pagi => LucideIcons.sunrise,
      DayPhase.siang => LucideIcons.sun,
      DayPhase.sore => LucideIcons.sunset,
      DayPhase.malam => LucideIcons.moon,
      null => LucideIcons.clock,
    };

/// Warna langit atas dan cakrawala sebelum dicampur dengan latar tema.
(Color, Color) _sky(DayPhase p) => switch (p) {
      DayPhase.pagi => (const Color(0xFF7FB2E5), const Color(0xFFFFC29A)),
      DayPhase.siang => (const Color(0xFF4FA3E3), const Color(0xFFBFE3F7)),
      DayPhase.sore => (const Color(0xFF7A5AA6), const Color(0xFFFF8E5E)),
      DayPhase.malam => (const Color(0xFF1B2A6B), const Color(0xFF3B2C63)),
    };

/// Latar langit yang mengikuti waktu cerita. Selalu dicampur dengan warna
/// latar tema aktif, sehingga teks tetap terbaca di mode terang dan gelap.
/// Statis; hanya beranimasi saat waktunya berganti.
class StorySky extends StatelessWidget {
  final DayPhase phase;

  /// Gambar pendar cahaya dan bintang; matikan bila ada gambar latar.
  final bool showBody;

  const StorySky({super.key, required this.phase, this.showBody = true});

  @override
  Widget build(BuildContext context) {
    final bg = EmberColors.bgDeep;
    final dark = EmberColors.active.brightness == Brightness.dark;
    final (top, horizon) = _sky(phase);
    Color mix(Color c, double t) => Color.lerp(bg, c, t)!;
    final night = phase == DayPhase.malam;
    final t = dark ? (night ? 0.42 : 0.34) : (night ? 0.24 : 0.42);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 1200),
      curve: Curves.easeInOut,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [mix(top, t), mix(horizon, t * 0.75), bg],
          stops: const [0, 0.55, 1],
        ),
      ),
      child: showBody
          ? AnimatedSwitcher(
              duration: const Duration(milliseconds: 1200),
              child: CustomPaint(
                key: ValueKey(phase),
                size: Size.infinite,
                painter: _SkyBodyPainter(phase, dark),
              ),
            )
          : null,
    );
  }
}

class _SkyBodyPainter extends CustomPainter {
  final DayPhase phase;
  final bool dark;
  const _SkyBodyPainter(this.phase, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    final night = phase == DayPhase.malam;
    final (fx, fy) = switch (phase) {
      DayPhase.pagi => (0.22, 0.34),
      DayPhase.siang => (0.72, 0.16),
      DayPhase.sore => (0.78, 0.42),
      DayPhase.malam => (0.76, 0.18),
    };
    final center = Offset(size.width * fx, size.height * fy);
    final body = night ? const Color(0xFFE8ECFF) : const Color(0xFFFFE3A8);
    final strength = dark ? 0.32 : 0.55;
    final glow = Rect.fromCircle(center: center, radius: 190);
    canvas.drawRect(
      glow,
      Paint()
        ..shader = RadialGradient(colors: [
          body.withValues(alpha: strength * 0.5),
          body.withValues(alpha: 0),
        ]).createShader(glow),
    );
    if (!night || !dark) return;
    // Benih tetap: bintang tidak berpindah tiap kali digambar ulang.
    final r = math.Random(7);
    final star = Paint();
    for (var i = 0; i < 46; i++) {
      star.color = body.withValues(alpha: 0.12 + r.nextDouble() * 0.35);
      canvas.drawCircle(
        Offset(r.nextDouble() * size.width, r.nextDouble() * size.height * 0.6),
        0.6 + r.nextDouble() * 0.9,
        star,
      );
    }
  }

  @override
  bool shouldRepaint(_SkyBodyPainter old) =>
      old.phase != phase || old.dark != dark;
}

/// Lembar "Majukan waktu". Mengembalikan catatan adegan, atau null bila batal.
Future<String?> showTimeSheet(BuildContext context, StoryTime? now) =>
    showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _TimeSheet(now),
    );

class _TimeSheet extends StatefulWidget {
  final StoryTime? now;
  const _TimeSheet(this.now);

  @override
  State<_TimeSheet> createState() => _TimeSheetState();
}

class _TimeSheetState extends State<_TimeSheet> {
  final _ctl = TextEditingController();

  @override
  void dispose() {
    _ctl.dispose();
    super.dispose();
  }

  void _submit() {
    final t = _ctl.text.trim();
    if (t.isNotEmpty) Navigator.pop(context, 'Waktu berlanjut: $t');
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.now;
    return SafeArea(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
            20, 0, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Majukan waktu',
                style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              now == null
                  ? 'Belum ada waktu cerita di chat ini.'
                  : 'Sekarang ${now.day}, ${now.clock} '
                      '(${now.phase.label.toLowerCase()}).',
              style: TextStyle(color: EmberColors.textMid, fontSize: 13),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final j in timeJumps(now))
                  j.label == 'Esok hari'
                      ? FilledButton.icon(
                          icon: const Icon(LucideIcons.sunrise, size: 18),
                          label: Text(j.label),
                          onPressed: () => Navigator.pop(context, j.note),
                        )
                      : FilledButton.tonal(
                          onPressed: () => Navigator.pop(context, j.note),
                          child: Text(j.label),
                        ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _ctl,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: 'Atau tulis sendiri: dua jam kemudian di pasar',
                suffixIcon: IconButton(
                  icon: const Icon(LucideIcons.arrowRight),
                  tooltip: 'Majukan',
                  onPressed: _submit,
                ),
              ),
              onSubmitted: (_) => _submit(),
            ),
          ],
        ),
      ),
    );
  }
}
