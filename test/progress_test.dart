import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:pyre/models/models.dart';
import 'package:pyre/screens/progress_screen.dart';
import 'package:pyre/services/live_sheet.dart';
import 'package:pyre/services/memory.dart';
import 'package:pyre/services/store_backend.dart';
import 'package:pyre/state/app_store.dart';

class _NoopBackend implements StoreBackend {
  @override
  dynamic noSuchMethod(Invocation i) => Future<void>.value();
}

Message _m(String id, String text, [MessageKind kind = MessageKind.char]) =>
    Message(id: id, kind: kind, variants: [text], createdAt: 0);

const _story =
    'Sari menerima tawaran kepala toko dan mulai bekerja pada hari Senin. '
    'Raka mengantarnya pulang, dan keduanya sepakat menonton hari Sabtu.';

({Chat chat, LiveSheetSnapshot first}) _chat() {
  final chat = Chat(id: 'k', characterIds: ['c'], messages: [
    _m('a', '**Senin | 07.00**\n___\n"Pagi."'),
    _m('b', 'Hai.', MessageKind.user),
    _m('c', '**Senin | 09.30**\n___\n"Aku diangkat jadi kepala toko!"'),
  ]);
  final first = LiveSheetSnapshot(
    id: 's1',
    anchorMessageId: 'a',
    pathHash: '',
    entities: [
      LiveSheetEntity(id: 'e', name: 'Sari', kind: LiveSheetEntityKind.char,
          sections: {
            LiveSheetSection.profile: [
              LiveSheetFact(text: 'Pekerjaan: penjaga toko'),
              LiveSheetFact(text: 'Umur: 24 tahun', locked: true),
            ],
            LiveSheetSection.relations: [LiveSheetFact(text: 'Raka: teman')],
          }),
    ],
  );
  chat.liveSheetSnapshots.add(first);
  return (chat: chat, first: first);
}

LiveSheetSnapshot _apply(Chat chat, LiveSheetSnapshot prev, String reply) =>
    applyLiveSheetDelta(
        prev: prev,
        delta: parseLiveSheetDelta(reply),
        anchorMessageId: 'c',
        pathHash: computePathHash(chat.messages, 2));

