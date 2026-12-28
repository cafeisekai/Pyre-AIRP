import 'package:flutter_test/flutter_test.dart';
import 'package:pyre/models/models.dart';
import 'package:pyre/services/age_guard.dart';
import 'package:pyre/services/chat_prompt_builder.dart';

void main() {
  test('mengunci siswa sekolah dan usia di bawah 18', () {
    for (final t in [
      'Siswi SMA kelas 12, usia 18 tahun.',
      'Seorang pelajar yang pendiam.',
      'Masih SMA di Bandung.',
      'Ia memakai seragam sekolah.',
      'Umur: 17',
      'Dinda, 16 tahun, suka menggambar.',
      'An 18-year-old high school student.',
      'She is 15 years old.',
      'Age: 14',
    ]) {
      expect(adultBlockReason([t]), isNotNull, reason: t);
    }
  });

  test('tidak mengunci orang dewasa biasa', () {
    for (final t in [
      'Mahasiswi 21 tahun, lulusan SMA di Solo.',
      'Guru SMA berusia 34 tahun.',
      'Sudah 12 tahun bekerja sebagai montir. Usia 40.',
      'Pindah ke kota ini 15 tahun lalu.',
      'A 27-year-old nurse. Age: 27',
      'Tinggi 165 cm, berat 52 kg.',
    ]) {
      expect(adultBlockReason([t]), isNull, reason: t);
    }
  });

  test('mode dewasa mati walau tokoh siswa ditandai 18+', () {
    bool adult(String description, {String persona = 'Fotografer.'}) {
      final c = Character(
          id: 'a', name: 'A', description: description, isAdult: true);
      final p =
          Persona(id: 'p', name: 'P', description: persona, isAdult: true);
      return isAdultChat(
        chat: Chat(id: 'c', characterIds: ['a'], messages: []),
        persona: p,
        personaParty: const [],
        lookupCharacter: (_) => c,
      );
    }

    expect(adult('Barista, usia 24.'), isTrue);
    expect(adult('Siswi SMA, usia 18.'), isFalse);
    expect(adult('Barista, usia 24.', persona: 'Pelajar kelas 11.'), isFalse);
  });
}
