// Menjaga supaya cache prompt provider bisa kena: prefix (system + riwayat)
// harus tetap sama antar giliran, dan penanda cache Claude ada di titik yang
// masih terbaca pada giliran berikutnya.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:pyre/models/models.dart';
import 'package:pyre/services/chat_api.dart';
import 'package:pyre/services/chat_prompt_builder.dart';

Message _m(int i, MessageKind kind, String text) =>
    Message(id: 'm$i', kind: kind, variants: [text], createdAt: 0, mtime: 0);

final _history = [
  _m(0, MessageKind.char, '**Senin | 07.00**\n___\n\n*Pagi.*'),
  _m(1, MessageKind.user, 'Halo.'),
  _m(2, MessageKind.char, '**Senin | 07.10**\n___\n\n"Hai."'),
  _m(3, MessageKind.user, 'Ayo.'),
  _m(4, MessageKind.char, '**Senin | 07.25**\n___\n\n*Berangkat.*'),
  _m(5, MessageKind.user, 'Lalu?'),
];

List<ChatTurn> _turns(int count, {Preset? preset, bool recap = true}) {
  final character = Character(
      id: 'c', name: 'Sera', description: 'Pandai besi.', createdAt: 0, updatedAt: 0);
  final chat = Chat(
    id: 'chat',
    characterIds: ['c'],
    characterSnapshots: {'c': character},
    messages: _history.sublist(0, count),
    memoryEnabled: true,
    memoryCheckpoints: [
      if (recap)
        MemoryCheckpoint(
            id: 'k', summary: 'Bab pertama.', anchorMessageIdx: 0, pathHash: ''),
    ],
    createdAt: 0,
    updatedAt: 0,
  );
  return buildChatPrompt(ChatPromptInputs(
    chat: chat,
    character: character,
    persona: null,
    preset: preset ?? buildLockedDefaultPreset(),
    responderId: 'c',
    beatsCap: 3,
    lookupCharacter: (_) => character,
    lookupBook: (_) => null,
    inFlightMessageId: null,
  )).turns;
}

ApiProvider _provider(String baseUrl, String model,
        {Map<String, dynamic>? extra}) =>
    ApiProvider(id: 'p', name: 'p', baseUrl: baseUrl, model: model, apiKey: '')
      ..extraParams = extra ?? {};

Map<String, dynamic> _openAiBody(ApiProvider p, List<ChatTurn> turns) =>
    buildRequestBody(
        provider: p, settings: ModelSettings(), messages: turns, stream: true);

Map<String, dynamic> _claudeBody(List<ChatTurn> turns) =>
    withClaudeCacheMarkers(buildAnthropicBody(
        messages: turns, settings: ModelSettings(), model: 'm', stream: true));

/// Pesan sebagai daftar blok tanpa penanda: bentuk yang dibandingkan cache.
String _canonical(dynamic message) {
  final content = message['content'];
  final blocks = content is String
      ? [
          {'type': 'text', 'text': content}
        ]
      : [
          for (final b in content as List)
            {...(b as Map)}..remove('cache_control')
        ];
  return jsonEncode([message['role'], blocks]);
}

int _markers(Object body) => 'cache_control'.allMatches(jsonEncode(body)).length;

void main() {
  group('jam cerita tidak merusak prefix', () {
    test('system + riwayat giliran lama adalah prefix giliran baru', () {
      final before = _turns(4), after = _turns(6);
      // before = [system, m0, m1, m2, m3, jam, post-history]
      final stable = before.takeWhile((t) => !t.content.contains('Waktu cerita'));
      expect(stable.length, 5);
      var i = 0;
      for (final t in stable) {
        expect('${after[i].role}|${after[i].content}', '${t.role}|${t.content}');
        i++;
      }
    });

    test('catatan jam ada tepat sekali, setelah riwayat, sebelum post-history', () {
      final turns = _turns(6);
      final at = turns.indexWhere((t) => t.content.contains('Waktu cerita terakhir'));
      expect(turns[at].content, contains('Senin | 07.25'));
      expect(turns[at - 1].content, 'Lalu?');
      expect(turns[at + 1].content, contains('Pengingat format'));
      expect(turns.where((t) => t.content.contains('Waktu cerita terakhir')).length, 1);
    });

    test('recap lewat {{summary}} tetap mendapat catatan jam', () {
      final turns = _turns(6,
          preset: Preset(id: 'x', name: 'x', mainPrompt: 'Cerita: {{summary}}'));
      expect(turns.first.content, startsWith('Cerita: Bab pertama.'));
      expect(turns.last.content, contains('Senin | 07.25'));
    });

    test('tanpa checkpoint tidak ada catatan jam', () {
      expect(_turns(6, recap: false).any((t) => t.content.contains('Waktu cerita terakhir')),
          isFalse);
    });
  });

  group('penanda cache Claude', () {
    test('native: system dan balasan assistant terakhir; terbaca giliran berikutnya', () {
      final before = _claudeBody(_turns(4)), after = _claudeBody(_turns(6));
      expect(_markers(before), 2);
      expect((before['system'] as List).single['cache_control'], {'type': 'ephemeral'});
      expect(jsonEncode(before['system']), jsonEncode(after['system']));

      final msgs = before['messages'] as List;
      final anchor = msgs.lastIndexWhere((m) => _markers(m) == 1);
      expect(msgs[anchor]['role'], 'assistant');
      expect(anchor, msgs.length - 2);
      final next = after['messages'] as List;
      for (var i = 0; i <= anchor; i++) {
        expect(_canonical(next[i]), _canonical(msgs[i]));
      }
    });

    test('tidak mengubah body asli', () {
      final plain = buildAnthropicBody(
          messages: _turns(6), settings: ModelSettings(), model: 'm', stream: true);
      final snapshot = jsonEncode(plain);
      withClaudeCacheMarkers(plain);
      expect(jsonEncode(plain), snapshot);
    });

    test('panggilan sekali jalan tidak ditandai', () {
      expect(_markers(_claudeBody([ChatTurn('system', 's'), ChatTurn('user', 'u')])), 0);
    });

    test('blok teks kosong tidak pernah ditandai', () {
      final body = _claudeBody([
        ChatTurn('system', 's'),
        ChatTurn('user', 'u'),
        ChatTurn('assistant', ' '),
        ChatTurn('user', 'u2'),
      ]);
      expect(_markers(body['messages'] as List), 0);
    });

    test('OpenRouter: hanya model Claude, dan setelan pengguna menang', () {
      const or = 'https://openrouter.ai/api/v1';
      final turns = _turns(6);
      final body = _openAiBody(_provider(or, 'anthropic/claude-x'), turns);
      expect(_markers(body), 2);
      expect(_markers((body['messages'] as List).first as Map), 1);
      expect(_markers(_openAiBody(_provider(or, 'deepseek/deepseek-x'), turns)), 0);
      expect(
          _markers(_openAiBody(
              _provider('https://contoh.test/v1', 'anthropic/claude-x'), turns)),
          0);
      expect(
          _markers(_openAiBody(
              _provider(or, 'anthropic/claude-x', extra: {
                'cache_control': {'type': 'ephemeral', 'ttl': '1h'}
              }),
              turns)),
          1);
    });
  });
}
