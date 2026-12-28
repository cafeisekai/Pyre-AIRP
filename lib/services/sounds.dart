// Bunyi dan suara latar chat. Pemutarnya ada di Sounds.kt; di luar Android
// panggilannya tidak melakukan apa-apa.

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../models/models.dart';
import 'story_time.dart';

const _channel = MethodChannel('pyre/system');

Future<void> _call(String method, String? name, double volume) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
  try {
    await _channel.invokeMethod<void>(method, {'name': name, 'volume': volume});
  } on PlatformException catch (e) {
    debugPrint('[Suara] $e');
  } on MissingPluginException {
    // Tidak ada pemutar (tes).
  }
}

Future<void> playEffect(String name, double volume) =>
    _call('effect', name, volume);

/// [name] null = hentikan.
Future<void> setBackgroundSound(String? name, double volume) =>
    _call('background', name, volume);

final _rain = RegExp(r'\b(hujan|gerimis)', caseSensitive: false);
final _rainEnds = RegExp(
    r'\b(hujan|gerimis)\w*\s+(\w+\s+){0,2}(reda|berhenti|usai|selesai)'
    r'|\b(sehabis|setelah|selepas|bekas|sisa|tidak|tak|tanpa|kalau|jika|musim)\s+(hujan|gerimis)',
    caseSensitive: false);

/// PURE. Apakah adegan sekarang sedang hujan, dibaca dari narasi (bukan
/// dialog) beberapa pesan terakhir. Penyebutan terakhir yang menentukan.
bool isRaining(Chat chat) {
  final messages = chat.messages;
  for (var i = messages.length - 1; i >= 0 && i > messages.length - 7; i--) {
    if (messages[i].kind == MessageKind.system) continue;
    final text =
        messages[i].text.replaceAll(RegExp(r'["“][^"”\n]*["”]'), ' ');
    final last = _rain.allMatches(text).lastOrNull;
    if (last == null) continue;
    return !_rainEnds.allMatches(text).any((m) => m.end >= last.end);
  }
  return false;
}

/// PURE. Suara latar untuk adegan, atau null bila sebaiknya hening.
String? backgroundSoundFor(DayPhase? phase, {required bool raining}) => raining
    ? 'hujan'
    : switch (phase) {
        DayPhase.malam => 'malam',
        DayPhase.pagi => 'pagi',
        _ => null,
      };
