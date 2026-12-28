import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:pyre/models/models.dart';
import 'package:pyre/screens/prompt_center_screen.dart';
import 'package:pyre/services/age_guard.dart';
import 'package:pyre/services/chat_prompt_builder.dart';
import 'package:pyre/services/creator_build_prompts.dart';
import 'package:pyre/services/creator_schema.dart';
import 'package:pyre/services/prompt_center.dart';
import 'package:pyre/services/prompt_overrides.dart';
import 'package:pyre/state/app_store.dart';
import 'package:pyre/services/store_backend.dart';

class _NoopBackend implements StoreBackend {
  @override
  dynamic noSuchMethod(Invocation i) => Future<void>.value();
}

String _system(Preset? preset) {
  final c = Character(id: 'a', name: 'Sari', description: 'Penjaga warung.');
  return buildChatPrompt(ChatPromptInputs(
    chat: Chat(id: 'c', characterIds: ['a'], characterSnapshots: {
      'a': c
    }, messages: [
      Message(id: 'm', kind: MessageKind.user, variants: ['Halo'], createdAt: 0)
    ]),
    character: c,
    persona: null,
    preset: preset,
    responderId: 'a',
    beatsCap: 0,
    lookupCharacter: (_) => null,
    lookupBook: (_) => null,
    inFlightMessageId: null,
  )).turns.first.content;
}

void main() {
  tearDown(() => promptOverrides = const {});

  test('id unik dan bagian wajib ada di semua teks bawaan', () {
    final all = kPromptGroups.values.expand((g) => g).toList();
    expect(all.map((d) => d.id).toSet(), hasLength(all.length));
    for (final d in all) {
      expect(d.builtIn.trim(), isNotEmpty, reason: d.id);
      expect(missingPromptParts(d, d.builtIn), isEmpty, reason: d.id);
    }
  });

  test('perubahan berlaku di preset bawaan, tersimpan, dan bisa dikembalikan',
      () {
    final store = AppStore(storage: _NoopBackend());
    store.presets = [buildLockedDefaultPreset()];
    store.setPrompt('chat.utama', 'Narasikan {{char}}.');
    expect(store.presets.single.mainPrompt, 'Narasikan {{char}}.');
    expect(ChatSettings.fromJson(store.chatSettings.toJson()).promptOverrides,
        {'chat.utama': 'Narasikan {{char}}.'});

    store.setPrompt('chat.utama', null);
    expect(store.presets.single.mainPrompt, kDefaultMainPrompt);
    expect(store.chatSettings.toJson(), isNot(contains('promptOverrides')));
  });

  test('prompt ingatan memakai tempat simpan yang sudah ada', () {
    final store = AppStore(storage: _NoopBackend());
    for (final id in ['memori.ringkasan', 'memori.sheet', 'memori.sheet.awal']) {
      expect(store.customPrompt(id), isNull, reason: id);
      store.setPrompt(id, 'baru');
      expect(store.customPrompt(id), 'baru', reason: id);
      store.setPrompt(id, '  ');
      expect(store.customPrompt(id), isNull, reason: id);
    }
    expect(store.chatSettings.promptOverrides, isEmpty);
  });

  test('aturan usia selalu terkirim, apa pun prompt dan presetnya', () {
    promptOverrides = {'chat.utama': 'Bebas.', 'kartu.aturan': 'Bebas.'};
    for (final p in [
      null,
      buildLockedDefaultPreset(),
      Preset(id: 'x', name: 'x', mainPrompt: 'Tanpa aturan.'),
    ]) {
      expect(_system(p), contains(kAgeGuard));
    }
    for (final mode in ['character', 'scenario', 'persona', 'edit']) {
      expect(creatorArchitectPrompt(mode: mode), endsWith(kCardAgeGuard));
    }
    final batch = buildBatchTurns(
        mode: CreatorMode.character,
        batchKeys: batchesFor(CreatorMode.character).first,
        transcript: const []);
    expect(batch.first.content, allOf(contains('Bebas.'), endsWith(kCardAgeGuard)));
  });

  testWidgets('mengubah didahului peringatan; bagian hilang diperingatkan',
      (tester) async {
    final store = AppStore(storage: _NoopBackend());
    final def = kPromptGroups['Chat']!.firstWhere((d) => d.id == 'chat.panduan');
    await tester.pumpWidget(ChangeNotifierProvider<AppStore>.value(
      value: store,
      child: MaterialApp(home: PromptEditScreen(def: def)),
    ));
    TextField field() => tester.widget(find.byType(TextField));
    expect(field().readOnly, isTrue);

    await tester.tap(find.widgetWithText(FilledButton, 'Ubah'));
    await tester.pumpAndSettle();
    expect(find.text('Ubah prompt ini?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Ubah').last);
    await tester.pumpAndSettle();
    expect(field().readOnly, isFalse);

    await tester.enterText(find.byType(TextField), 'tanpa penanda');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('{{panduan}}'), findsWidgets);
    expect(store.customPrompt('chat.panduan'), isNull);
    await tester.tap(find.text('Tetap simpan'));
    await tester.pumpAndSettle();
    expect(store.customPrompt('chat.panduan'), 'tanpa penanda');

    await tester.tap(find.byTooltip('Kembalikan ke bawaan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kembalikan'));
    await tester.pumpAndSettle();
    expect(store.customPrompt('chat.panduan'), isNull);
    expect(field().controller!.text, def.builtIn);
    await store.flushPersist();
  });
}
