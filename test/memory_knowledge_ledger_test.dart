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

  group('Status Cerita', () {
    const full = 'Bab.\n\n$kStatusMarker\n### Rencana (BELUM terjadi)\n'
        '- Makan di warung.\n### Barang & persediaan\n- Kopi bubuk 1 kg.\n\n'
        '$kKnowledgeMarker\n- Tahu: kopi.';

    test('terpisah dari cerita dan ledger, urutan bebas', () {
      final a = splitKnowledge(full);
      expect(a.story, 'Bab.');
      expect(a.status, contains('Kopi bubuk 1 kg.'));
      expect(a.status, isNot(contains('Tahu:')));
      expect(a.ledger, '- Tahu: kopi.');
      final b = splitKnowledge(
          'Bab.\n\n$kKnowledgeMarker\nL.\n\n**x**\n## **Status Cerita**\nS.');
      expect(b.status, 'S.');
      expect(b.ledger, startsWith('L.'));
    });

    test('status terbaru saja yang masuk recap', () {
      final recap = buildRecapBlock(_chat([
        _cp('a', 0, 'Satu.\n\n$kStatusMarker\nLAMA.'),
        _cp('b', 1, full),
      ], ['a', 'b']));
      expect(recap, startsWith('Satu.\n\nBab.'));
      expect(recap, contains('yang ada di Rencana BELUM terjadi'));
      expect(recap, contains('Kopi bubuk 1 kg.'));
      expect(recap, isNot(contains('LAMA.')));
    });

    test('perangkum diberi status lama dan aturan rencana', () {
      final body = buildSummariserBodyForTest(
          chat: _chat([], ['a', 'b']),
          startExclusive: 0,
          endInclusive: 1,
          priorContext: [_cp('a', 0, full)]);
      expect(body, contains('Previous story status'));
      expect(body, contains('Kopi bubuk 1 kg.'));
      final sys = resolveSystemPrompt(
          hasPriorContext: true,
          memorySettings: MemorySettings(summaryPrompt: 'Prompt sendiri.'));
      expect(sys, contains('Prompt sendiri.'));
      expect(sys, contains(kStatusMarker));
      expect(sys, contains('has NOT happened yet'));
    });

    test('catatan yang hilang dilengkapi tanpa mengubah bab', () {
      expect(missingLedgers(full), isEmpty);
      expect(missingLedgers('Bab.'), [kStatusMarker, kKnowledgeMarker]);
      final merged = mergeMissingLedgers('Bab.\n\n$kKnowledgeMarker\nASLI.',
          'Tentu, ini dia:\n\n$kStatusMarker\nBARU.\n\n$kKnowledgeMarker\nLAIN.');
      final s = splitKnowledge(merged);
      expect([s.story, s.status, s.ledger], ['Bab.', 'BARU.', 'ASLI.']);
      expect(mergeMissingLedgers('Bab.', 'maaf'), 'Bab.');
    });
  });

  test('pesan terakhir sebelum checkpoint tetap dikirim', () {
    final replies = [for (var i = 0; i < 20; i++) 'Pesan $i.'];
    final chat = _chat([_cp('a', 19, 'Bab.')], replies);
    expect(replayStartIndex(chat), 20 - kRecapOverlapMessages);
    expect(buildRecapBlock(chat), contains('sudah termasuk ringkasan'));
    final short = _chat([_cp('a', 1, 'Bab.')], ['a', 'b']);
    expect(replayStartIndex(short), 0);
    expect(replayStartIndex(_chat([], replies)), 0);
    expect(replayStartIndex(chat..memoryEnabled = false), 0);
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
