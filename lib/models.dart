import 'dart:typed_data';

/// One photo or video in the library.
class Photo {
  Photo({
    required this.id,
    required this.taken,
    required this.width,
    required this.height,
    this.isVideo = false,
    this.seconds = 0,
    this.isScreenshot = false,
    this.favourite = false,
    this.modified = 0,
    this.handle,
    this.demoBytes,
  });

  final String id;
  final DateTime taken;
  final int width;
  final int height;
  final bool isVideo;
  final int seconds;
  final bool isScreenshot;
  final bool favourite;

  /// Seconds since 1970 of the last change; a cached check is only reused while this matches.
  final int modified;

  /// The photo library's own object (an AssetEntity on iPhone); null in the demo.
  final Object? handle;

  /// Picture bytes for the demo library.
  final Uint8List? demoBytes;

  /// Size on the device in bytes. -1 = not read yet.
  int bytes = -1;

  // Quick look (every photo).
  bool looked = false;
  int dhash = 0;
  Uint8List? sig; // 4x4 mean colours, 48 bytes
  double sharp = 0;
  double bright = 0;

  // Closer look (photos in a group of similar ones).
  bool checked = false;
  double sharp2 = 0;
  Uint8List? cells; // 8x8 cells, 4 bytes each: detail, r, g, b
  int faces = -1; // -1 = not looked for
  double eyesOpen = 1; // how open the most closed eye is (see vision.dart)
  double smile = 0; // Apple's score for the faces, 0 to 1
  bool blocked = false;

  // For search.
  bool read = false;
  String text = '';
  List<String> labels = const [];

  Map<String, dynamic> toCache() => {
        'm': modified,
        if (bytes >= 0) 'b': bytes,
        if (looked) ...{
          'h': dhash.toRadixString(16),
          's': sharp,
          'l': bright,
          if (sig != null) 'g': String.fromCharCodes(sig!.map((v) => 48 + (v >> 2))),
        },
        if (faces >= 0) ...{'f': faces, 'e': eyesOpen, 'j': smile},
        if (read) ...{'t': text, 'k': labels},
      };

  void fromCache(Map<String, dynamic> c) {
    if (c['m'] != modified) return;
    if (c['b'] is int) bytes = c['b'] as int;
    if (c['h'] is String) {
      dhash = BigInt.parse(c['h'] as String, radix: 16).toSigned(64).toInt();
      sharp = (c['s'] as num?)?.toDouble() ?? 0;
      bright = (c['l'] as num?)?.toDouble() ?? 0;
      final g = c['g'];
      if (g is String && g.length == 48) {
        sig = Uint8List.fromList(g.codeUnits.map((u) => ((u - 48) << 2).clamp(0, 255)).toList());
      }
      looked = sig != null;
    }
    if (c['f'] is int) {
      faces = c['f'] as int;
      eyesOpen = (c['e'] as num?)?.toDouble() ?? 1;
      smile = (c['j'] as num?)?.toDouble() ?? 0;
    }
    if (c['t'] is String) {
      text = c['t'] as String;
      labels = (c['k'] as List?)?.cast<String>() ?? const [];
      read = true;
    }
  }
}

/// What Tally thinks of one photo inside a group.
class Verdict {
  Verdict({
    required this.sharpOk,
    required this.eyesOk,
    required this.clearOk,
    required this.lightOk,
    required this.score,
    required this.note,
  });
  final bool sharpOk;
  final bool? eyesOk; // null = no faces in this group
  final bool clearOk;
  final bool lightOk;
  final double score;
  String note;
}

/// Photos that are almost the same.
class PhotoGroup {
  PhotoGroup(this.photos);
  final List<Photo> photos;
  bool judged = false;
  int best = 0;
  List<Verdict> verdicts = const [];
  bool get hasFaces => photos.any((p) => p.faces > 0);
}

enum Kind { similar, videos, exact, screenshots, blurry, files }

/// A file in a folder the user picked.
class FileItem {
  FileItem(this.path, this.name, this.folder, this.bytes, this.modified);
  final String path;
  final String name;
  final String folder; // shown under the name
  final int bytes;
  final DateTime modified;
  String text = ''; // words read from the file, for search and matching
}

enum Match { exact, sameWords, almost }

/// Files with the same content.
class FileGroup {
  FileGroup(this.match, this.files);
  final Match match;
  final List<FileItem> files;
}

String sizeText(int bytes) {
  if (bytes < 0) bytes = 0;
  if (bytes >= 1000 * 1000 * 1000) {
    final g = bytes / 1e9;
    return '${g >= 10 ? g.toStringAsFixed(0) : g.toStringAsFixed(1)} GB';
  }
  if (bytes >= 1000 * 1000) return '${(bytes / 1e6).toStringAsFixed(bytes >= 1e7 ? 0 : 1)} MB';
  if (bytes >= 1000) return '${(bytes / 1e3).toStringAsFixed(0)} KB';
  return '$bytes bytes';
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String dateText(DateTime d, {bool time = false, bool year = false}) {
  final t = time ? ', ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}' : '';
  final y = year || d.year != DateTime.now().year ? ' ${d.year}' : '';
  return '${d.day} ${_months[d.month - 1]}$y$t';
}

String countText(int n) {
  final s = n.toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}