void main() {
  test('kunci yang sama diganti, yang terkunci tetap, dan masuk perjalanan', () {
    final (:chat, :first) = _chat();
    final next = _apply(chat, first, '''
ENTITY: Sari
+ Profile: Pekerjaan: kepala toko
+ Profile: Umur: 30 tahun
+ Relations: Raka: pacar
+ Plans: Sabtu 19.00 nonton bersama Raka''');
    chat.liveSheetSnapshots.add(next);
    final e = next.entities.single;
    expect([for (final f in e.sections[LiveSheetSection.profile]!) f.text],
        ['Pekerjaan: kepala toko', 'Umur: 24 tahun']);
    expect(e.sections[LiveSheetSection.relations]!.single.text, 'Raka: pacar');

    final history = progressHistory(chat, 'Sari');
    expect(history, hasLength(3));
    final job =
        history.firstWhere((h) => h.section == LiveSheetSection.profile);
    expect((job.before, job.after),
        ('Pekerjaan: penjaga toko', 'Pekerjaan: kepala toko'));
    expect(storyTimeIn(chat, job.messageIndex), 'Senin | 09.30');
    expect(buildLiveSheetBlock(chat), contains('- Plans: Sabtu 19.00'));
    // Mundur ke cabang lama: perubahannya ikut hilang.
    chat.messages.removeLast();
    expect(progressHistory(chat, 'Sari'), isEmpty);
  });

  test('profil dari kartu, label Indonesia maupun Inggris', () {
    expect(
        profileFromCard('Nama Lengkap: Sari\n\nUsia, Tinggi & Berat: 24, 158 cm, '
            '49 kg\n\nTempat Tinggal: Kamar kos dekat pasar. Sempit tapi rapi.'),
        {
          'Umur': '24 tahun',
          'Tinggi': '158 cm',
          'Berat': '49 kg',
          'Tempat tinggal': 'Kamar kos dekat pasar',
        });
    expect(profileFromCard('A 31 years old smith.'), {'Umur': '31 tahun'});
    expect(profileFromCard('Kota ini berdiri 400 tahun lalu.'), isEmpty);
  });

  test('bagian progres dipisahkan dari ringkasan', () {
    final s = splitSection(
        'Cerita.\n\n## Status Cerita\n- a\n\n## Progres\nNO_CHANGE', '## Progres');
    expect(s.section, 'NO_CHANGE');
    expect(s.rest, 'Cerita.\n\n## Status Cerita\n- a');
    expect(splitSection('Cerita.', '## Progres'), (rest: 'Cerita.', section: ''));
  });

  test('tidak ditumpangkan bila ada pesan yang tidak tercakup', () {
    final chat = _chat().chat;
    final ls = LiveSheetSettings();
    expect(progressRequest(chat, ls, lastCheckpointAnchor: -1), isNotNull);
    expect(progressRequest(chat, ls, lastCheckpointAnchor: 1), isNull);
    chat.liveSheetEnabled = false;
    expect(progressRequest(chat, ls, lastCheckpointAnchor: -1), isNull);
  });

  test('satu panggilan checkpoint menghasilkan ringkasan dan progres', () async {
    // Binding tes memblokir jaringan, termasuk server lokal ini.
    final blocked = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = blocked);
    final server = await HttpServer.bind('127.0.0.1', 0);
    final bodies = <String>[];
    server.listen((req) async {
      bodies.add(await utf8.decodeStream(req));
      const reply = '$_story\n\n$kStatusMarker\n- Sudah: Sari diangkat.\n\n'
          '$kKnowledgeMarker\n- Raka tahu soal pekerjaan baru.\n\n'
          '$kProgressMarker\nENTITY: Sari\n+ Profile: Pekerjaan: kepala toko';
      req.response.headers.contentType =
          ContentType('text', 'event-stream', charset: 'utf-8');
      req.response.write('data: ${jsonEncode({
            'choices': [
              {
                'delta': {'content': reply}
              }
            ]
          })}\n\ndata: [DONE]\n\n');
      await req.response.close();
    });
    addTearDown(() => server.close(force: true));

    final chat = _chat().chat;
    LiveSheetSnapshot? snap;
    final c = await generateCheckpoint(
      chat: chat,
      provider: ApiProvider(
          id: 'p',
          name: 'p',
          baseUrl: 'http://127.0.0.1:${server.port}/v1',
          apiKey: '',
          model: 'm'),
      settings: ModelSettings(),
      extra: (
        heading: kProgressMarker,
        request: progressRequest(chat, LiveSheetSettings(),
            lastCheckpointAnchor: -1)!,
        onReply: (r, c) => snap = progressFromCheckpoint(chat, r,
            anchorIdx: c.anchorMessageIdx,
            pathHash: c.pathHash,
            contentHash: c.contentHash),
      ),
    );
    expect(bodies, hasLength(1));
    expect(bodies.single, contains('Pekerjaan: penjaga toko'));
    expect(c!.summary, isNot(contains('ENTITY')));
    expect(c.summary, startsWith(_story));
    expect(snap!.anchorMessageId, 'c');
    expect(snap!.entities.single.sections[LiveSheetSection.profile]!.first.text,
        'Pekerjaan: kepala toko');
  });

  testWidgets('layar kecil: isi profil diubah dan dikunci', (tester) async {
    tester.view.physicalSize = const Size(340, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final (:chat, :first) = _chat();
    final store = AppStore(storage: _NoopBackend())..chats.add(chat);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: store,
      child: const MaterialApp(home: ProgressScreen(chatId: 'k')),
    ));
    await tester.tap(find.text('penjaga toko'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'barista');
    await tester.tap(find.byType(Switch));
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    final job = first.entities.single.sections[LiveSheetSection.profile]!.first;
    expect((job.text, job.locked), ('Pekerjaan: barista', true));
    expect(find.text('barista'), findsOneWidget);

    await tester.tap(find.text('Tinggi'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '160 cm');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('160 cm'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1)); // simpan tertunda
  });
}
