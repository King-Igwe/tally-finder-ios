// Where the photos come from: the iPhone's photo library, or a made-up library for trying the app on a PC.
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:image/image.dart' as img;
import 'package:photo_manager/photo_manager.dart';
import 'package:photo_manager_image_provider/photo_manager_image_provider.dart';

import 'models.dart';
import 'native.dart';

enum Access { unknown, all, some, none }

abstract class PhotoSource {
  bool get isDemo;
  Future<Access> askAccess();

  /// What is allowed already, without asking.
  Future<Access> checkAccess();
  Future<void> openSettings();
  /// [onStep] is told how many have been counted so far, out of how many.
  Future<List<Photo>> list({void Function(int done, int total)? onStep});
  Future<Uint8List?> thumb(Photo p, int px);
  Future<int> sizeOf(Photo p);

  /// Asks iOS to delete; returns the ids that really went.
  Future<List<String>> delete(List<Photo> photos);

  /// Makes a smaller copy and saves it beside the original. The original is left alone.
  /// Videos: [size] '1080', '720' or 'same'; [start]/[end] keep only that part. Photos: [size] 'same' or 'half'.
  Future<Shrunk> shrink(Photo p, {required String size, double? start, double? end});

  /// How far the video being shrunk has got, 0 to 1 (below 0: not known).
  Future<double> shrinkProgress();
  Widget image(Photo p, {required int px, BoxFit fit = BoxFit.cover});
}

PhotoSource defaultSource() => (Platform.isIOS || Platform.isAndroid || Platform.isMacOS) ? LibrarySource() : DemoSource();

class LibrarySource implements PhotoSource {
  @override
  bool get isDemo => false;

  @override
  Future<Access> askAccess() async {
    final s = await PhotoManager.requestPermissionExtend();
    if (s == PermissionState.authorized) return Access.all;
    if (s == PermissionState.limited) return Access.some;
    return Access.none;
  }

  @override
  Future<Access> checkAccess() async {
    try {
      final s = await PhotoManager.getPermissionState(requestOption: const PermissionRequestOption());
      if (s == PermissionState.authorized) return Access.all;
      if (s == PermissionState.limited) return Access.some;
      if (s == PermissionState.notDetermined) return Access.unknown;
      return Access.none;
    } catch (_) {
      return Access.unknown;
    }
  }

  @override
  Future<void> openSettings() => PhotoManager.openSetting();

  @override
  Future<List<Photo>> list({void Function(int done, int total)? onStep}) async {
    final paths = await PhotoManager.getAssetPathList(onlyAll: true, type: RequestType.common);
    if (paths.isEmpty) return [];
    final all = paths.first;
    final total = await all.assetCountAsync;
    onStep?.call(0, total);
    final out = <Photo>[];
    for (var start = 0; start < total; start += 200) {
      final page = await all.getAssetListRange(start: start, end: math.min(total, start + 200));
      for (final a in page) {
        if (a.type != AssetType.image && a.type != AssetType.video) continue;
        out.add(Photo(
          id: a.id,
          taken: a.createDateTime,
          width: a.width,
          height: a.height,
          isVideo: a.type == AssetType.video,
          seconds: a.duration,
          isScreenshot: a.type == AssetType.image && (a.subtype & 4) != 0,
          favourite: a.isFavorite,
          modified: a.modifiedDateSecond ?? 0,
          handle: a,
        ));
      }
      onStep?.call(math.min(total, start + 200), total);
    }
    return out;
  }

