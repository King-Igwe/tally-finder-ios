// On-device looking: faces (are the eyes open?), the words in a photo, and what a photo shows.
// Uses Apple's own Vision on the iPhone or iPad. Nothing is sent anywhere.
import 'dart:io';
import 'dart:typed_data';

import 'native.dart';

class FaceLook {
  FaceLook(this.count, this.eyesOpen, this.quality);
  final int count;

  /// How open the most closed eye is: height divided by width. About 0.3 open, under 0.13 shut.
  final double eyesOpen;

  /// Apple's score for the faces, 0 to 1. Only meaningful between shots of the same people.
  final double quality;
}

class Vision {
  static bool get available => Platform.isIOS;

  Future<FaceLook?> faces(Uint8List jpg) async {
    if (!available) return null;
    final m = await Native.call<Map>('faces', jpg);
    if (m == null) return null;
    try {
      return FaceLook((m['count'] as num).toInt(), (m['eyes'] as num).toDouble(), (m['quality'] as num).toDouble());
    } catch (_) {
      return null;
    }
  }

  /// The words in a photo and what it shows.
  Future<(String, List<String>)?> read(Uint8List jpg) async {
    if (!available) return null;
    final m = await Native.call<Map>('read', jpg);
    if (m == null) return null;
    try {
      final text = (m['text'] as String).replaceAll(RegExp(r'\s+'), ' ').trim();
      return (text, [for (final l in m['labels'] as List) l.toString()]);
    } catch (_) {
      return null;
    }
  }
}
