// "Siapa Tahu Apa" (ledger pengetahuan tokoh), penolak ringkasan bocor, dan
// pemilihan model memori.
import 'package:flutter_test/flutter_test.dart';
import 'package:pyre/models/models.dart';
import 'package:pyre/services/memory.dart';

MemoryCheckpoint _cp(String id, int anchor, String summary) => MemoryCheckpoint(
    id: id, summary: summary, anchorMessageIdx: anchor, pathHash: '');

Chat _chat(List<MemoryCheckpoint> checkpoints, List<String> replies) => Chat(
      id: 'c',
      characterIds: const ['x'],
      messages: [
        for (var i = 0; i < replies.length; i++)
          Message(
              id: 'm$i',
              kind: MessageKind.char,
              variants: [replies[i]],
              createdAt: 0),
      ],
      memoryCheckpoints: checkpoints,
      memoryEnabled: true,
      createdAt: 0,
      updatedAt: 0,
    );

ApiProvider _p(String id, {String url = 'https://contoh.test/v1'}) =>
    ApiProvider(id: id, name: id, baseUrl: url, model: 'm', apiKey: '');

const _story = 'Rara tiba di pelabuhan saat hujan dan menemui Bima, yang '
    'menyembunyikan surat dari ayahnya. Mereka sepakat berlayar esok pagi.';

void main() {
  group('splitKnowledge', () {
    test('memisahkan cerita dan ledger, tak peka huruf besar', () {
      final s = splitKnowledge('Cerita.\n\n## siapa tahu apa\n### Bima\n- Tahu: surat.');
      expect(s.story, 'Cerita.');
      expect(s.ledger, '### Bima\n- Tahu: surat.');
    });

    test('tanpa heading semuanya cerita', () {
      final s = splitKnowledge(' Cerita saja. ');
      expect(s.story, 'Cerita saja.');
      expect(s.ledger, isEmpty);
    });
  });

  test('recap memuat semua bab tetapi hanya ledger terbaru', () {
    final recap = buildRecapBlock(_chat([
      _cp('a', 0, 'Bab satu.\n\n$kKnowledgeMarker\nLEDGER LAMA.'),
      _cp('b', 1, 'Bab dua.\n\n$kKnowledgeMarker\nLEDGER BARU.'),
    ], ['a', 'b']));
    expect(recap, startsWith('Bab satu.\n\nBab dua.'));
    expect(recap, contains('LEDGER BARU.'));
    expect(recap, isNot(contains('LEDGER LAMA.')));
  });

  test('ledger lama dipakai bila bab terbaru tak memuatnya', () {
    expect(
        newestKnowledgeLedger([
          _cp('a', 0, 'Satu.\n\n$kKnowledgeMarker\nLedger.'),
          _cp('b', 1, 'Dua.'),
        ]),
        'Ledger.');
  });

  group('recapInvalidReason', () {
    test('cerita utuh diterima', () {
      expect(recapInvalidReason(_story), isNull);
    });
    test('terlalu pendek ditolak, ledger tidak ikut dihitung', () {
      expect(recapInvalidReason('Pendek.\n\n$kKnowledgeMarker\n$_story'), isNotNull);
    });
    test('pikiran model yang bocor ditolak', () {
      expect(
          recapInvalidReason('$_story Wait, the user wants a recap, so we need to go on.'),
          isNotNull);
    });
    test('satu penanda saja tidak cukup untuk menolak', () {
      expect(recapInvalidReason('$_story "Wait, Bima!"'), isNull);
    });
  });

  group('lastStoryTime', () {
    test('mengambil header terakhir, termasuk lompat waktu di satu balasan', () {
      expect(
          lastStoryTime(_chat([], [
            '**Sabtu | 22.40**\n___',
            '**Sabtu | 23.50**\n___\n\n___\n**Minggu | 00.12**',
          ])),
          'Minggu | 00.12');
    });
    test('null bila tak ada header', () {
      expect(lastStoryTime(_chat([], ['Halo.'])), isNull);
    });
  });

  group('resolveMemoryProvider', () {
    final chat = _p('chat'), memory = _p('memori');
    ApiProvider pick(String? id, {List<ApiProvider>? all}) => resolveMemoryProvider(
        chatProvider: chat,
        providers: all ?? [chat, memory],
        memorySettings: MemorySettings()..providerId = id);
    test('memakai pilihan khusus memori', () => expect(pick('memori').id, 'memori'));
    test('kembali ke provider chat bila kosong, hilang, atau tanpa URL', () {
      expect(pick(null).id, 'chat');
      expect(pick('terhapus').id, 'chat');
      expect(pick('x', all: [chat, _p('x', url: '')]).id, 'chat');
    });
  });
}
