// Suasana chat: hujan di latar, suara latar, dan kabar singkat saat waktu
// cerita atau progres tokoh berubah.

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show PointMode;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../models/models.dart';
import '../services/live_sheet.dart' as lsheet;
import '../services/sounds.dart';
import '../services/story_time.dart';
import '../theme.dart';
import 'story_sky.dart' show phaseIcon;

class StoryEffects extends StatefulWidget {
  const StoryEffects({
    super.key,
    required this.time,
    required this.raining,
    required this.prefs,
    this.onOpenProgress,
  });
  final StoryTime? time;
  final bool raining;
  final UiPrefs prefs;
  final VoidCallback? onOpenProgress;

  @override
  State<StoryEffects> createState() => StoryEffectsState();
}

typedef _Notice = ({IconData icon, String text, VoidCallback? onTap});

class StoryEffectsState extends State<StoryEffects>
    with WidgetsBindingObserver {
  _Notice? _notice;
  Timer? _hide;
  bool _paused = false;

  /// Pengaturan yang terakhir dikirim; UiPrefs diubah di tempat, jadi
  /// `oldWidget.prefs` tidak bisa dibandingkan.
  (String?, double)? _sent;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _syncSound();
  }

  @override
  void didUpdateWidget(StoryEffects oldWidget) {
    super.didUpdateWidget(oldWidget);
    _syncSound();
    final was = oldWidget.time, now = widget.time;
    if (was != null &&
        now != null &&
        (was.day != now.day || was.phase != now.phase)) {
      _announce('waktu', (
        icon: phaseIcon(now.phase),
        text: '${now.day}, ${now.phase.label.toLowerCase()} ${now.clock}',
        onTap: null,
      ));
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _paused = state != AppLifecycleState.resumed;
    _syncSound();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _hide?.cancel();
    unawaited(setBackgroundSound(null, 0));
    super.dispose();
  }

  void _syncSound() {
    final p = widget.prefs;
    final next = (
      p.ambientSound && !_paused
          ? backgroundSoundFor(widget.time?.phase, raining: widget.raining)
          : null,
      p.soundVolume * 0.6,
    );
    if (next == _sent) return;
    _sent = next;
    unawaited(setBackgroundSound(next.$1, next.$2));
  }

  void _announce(String sound, _Notice notice) {
    if (_paused) return;
    final p = widget.prefs;
    if (p.soundEffects) unawaited(playEffect(sound, p.soundVolume));
    if (!p.visualEffects) return;
    _hide?.cancel();
    _hide = Timer(const Duration(milliseconds: 3200), () {
      if (mounted) setState(() => _notice = null);
    });
    setState(() => _notice = notice);
  }

  /// Kabarkan perubahan pada snapshot terbaru; diam bila tidak ada.
  void announceProgress(Chat chat) {
    if (!mounted) return;
    final active = lsheet.activeLiveSheetSnapshot(chat);
    if (active == null) return;
    final anchor = chat.messages.indexWhere(
      (m) => m.id == active.anchorMessageId,
    );
    final news = [
      for (final e in active.entities)
        for (final h in lsheet.progressHistory(chat, e.name))
          if (h.messageIndex == anchor && h.after != null)
            '${e.name} · ${h.after}',
    ];
    if (news.isEmpty) return;
    _announce('progres', (
      icon: LucideIcons.chartNoAxesColumnIncreasing,
      text: news.length == 1
          ? news.first
          : '${news.first}  +${news.length - 1}',
      onTap: widget.onOpenProgress,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final notice = _notice;
    return Align(
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: Duration(milliseconds: still ? 0 : 350),
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(
              begin: const Offset(0, -0.4),
              end: Offset.zero,
            ).animate(a),
            child: child,
          ),
        ),
        child: notice == null
            ? const SizedBox.shrink()
            : Padding(
                key: ValueKey(notice.text),
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                child: Material(
                  color: EmberColors.bgElevated,
                  elevation: 3,
                  shape: const StadiumBorder(),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: notice.onTap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 10,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            notice.icon,
                            size: 18,
                            color: EmberColors.primary,
                          ),
                          const SizedBox(width: 10),
                          Flexible(
                            child: Text(
                              notice.text,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: EmberColors.textHigh,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}

/// Hujan tipis: satu panggilan gambar, paling banyak 30 kali per detik.
class RainLayer extends StatefulWidget {
  const RainLayer({super.key});

  @override
  State<RainLayer> createState() => _RainLayerState();
}

class _RainLayerState extends State<RainLayer>
    with SingleTickerProviderStateMixin {
  static const _seconds = 6, _fps = 30;
  final _frame = ValueNotifier(0);
  late final AnimationController _clock =
      AnimationController(
          vsync: this,
          duration: const Duration(seconds: _seconds),
        )
        ..addListener(
          () => _frame.value = (_clock.value * _seconds * _fps).floor(),
        )
        ..repeat();

  @override
  void initState() {
    super.initState();
    _clock; // mulai
  }

  @override
  void dispose() {
    _clock.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _RainPainter(
          _frame,
          _seconds * _fps,
          EmberColors.active.brightness == Brightness.dark,
        ),
      ),
    ),
  );
}

class _RainPainter extends CustomPainter {
  _RainPainter(this.frame, this.frames, this.dark) : super(repaint: frame);
  final ValueNotifier<int> frame;
  final int frames;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(3);
    final t = frame.value / frames;
    final points = <Offset>[];
    for (var i = 0; i < 55; i++) {
      final x = r.nextDouble() * 1.1, start = r.nextDouble();
      final length = 10 + r.nextDouble() * 14;
      // Jumlah jatuh bulat per putaran, jadi ulangannya tidak terlihat.
      final y = (start + t * (5 + r.nextInt(4))) % 1 * (size.height + 40) - 20;
      final head = Offset(x * size.width - y * 0.08, y);
      points
        ..add(head)
        ..add(head + Offset(length * 0.08, -length));
    }
    canvas.drawPoints(
      PointMode.lines,
      points,
      Paint()
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round
        ..color = dark
            ? const Color(0xFFBFD4F2).withValues(alpha: 0.26)
            : const Color(0xFF3F5F8A).withValues(alpha: 0.24),
    );
  }

  @override
  bool shouldRepaint(_RainPainter old) => old.dark != dark;
}
