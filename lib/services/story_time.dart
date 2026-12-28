/// Waktu cerita: dibaca dari header `**Hari | jam**` di balasan karakter,
/// tanpa panggilan model.
library;

import '../models/models.dart';
import 'memory.dart' show lastStoryTime;

enum DayPhase {
  pagi('Pagi', '06.30'),
  siang('Siang', '12.30'),
  sore('Sore', '16.30'),
  malam('Malam', '19.30');

  const DayPhase(this.label, this.clock);
  final String label;

  /// Jam yang ditulis saat pengguna melompat ke bagian hari ini.
  final String clock;
}

const List<String> kDays = [
  'Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu', //
];

class StoryTime {
  final String day;
  final int minutes;
  const StoryTime(this.day, this.minutes);

  /// Null bila jamnya mustahil atau teksnya bukan `Hari | jam`.
  static StoryTime? parse(String? text) {
    final m = RegExp(r'^(.+?)\s*\|\s*(\d{1,2})[.:](\d{2})$')
        .firstMatch(text?.trim() ?? '');
    if (m == null) return null;
    final h = int.parse(m[2]!), min = int.parse(m[3]!);
    if (h > 24 || min > 59) return null;
    return StoryTime(m[1]!, (h % 24) * 60 + min);
  }

  /// Hanya melihat pesan terbaru: dipanggil tiap layar chat digambar.
  static StoryTime? of(Chat chat) =>
      parse(lastStoryTime(chat, maxMessages: 40));

  DayPhase get phase {
    final h = minutes / 60;
    if (h >= 4 && h < 10.5) return DayPhase.pagi;
    if (h >= 10.5 && h < 15) return DayPhase.siang;
    if (h >= 15 && h < 18.25) return DayPhase.sore;
    return DayPhase.malam;
  }

  String get clock => '${(minutes ~/ 60).toString().padLeft(2, '0')}.'
      '${(minutes % 60).toString().padLeft(2, '0')}';

  /// Nama hari [days] kemudian; null bila [day] bukan nama hari biasa
  /// (cerita boleh memakai penanggalan sendiri).
  String? dayAfter(int days) {
    final i = kDays.indexWhere((d) => d.toLowerCase() == day.toLowerCase());
    return i < 0 ? null : kDays[(i + days) % 7];
  }

  @override
  String toString() => '$day | $clock';
}

/// Cuplikan satu baris untuk daftar chat: tanpa header waktu dan markup.
String chatPreview(String text) => text
    .replaceAll(RegExp(r'\*\*[^|*\n]{2,20}\|\s*\d{1,2}[.:]\d{2}\s*\*\*'), '')
    .replaceAll(RegExp(r'[*_`#]+'), '')
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim();

/// Satu pilihan pada lembar "Majukan waktu".
typedef TimeJump = ({String label, String note});

String _note(String when, String? header) =>
    'Waktu maju ke $when.${header == null ? '' : ' Awali balasan dengan header **$header**.'} '
    'Buka adegan baru dari situ. Hal yang masih berupa rencana belum tentu '
    'sudah terjadi; bila terlewati, sebutkan singkat hasilnya.';

/// Pilihan lompatan waktu dari [now] (null = belum ada header di chat).
List<TimeJump> timeJumps(StoryTime? now) {
  String? header(int days, DayPhase p) {
    final d = now?.dayAfter(days);
    return d == null ? null : '$d | ${p.clock}';
  }

  return [
    if (now != null && now.phase != DayPhase.malam)
      for (final p in DayPhase.values.skip(now.phase.index + 1))
        (
          label: '${p.label} ini',
          note: _note('${p.label.toLowerCase()} di hari yang sama',
              '${now.day} | ${p.clock}'),
        ),
    (
      label: 'Esok hari',
      note: _note('pagi keesokan harinya', header(1, DayPhase.pagi)),
    ),
    (
      label: 'Tiga hari kemudian',
      note: _note('tiga hari kemudian', header(3, DayPhase.pagi)),
    ),
    (
      label: 'Seminggu kemudian',
      note: _note('seminggu kemudian', header(7, DayPhase.pagi)),
    ),
  ];
}