  @override
  Future<Uint8List?> thumb(Photo p, int px) async {
    try {
      return await (p.handle as AssetEntity)
          .thumbnailDataWithSize(ThumbnailSize(px, px), quality: 85, format: ThumbnailFormat.jpeg)
          .timeout(const Duration(seconds: 12), onTimeout: () => null);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<int> sizeOf(Photo p) async {
    try {
      return await (p.handle as AssetEntity).fileSize.timeout(const Duration(seconds: 6), onTimeout: () => 0);
    } catch (_) {
      return 0;
    }
  }

  @override
  Future<List<String>> delete(List<Photo> photos) => PhotoManager.editor.deleteWithIds([for (final p in photos) p.id]);

  @override
  Future<Shrunk> shrink(Photo p, {required String size, double? start, double? end}) => p.isVideo
      ? Native.shrinkVideo(p.id, size: size, bytes: p.bytes, start: start, end: end)
      : Native.shrinkPhoto(p.id,
          maxSide: size == 'half' ? math.max(p.width, p.height) ~/ 2 : 0, quality: size == 'half' ? 0.7 : 0.6, bytes: p.bytes);

  @override
  Future<double> shrinkProgress() => Native.shrinkProgress();

  @override
  Widget image(Photo p, {required int px, BoxFit fit = BoxFit.cover}) => AssetEntityImage(
        p.handle as AssetEntity,
        isOriginal: false,
        thumbnailSize: ThumbnailSize.square(px),
        fit: fit,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const ColoredBox(color: Color(0xFF23344D)),
      );
}

/// A small pretend library, so every screen can be tried without an iPhone.
class DemoSource implements PhotoSource {
  @override
  bool get isDemo => true;

  @override
  Future<Access> askAccess() async => Access.all;

  @override
  Future<Access> checkAccess() async => Access.all;

  @override
  Future<void> openSettings() async {}

  final _gone = <String>{};
  List<Photo>? _made;

  @override
  Future<List<Photo>> list({void Function(int done, int total)? onStep}) async {
    _made ??= _build();
    return [
      for (final p in _made!)
        if (!_gone.contains(p.id)) p
    ];
  }

  @override
  Future<Uint8List?> thumb(Photo p, int px) async => p.demoBytes;

  @override
  Future<int> sizeOf(Photo p) async => p.bytes;

  @override
  Future<List<String>> delete(List<Photo> photos) async {
    _gone.addAll(photos.map((p) => p.id));
    return [for (final p in photos) p.id];
  }

  // The sample library only pretends: it reports a smaller size and saves nothing.
  @override
  Future<Shrunk> shrink(Photo p, {required String size, double? start, double? end}) async {
    var part = 1.0;
    if (start != null && end != null && p.seconds > 0) part = ((end - start) / p.seconds).clamp(0.02, 1.0);
    final keep = switch (size) { '720' => 0.3, 'half' => 0.35, 'same' => p.isVideo ? 1.0 : 0.6, _ => 0.5 };
    return Shrunk(id: 'smaller-${p.id}', bytes: (p.bytes * keep * part).round());
  }

  @override
  Future<double> shrinkProgress() async => -1;

  @override
  Widget image(Photo p, {required int px, BoxFit fit = BoxFit.cover}) =>
      Image.memory(p.demoBytes!, fit: fit, gaplessPlayback: true);

  List<Photo> _build() {
    final now = DateTime.now();
    final out = <Photo>[];
    var n = 0;
    Photo add(Uint8List bytes, DateTime when, int size,
        {bool video = false, int secs = 0, bool shot = false, bool fav = false, int faces = -1, double eyes = 1, String text = '', List<String> labels = const []}) {
      final p = Photo(
        id: 'demo${n++}',
        taken: when,
        width: shot ? 1170 : 3024,
        height: shot ? 2532 : 4032,
        isVideo: video,
        seconds: secs,
        isScreenshot: shot,
        favourite: fav,
        demoBytes: bytes,
      )
        ..bytes = size
        ..faces = faces
        ..eyesOpen = eyes
        ..text = text
        ..labels = labels
        ..read = true;
      out.add(p);
      return p;
    }

    final d1 = DateTime(now.year, now.month, now.day, 14, 12).subtract(const Duration(days: 6));
    add(demoScene(0), d1, 3400000, faces: 2, labels: ['person', 'sky', 'grass']);
    add(demoScene(0, finger: true), d1.add(const Duration(seconds: 2)), 3300000, faces: 2, labels: ['person', 'sky']);
    add(demoScene(0, blur: 5), d1.add(const Duration(seconds: 5)), 2900000, faces: 2, labels: ['person', 'sky']);
    add(demoScene(0, shift: 2), d1.add(const Duration(seconds: 8)), 3350000, faces: 2, eyes: 0.08, labels: ['person', 'sky']);

    final d2 = d1.subtract(const Duration(days: 3, hours: 2));
    add(demoScene(1), d2, 2800000, labels: ['beach', 'sea', 'sky']);
    add(demoScene(1, shift: 3), d2.add(const Duration(seconds: 3)), 2750000, labels: ['beach', 'sea']);
    add(demoScene(1, blur: 4), d2.add(const Duration(seconds: 6)), 2500000, labels: ['beach', 'sea']);

    final d3 = d1.subtract(const Duration(days: 11));
    add(demoScene(2), d3, 3100000, labels: ['food', 'table']);
    add(demoScene(2, shift: 2), d3.add(const Duration(seconds: 4)), 3050000, labels: ['food', 'table']);

    final e1 = demoScene(3);
    add(e1, d1.subtract(const Duration(days: 20)), 2100000, labels: ['flower', 'plant']);
    add(e1, d1.subtract(const Duration(days: 19)), 2100000, labels: ['flower', 'plant']);
    final e2 = demoScene(4);
    add(e2, d1.subtract(const Duration(days: 44)), 1800000, labels: ['car', 'road']);
    add(e2, d1.subtract(const Duration(days: 40)), 1800000, labels: ['car', 'road']);
    add(e2, d1.subtract(const Duration(days: 12)), 1800000, labels: ['car', 'road']);

    const shots = [
      'Tesco receipt total 23.40 card payment',
      'Train ticket London to Leeds 09:15',
      'Wi-Fi password for the flat',
      'Boarding pass seat 14C',
      'Receipt pharmacy 8.99',
    ];
    for (var i = 0; i < shots.length; i++) {
      add(demoShot(i), now.subtract(Duration(days: 40 + i * 37)), 900000 + i * 150000,
          shot: true, text: shots[i], labels: ['screenshot', 'text']);
    }
    add(demoShot(7), now.subtract(const Duration(days: 3)), 800000, shot: true, text: 'Map directions', labels: ['map']);

    add(demoScene(5, blur: 9), d1.subtract(const Duration(days: 2)), 2200000, labels: ['room']);
    add(demoScene(6, dark: true), d1.subtract(const Duration(days: 5)), 1500000, labels: ['night']);

    add(demoScene(7), d1.subtract(const Duration(days: 30)), 1200000000, video: true, secs: 612, labels: ['video']);
    add(demoScene(8), d1.subtract(const Duration(days: 90)), 640000000, video: true, secs: 325, labels: ['video']);
    add(demoScene(9), d1.subtract(const Duration(days: 200)), 310000000, video: true, secs: 148, labels: ['video']);
    add(demoScene(10), d1.subtract(const Duration(days: 8)), 95000000, video: true, secs: 41, labels: ['video']);

    for (var i = 0; i < 6; i++) {
      add(demoScene(11 + i), d1.subtract(Duration(days: 14 + i * 9, hours: i)), 2600000 + i * 90000,
          fav: i == 0, labels: const ['dog', 'tree', 'city', 'cake', 'mountain', 'cat'].sublist(i, i + 1));
    }
    return out;
  }
}

img.Color _c(int v) => img.ColorRgb8((v >> 16) & 255, (v >> 8) & 255, v & 255);

/// A drawn "photo". The same [kind] gives the same scene; the options spoil it in the ways real photos get spoiled.
Uint8List demoScene(int kind, {int shift = 0, int blur = 0, bool finger = false, bool dark = false}) {
  const w = 300, h = 400;
  final rnd = math.Random(kind * 7919 + 3);
  final im = img.Image(width: w, height: h);
  const skies = [0xbcd9f2, 0xf2d9bc, 0xe9e4da, 0xd6ecd2, 0xc9cfd8, 0xd8c7e8, 0x22283a, 0xbfe3ea, 0xf0c6b0, 0xcfd9b8, 0xb9c8f0];
  const lands = [0x86bb8f, 0xe8d39a, 0x8a6f5a, 0x5f9f72, 0x6b7280, 0x9a8ab8, 0x2f3a4f, 0x4f9aa8, 0xb9785f, 0x7f9a4f, 0x5f78b8];
  const coats = [0xe4572e, 0x0b6bcb, 0xf2c14e, 0xc2185b, 0x2e7d32, 0x6a4fd0, 0x8a8f9c, 0xef6c00, 0x00838f, 0xad1457, 0x455a64];
  final k = kind % skies.length;
  img.fill(im, color: _c(skies[k]));
  final horizon = 180 + rnd.nextInt(90);
  img.fillRect(im, x1: 0, y1: horizon, x2: w - 1, y2: h - 1, color: _c(lands[k]));
  img.fillCircle(im, x: 40 + rnd.nextInt(220), y: 40 + rnd.nextInt(60), radius: 22 + rnd.nextInt(14), color: _c(0xffe7a3));
  // Speckle, so a sharp picture has fine detail like a real one.
  for (var i = 0; i < 900; i++) {
    final x = rnd.nextInt(w - 4), y = rnd.nextInt(h - 4);
    final base = y >= horizon ? lands[k] : skies[k];
    final d = rnd.nextInt(50) - 25;
    int ch(int s) => (((base >> s) & 255) + d).clamp(0, 255);
    img.fillRect(im, x1: x, y1: y, x2: x + 1 + rnd.nextInt(3), y2: y + 1 + rnd.nextInt(3), color: img.ColorRgb8(ch(16), ch(8), ch(0)));
  }
  for (var i = 0; i < 3 + kind % 3; i++) {
    final x = 20 + rnd.nextInt(w - 40), s = 14 + rnd.nextInt(30);
    img.fillRect(im, x1: x, y1: horizon - s * 2, x2: x + s, y2: horizon + 6, color: _c(lands[(k + 3 + i) % lands.length]));
  }
  final px = 90 + rnd.nextInt(110) + shift, py = 215 + rnd.nextInt(30);
  img.fillRect(im, x1: px - 52, y1: py + 44, x2: px + 52, y2: h - 1, color: _c(coats[k]));
  img.fillCircle(im, x: px, y: py, radius: 34, color: _c(0xf0c9a4));
  img.fillRect(im, x1: px - 32, y1: py - 36, x2: px + 32, y2: py - 16, color: _c(0x3a2a22));
  img.fillCircle(im, x: px - 12, y: py + 4, radius: 3, color: _c(0x2a1d18));
  img.fillCircle(im, x: px + 12, y: py + 4, radius: 3, color: _c(0x2a1d18));
  var out = im;
  if (blur > 0) out = img.gaussianBlur(out, radius: blur);
  if (finger) img.fillCircle(out, x: 20, y: h - 10, radius: 120, color: _c(0xdfa27d));
  if (dark) {
    for (final p in out) {
      p
        ..r = p.r * 0.12
        ..g = p.g * 0.12
        ..b = p.b * 0.14;
    }
  }
  return img.encodeJpg(out, quality: 88);
}

/// A drawn "screenshot": a white page with lines of text-like bars.
Uint8List demoShot(int kind) {
  const w = 234, h = 506;
  final rnd = math.Random(kind * 31 + 5);
  final im = img.Image(width: w, height: h);
  img.fill(im, color: _c(0xffffff));
  img.fillRect(im, x1: 0, y1: 0, x2: w - 1, y2: 54, color: _c(const [0x0b6bcb, 0x1f8a4c, 0x7a4fd0, 0xb26a00][kind % 4]));
  var y = 76;
  while (y < h - 40) {
    final len = 60 + rnd.nextInt(150);
    img.fillRect(im, x1: 16, y1: y, x2: 16 + len, y2: y + 7, color: _c(rnd.nextBool() ? 0x2a3444 : 0x8792a2));
    y += 16 + rnd.nextInt(18);
  }
  return img.encodePng(im);
}
