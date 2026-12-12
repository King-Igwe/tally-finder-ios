// The few things only the iPhone itself can do: pick a folder in Files, read a PDF, say how full the phone is,
// and look at a photo with Apple's Vision (see vision.dart).
import 'package:flutter/services.dart';

/// What came of trying to make a smaller copy.
class Shrunk {
  const Shrunk({this.id = '', this.bytes = 0, this.skipped = false, this.error = ''});
  final String id; // the new item in Photos
  final int bytes; // its size
  final bool skipped; // it would not have been clearly smaller, so nothing was saved
  final String error;
  bool get ok => error.isEmpty && !skipped;

  factory Shrunk.from(Map? m) {
    if (m == null) return const Shrunk(error: 'This only works on the iPhone or iPad.');
    return Shrunk(
      id: (m['id'] as String?) ?? '',
      bytes: (m['bytes'] as num?)?.toInt() ?? 0,
      skipped: m['skipped'] == true,
      error: (m['error'] as String?) ?? '',
    );
  }
}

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

  /// Makes a smaller copy of a video in Photos. [size] is '1080', '720' or 'same' (cut only).
  static Future<Shrunk> shrinkVideo(String id, {required String size, required int bytes, double? start, double? end}) async =>
      Shrunk.from(await call<Map>('shrinkVideo', {'id': id, 'size': size, 'bytes': bytes, 'start': ?start, 'end': ?end}));

  /// Makes a lighter copy of a photo in Photos. [maxSide] caps the longer edge (0 keeps the size).
  static Future<Shrunk> shrinkPhoto(String id, {required int maxSide, required double quality, required int bytes}) async =>
      Shrunk.from(await call<Map>('shrinkPhoto', {'id': id, 'maxSide': maxSide, 'quality': quality, 'bytes': bytes}));

  /// How far the video being shrunk has got, 0 to 1. Below 0 when none is running.
  static Future<double> shrinkProgress() async => (await call<num>('shrinkProgress'))?.toDouble() ?? -1;
}
