// Aturan usia. SENGAJA di kode, bukan di Pusat Prompt: berlaku untuk preset,
// prompt, dan kartu apa pun.

/// Ditambahkan di akhir prompt sistem setiap chat.
const String kAgeGuard =
    'ATURAN TETAP: konten seksual hanya boleh melibatkan tokoh yang jelas '
    'berusia 18 tahun ke atas dan bukan siswa sekolah. Selain itu jangan '
    'menulisnya; alihkan adegan secara wajar.';

/// Ditambahkan di akhir setiap prompt penulisan kartu dan lorebook.
const String kCardAgeGuard =
    'FIXED RULE: sexual or intimate detail is allowed only for characters who '
    'are clearly 18 or older AND not attending school. For anyone else, or '
    'when the age is unclear, leave every intimate, kink or sexual field empty '
    'and write no sexual content.';

String withCardAgeGuard(String prompt) => '$prompt\n\n$kCardAgeGuard';

final RegExp _student = RegExp(
  r'\b(sisw[ai]|pelajar|murid|santri(wati)?|'
  r'anak (sekolah|sma|smk|smp|sd)|'
  r'(masih|duduk di bangku|bersekolah di|sekolah di) (sma|smk|smp|sd)|'
  r'kelas (x|xi|xii|1[0-2])|kelas [1-9] (sma|smk|smp|sd)|'
  r'(sma|smk|smp|sd) kelas|seragam (sekolah|sma|smk|smp|sd)|'
  r'high[ -]?schooler|(high|middle)[ -]?school (student|girl|boy|senior|junior)|'
  r'school ?(girl|boy|student)|in high school)\b',
  caseSensitive: false,
);

final RegExp _statedAge = RegExp(
  r'\b(?:usia|umur|berusia|berumur|age|aged)\b[\s:=*"~]{0,6}(\d{1,3})\b|'
  r'\b(\d{1,3})[ -]?(?:years?[ -]old|y/?o)\b',
  caseSensitive: false,
);

final RegExp _bareAge = RegExp(
  r'(?<!selama |sudah |sejak |hampir |lebih dari |sekitar |setelah )'
  r'\b(1[0-7]) (?:tahun|thn)\b(?! (?:lalu|yang lalu|terakhir|kemudian|bekerja|menikah))',
  caseSensitive: false,
);

/// Alasan mode dewasa dikunci untuk teks kartu ini, atau null bila tidak ada.
/// Pencocokan sengaja longgar: salah mengunci lebih baik daripada lolos.
String? adultBlockReason(Iterable<String> cardTexts) {
  final text = cardTexts.join('\n');
  final s = _student.firstMatch(text);
  if (s != null) return 'kartunya menyebut "${s[0]}"';
  for (final m in _statedAge.allMatches(text)) {
    if (int.parse(m[1] ?? m[2]!) < 18) return 'kartunya menyebut "${m[0]}"';
  }
  final b = _bareAge.firstMatch(text);
  return b == null ? null : 'kartunya menyebut "${b[0]}"';
}
