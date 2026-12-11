// The few things only the iPhone itself can do: pick a folder in Files, read a PDF, say how full the phone is,
// and look at a photo with Apple's Vision (see vision.dart).
import 'package:flutter/services.dart';

class Native {
  static const _ch = MethodChannel('tally/native');

  static Future<T?> call<T>(String name, [Object? arg]) async {
    try {
      return await _ch.invokeMethod<T>(name, arg);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }

  /// Opens the Files picker. Returns the folder's path, or null if the user backed out.
  static Future<String?> pickFolder() => call<String>('pickFolder');

  /// Folders picked before, opened again.
  static Future<List<String>> folders() async => (await call<List>('folders'))?.cast<String>() ?? [];

  static Future<void> forget(String path) => call<void>('forget', path);

  /// (total, free) bytes on the device.
  static Future<(int, int)?> storage() async {
    final m = await call<Map>('storage');
    if (m == null) return null;
    return ((m['total'] as num).toInt(), (m['free'] as num).toInt());
  }

  static Future<String> pdfText(String path) async => (await call<String>('pdfText', path)) ?? '';
}
