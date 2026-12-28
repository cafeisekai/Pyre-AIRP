import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pyre/models/models.dart';
import 'package:pyre/services/story_time.dart';
import 'package:pyre/widgets/story_sky.dart';

void main() {
  test('parse membaca hari dan jam, menolak jam mustahil', () {
    expect(StoryTime.parse('Senin | 07.25').toString(), 'Senin | 07.25');
    expect(StoryTime.parse('Minggu | 24:10')!.clock, '00.10');
    expect(StoryTime.parse('Senin | 25.00'), isNull);
    expect(StoryTime.parse('Senin | 10.75'), isNull);
    expect(StoryTime.parse('halo'), isNull);
    expect(StoryTime.parse(null), isNull);
  });

  test('bagian hari mengikuti jam', () {
    DayPhase at(String t) => StoryTime.parse('Rabu | $t')!.phase;
    expect(at('04.00'), DayPhase.pagi);
    expect(at('10.29'), DayPhase.pagi);
    expect(at('10.30'), DayPhase.siang);
    expect(at('15.00'), DayPhase.sore);
    expect(at('18.15'), DayPhase.malam);
    expect(at('03.59'), DayPhase.malam);
  });

  test('esok hari melewati akhir pekan; penanggalan sendiri tanpa header', () {
    String note(String now) => timeJumps(StoryTime.parse(now))
        .firstWhere((j) => j.label == 'Esok hari')
        .note;
    expect(note('Minggu | 21.00'), contains('**Senin | 06.30**'));
    expect(note('Hari ke-3 | 21.00'), isNot(contains('**')));
  });

  test('pilihan hari yang sama hanya yang belum lewat', () {
    final l = timeJumps(StoryTime.parse('Senin | 16.00')).map((j) => j.label);
    expect(l, containsAll(['Malam ini', 'Esok hari']));
    expect(l, isNot(contains('Siang ini')));
    expect(timeJumps(null).first.label, 'Esok hari');
  });

  test('of memakai header terbaru dari pesan karakter', () {
    final chat = Chat(id: 'c', characterIds: ['a'], messages: [
      Message(id: '1', kind: MessageKind.char, variants: ['**Senin | 08.00** a']),
      Message(id: '2', kind: MessageKind.user, variants: ['**Rabu | 09.00**']),
    ]);
    expect(StoryTime.of(chat).toString(), 'Senin | 08.00');
  });

  test('cuplikan daftar chat tanpa header waktu dan markup', () {
    expect(chatPreview('**Senin | 07.25**\n\n*Ia menoleh.* "**Hai**"'),
        'Ia menoleh. "Hai"');
  });

  testWidgets('lembar waktu mengembalikan catatan pilihan dan tulisan sendiri',
      (tester) async {
    String? result;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (c) => TextButton(
            onPressed: () async => result =
                await showTimeSheet(c, StoryTime.parse('Senin | 16.00')),
            child: const Text('buka'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Esok hari'));
    await tester.pumpAndSettle();
    expect(result, contains('**Selasa | 06.30**'));

    await tester.tap(find.text('buka'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'dua jam kemudian');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(result, 'Waktu berlanjut: dua jam kemudian');
  });
}
