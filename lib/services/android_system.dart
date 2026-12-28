import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

const _channel = MethodChannel('pyre/system');

/// Warna benih wallpaper (Material You), atau null bila tidak tersedia.
Future<Color?> readSystemSeed() async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
  try {
    final argb = await _channel.invokeMethod<int>('seed');
    return argb == null ? null : Color(argb);
  } on PlatformException {
    return null;
  } on MissingPluginException {
    return null;
  }
}
