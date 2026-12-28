import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pyre/models/models.dart';
import 'package:pyre/services/sounds.dart';
import 'package:pyre/services/story_time.dart';
import 'package:pyre/widgets/story_effects.dart';

Chat _chat(List<String> texts) => Chat(id: 'k', characterIds: [
      'c'
    ], messages: [
      for (final (i, t) in texts.indexed)
        Message(id: '$i', kind: MessageKind.char, variants: [t], createdAt: 0),
    ]);

void main() {
  test('hujan dibaca dari narasi terakhir', () {
    expect(isRaining(_chat(['Hujan turun deras di atap seng.'])), isTrue);
    expect(isRaining(_chat(['Gerimis mulai turun.', 'Ia tersenyum.'])), isTrue);
    expect(isRaining(_chat(['Hujan turun.', 'Hujannya baru saja reda.'])),
        isFalse);
    expect(isRaining(_chat(['"Kemarin hujan deras, ya?" tanyanya.'])), isFalse);
    expect(isRaining(_chat(['Bau tanah sehabis hujan.'])), isFalse);
    expect(isRaining(_chat(['Hujan sempat reda, lalu hujan lagi.'])), isTrue);
    expect(isRaining(_chat(['Matahari terik.'])), isFalse);
  });

  test('siang dan sore hening, hujan didahulukan', () {
    expect(backgroundSoundFor(DayPhase.siang, raining: false), isNull);
    expect(backgroundSoundFor(DayPhase.malam, raining: false), 'malam');
    expect(backgroundSoundFor(DayPhase.malam, raining: true), 'hujan');
  });

  test('pengaturan suasana tersimpan; nilai rusak kembali ke bawaan', () {
    expect(UiPrefs().toJson().keys, isNot(contains('ambientSound')));
    final p = UiPrefs.fromJson(
        UiPrefs(ambientSound: false, soundVolume: 0.2).toJson());
    expect((p.ambientSound, p.soundEffects, p.soundVolume), (false, true, 0.2));
    expect(UiPrefs.fromJson({'soundVolume': 'x'}).soundVolume, 0.5);
  });

  testWidgets('waktu berganti: kabar, bunyi, dan suara latar', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final calls = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('pyre/system'), (c) async {
      calls.add('${c.method}:${c.arguments['name']}');
      return null;
    });
    final prefs = UiPrefs();
    Widget at(int minutes) => MaterialApp(
          home: Scaffold(
            body: StoryEffects(
                time: StoryTime('Senin', minutes),
                raining: false,
                prefs: prefs),
          ),
        );
    await tester.pumpWidget(at(17 * 60));
    await tester.pumpWidget(at(17 * 60 + 20)); // masih sore
    expect(calls, ['background:null']);
    await tester.pumpWidget(at(20 * 60));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Senin, malam 20.00'), findsOneWidget);
    expect(calls.skip(1), ['background:malam', 'effect:waktu']);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(calls.last, 'background:null');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(calls.last, 'background:malam');

    prefs.ambientSound = false; // diubah di tempat, seperti di Tampilan
    await tester.pumpWidget(at(20 * 60));
    expect(calls.last, 'background:null');

    await tester.pump(const Duration(seconds: 4));
    await tester.pumpAndSettle();
    expect(find.text('Senin, malam 20.00'), findsNothing);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('hujan bergerak lalu berhenti bersih', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: RainLayer()));
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
