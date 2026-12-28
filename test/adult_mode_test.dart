// Blok dewasa preset hanya boleh terkirim bila semua tokoh dan persona di
// chat ditandai 18+ oleh pengguna.
import 'package:flutter_test/flutter_test.dart';
import 'package:pyre/models/models.dart';
import 'package:pyre/services/card_import.dart';
import 'package:pyre/services/chat_prompt_builder.dart';
import 'package:pyre/services/png_parser.dart';

const _heading = '# MODE ADEGAN DEWASA';

Character _char(String id, {bool adult = false}) => Character(
    id: id, name: id, description: 'Tokoh $id.', isAdult: adult);
Persona _persona({bool adult = false}) =>
    Persona(id: 'p', name: 'Rama', isAdult: adult);

String _system(List<Character> cast,
    {Persona? persona,
    List<Persona> personaParty = const [],
    Map<String, Character>? library,
    bool party = false}) {
  final chat = Chat(
    id: 'chat',
    characterIds: [for (final c in cast) c.id],
    characterSnapshots: {for (final c in cast) c.id: c},
    messages: [
      Message(id: 'm', kind: MessageKind.user, variants: ['Halo'], createdAt: 0)
    ],
    partyMode: party,
  );
  final all = buildChatPrompt(ChatPromptInputs(
    chat: chat,
    character: cast.first,
    persona: persona,
    personaParty: personaParty,
    preset: buildLockedDefaultPreset(),
    responderId: cast.first.id,
    beatsCap: 3,
    lookupCharacter: (id) => library?[id],
    lookupBook: (_) => null,
    inFlightMessageId: null,
  )).turns.map((t) => t.content).join('\n');
  expect(all, isNot(contains('dewasa}}')), reason: 'penanda tidak boleh bocor');
  expect(all, contains('Konten seksual hanya boleh melibatkan'));
  return all;
}

void main() {
  test('terkirim bila tokoh dan persona sama-sama 18+', () {
    expect(_system([_char('a', adult: true)], persona: _persona(adult: true)),
        contains(_heading));
  });

  test('tidak terkirim bila ada yang belum ditandai', () {
    final a = _char('a', adult: true);
    expect(_system([_char('a')], persona: _persona(adult: true)),
        isNot(contains(_heading)));
    expect(_system([a], persona: _persona()), isNot(contains(_heading)));
    expect(_system([a]), isNot(contains(_heading)));
    for (final party in [false, true]) {
      expect(
          _system([a, _char('b')], persona: _persona(adult: true), party: party),
          isNot(contains(_heading)));
    }
    expect(
        _system([a],
            persona: _persona(adult: true),
            personaParty: [
              _persona(adult: true),
              Persona(id: 'q', name: 'Sinta'),
            ]),
        isNot(contains(_heading)));
  });

  test('tanda di kartu pustaka menang atas snapshot chat', () {
    final p = _persona(adult: true);
    expect(_system([_char('a')], persona: p, library: {'a': _char('a', adult: true)}),
        contains(_heading));
    expect(_system([_char('a', adult: true)], persona: p, library: {'a': _char('a')}),
        isNot(contains(_heading)));
  });

  test('tersimpan di JSON, tidak ditulis saat false, tidak dari kartu impor', () {
    expect(Character.fromJson(_char('a', adult: true).toJson()).isAdult, isTrue);
    expect(Persona.fromJson(_persona(adult: true).toJson()).isAdult, isTrue);
    expect(_char('a').toJson().containsKey('isAdult'), isFalse);
    expect(_persona().toJson().containsKey('isAdult'), isFalse);
    final card = parseCharaCardJson(
        '{"spec":"chara_card_v2","isAdult":true,"data":{"name":"X","isAdult":true,"extensions":{"isAdult":true}}}');
    expect(characterFromCharaCard(card).isAdult, isFalse);
  });

  test('preset bawaan tidak lagi mengklaim semua peserta dewasa', () {
    final main = buildLockedDefaultPreset().mainPrompt;
    expect(main, isNot(contains('Semua peserta sudah dewasa')));
    expect(main.toLowerCase(), isNot(contains('sekolah')));
  });
}
