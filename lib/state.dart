// Everything the app knows: the photos, what was found, and what the user has marked for deleting.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'analysis.dart';
import 'files.dart';
import 'library.dart';
import 'models.dart';
import 'native.dart';
import 'vision.dart';

/// What a round of shrinking did.
class ShrinkReport {
  final List<Photo> made = []; // originals that now have a smaller copy
  int before = 0, after = 0; // bytes of those originals, and of their copies
  int skipped = 0, failed = 0;
  String why = '';
  int get saved => before - after;
}

class DeleteResult {
  DeleteResult(this.photos, this.files, this.bytes, this.refused);
  final int photos;
  final int files;
  final int bytes;

  /// The user said no to the iPhone's own question.
  final bool refused;
}

class Found {
  Found.photo(Photo this.photo) : file = null, snippet = '';
  Found.file(FileItem this.file, this.snippet) : photo = null;
  final Photo? photo;
  final FileItem? file;
  final String snippet;
}

class AppState extends ChangeNotifier {
  AppState(this.source, {this.background = true, this.storeDir});

  final PhotoSource source;

  /// False in tests: no isolates, no saving.
  final bool background;
  final String? storeDir;
  final vision = Vision();

  Access access = Access.unknown;
  bool ready = false;
  List<Photo> photos = [];

  bool scanning = false;
  int scanDone = 0, scanTotal = 0;

  /// While the library is still being counted, before the looking starts.
  int listDone = 0, listTotal = 0;
  bool listing = false;

  List<PhotoGroup> similar = [];
  List<List<Photo>> exact = [];
  List<Photo> videos = [], screenshots = [], blurry = [];

  /// Photo ids and file paths marked for deleting. Nothing goes until the Review screen.
  final Set<String> basket = {};
  final Set<String> fileBasket = {};

  /// Groups the user has been through (first photo's id), and screens opened once.
  final Set<String> confirmed = {};
  final Set<Kind> visited = {};

  int diskTotal = 0, diskFree = 0;

  List<String> folders = [];
  List<FileItem> files = [];
  List<FileGroup> fileGroups = [];
  bool scanningFiles = false;
  int filesRead = 0, filesToRead = 0;

  /// 'system', 'white', 'dark', 'midnight' or 'teal'.
  String theme = 'system';

  bool readForSearch = true;
  int readDone = 0, readTotal = 0;
  bool reading = false;

  final _byId = <String, Photo>{};
  final _kind = <String, Kind>{};
  Map<String, dynamic> _cache = {};
  String? _dir;
  var _run = 0;
  var _dirty = 0;
  final _first = <PhotoGroup>[];

  Photo? photo(String id) => _byId[id];

  // ---------------------------------------------------------------- start

  Future<void> init() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      readForSearch = prefs.getBool('readForSearch') ?? true;
      theme = prefs.getString('theme') ?? 'system';
    } catch (_) {}
    if (background) {
      try {
        _dir = storeDir ?? (await getApplicationSupportDirectory()).path;
        await Directory(_dir!).create(recursive: true);
        final f = File('$_dir/photos.json');
        if (await f.exists()) _cache = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
      } catch (_) {
        _cache = {};
      }
    }
    await refreshDisk();
    if (source.isDemo) {
      access = Access.all;
      try {
        folders = [await makeDemoFolder()];
      } catch (_) {}
    } else {
      access = await source.checkAccess();
      folders = await Native.folders();
    }
    ready = true;
    notifyListeners();
    if (access == Access.all || access == Access.some) unawaited(scan());
    if (folders.isNotEmpty) unawaited(scanFiles());
  }

  Future<void> refreshDisk() async {
    final s = await Native.storage();
    if (s != null) {
      diskTotal = s.$1;
      diskFree = s.$2;
    }
  }

  Future<void> allow() async {
    access = await source.askAccess();
    notifyListeners();
    if (access == Access.all || access == Access.some) await scan();
  }

  Future<void> setTheme(String id) async {
    theme = id;
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setString('theme', id);
    } catch (_) {}
  }

  Future<void> setReadForSearch(bool on) async {
    readForSearch = on;
    notifyListeners();
    try {
      (await SharedPreferences.getInstance()).setBool('readForSearch', on);
    } catch (_) {}
    if (on && !scanning) unawaited(_readLoop(_run));
  }

  // ---------------------------------------------------------------- photos

  /// Runs [job] on a background worker. [job] must be a top-level function: a closure made inside this class would
  /// drag the whole app state along with it, which the worker refuses. If the worker fails, the job runs here instead.
  Future<R> _work<M, R>(R Function(M) job, M input) async {
    if (background) {
      try {
        return await compute(job, input);
      } catch (e) {
        problem = 'Background worker: $e';
      }
    }
    return job(input);
  }

  /// What went wrong, if anything did. Shown on the home screen so a fault is never silent.
  String problem = '';

  Future<void> scan() async {
    final mine = _run + 1;
    try {
      await _scan();
    } catch (e) {
      if (mine != _run) return;
      problem = 'Looking through photos stopped: $e';
      _regroup();
      scanning = false;
      listing = false;
      notifyListeners();
    }
  }

  Future<void> _scan() async {
    final run = ++_run;
    scanning = true;
    scanDone = 0;
    scanTotal = 0;
    listing = true;
    listDone = 0;
    listTotal = 0;
    notifyListeners();
    try {
      photos = await source.list(onStep: (d, t) {
        if (run != _run) return;
        listDone = d;
        listTotal = t;
        notifyListeners();
      });
    } catch (e) {
      photos = [];
      problem = 'Could not list photos: $e';
    }
    if (run != _run) return;
    listing = false;
    photos.sort((a, b) => b.taken.compareTo(a.taken));
    _byId
      ..clear()
      ..addEntries(photos.map((p) => MapEntry(p.id, p)));
    for (final p in photos) {
      final c = _cache[p.id];
      if (c is Map<String, dynamic>) p.fromCache(c);
    }
    basket.removeWhere((id) => !_byId.containsKey(id));
    final todo = [
      for (final p in photos)
        if (p.bytes < 0 || (!p.isVideo && !p.looked)) p
    ];
    scanTotal = photos.length;
    scanDone = photos.length - todo.length;
    _regroup();
    notifyListeners();
    unawaited(_deepLoop(run));

    const batch = 24;
    var sinceGroup = 0;
    for (var i = 0; i < todo.length; i += batch) {
      if (run != _run) return;
      final part = todo.sublist(i, i + batch > todo.length ? todo.length : i + batch);
      final sizes = Future.wait([for (final p in part) p.bytes >= 0 ? Future.value(p.bytes) : source.sizeOf(p)]);
      final thumbs = await Future.wait([for (final p in part) p.isVideo || p.looked ? Future<Uint8List?>.value() : source.thumb(p, 160)]);
      final looks = thumbs.every((t) => t == null) ? List<Quick?>.filled(part.length, null) : await _work(quickLookAll, thumbs);
      final sz = await sizes;
      if (run != _run) return;
      for (var k = 0; k < part.length; k++) {
        final p = part[k];
        p.bytes = sz[k];
        final q = looks[k];
        if (q != null) {
          p
            ..dhash = q.dhash
            ..sig = q.sig
            ..sharp = q.sharp
            ..bright = q.bright
            ..looked = true;
        }
        _remember(p);
      }
      scanDone += part.length;
      sinceGroup += part.length;
      if (sinceGroup >= 1200) {
        sinceGroup = 0;
        _regroup();
        unawaited(_save());
      }
      notifyListeners();
    }
    if (run != _run) return;
    _regroup();
    scanning = false;
    notifyListeners();
    await _save();
  }

  void _remember(Photo p) {
    if (source.isDemo) return;
    _cache[p.id] = p.toCache();
    _dirty++;
  }

  Future<void> _save() async {
    if (!background || _dir == null || _dirty == 0 || source.isDemo) return;
    _dirty = 0;
    try {
      final tmp = File('$_dir/photos.json.tmp');
      await tmp.writeAsString(jsonEncode(_cache));
      await tmp.rename('$_dir/photos.json');
    } catch (_) {}
  }

  void _regroup() {
    exact = exactGroups(photos);
    final extras = {
      for (final g in exact)
        for (final p in g.skip(1)) p.id
    };
    final old = {for (final g in similar) g.photos.map((p) => p.id).join('|'): g};
    similar = [
      for (final g in similarGroups(photos, skip: extras)) old[g.photos.map((p) => p.id).join('|')] ?? g
    ];
    for (final g in similar) {
      if (!g.judged) judge(g);
    }
    final inGroup = {
      for (final g in similar)
        for (final p in g.photos) p.id
    };
    final monthAgo = DateTime.now().subtract(const Duration(days: 30));
    videos = [
      for (final p in photos)
        if (p.isVideo && p.bytes >= 20 * 1000 * 1000) p
    ]..sort((a, b) => b.bytes.compareTo(a.bytes));
    screenshots = [
      for (final p in photos)
        if (p.isScreenshot && p.taken.isBefore(monthAgo) && !extras.contains(p.id)) p
    ];
    blurry = [
      for (final p in photos)
        if ((isBlurry(p) || isDark(p)) && !p.favourite && !inGroup.contains(p.id) && !extras.contains(p.id)) p
    ];
    _kind.clear();
    for (final p in blurry) {
      _kind[p.id] = Kind.blurry;
    }
    for (final p in screenshots) {
      _kind[p.id] = Kind.screenshots;
    }
    for (final p in videos) {
      _kind[p.id] = Kind.videos;
    }
    for (final id in extras) {
      _kind[id] = Kind.exact;
    }
    for (final id in inGroup) {
      _kind[id] = Kind.similar;
    }
  }

  /// Look at this group before the others (the user has it on screen).
  void lookFirst(PhotoGroup g) {
    _first
      ..remove(g)
      ..insert(0, g);
  }

  bool _needsLook(PhotoGroup g) =>
      g.photos.any((p) => !p.checked) || (Vision.available && g.photos.any((p) => p.faces < 0));

  Future<void> _deepLoop(int run) async {
    while (run == _run) {
      PhotoGroup? g;
      while (_first.isNotEmpty && g == null) {
        final f = _first.removeAt(0);
        if (_needsLook(f)) g = f;
      }
      g ??= similar.cast<PhotoGroup?>().firstWhere((x) => _needsLook(x!), orElse: () => null);
      if (g == null) {
        if (!scanning) break;
        await Future<void>.delayed(const Duration(milliseconds: 700));
        continue;
      }
      final ps = g.photos;
      final thumbs = await Future.wait([for (final p in ps) p.checked ? Future<Uint8List?>.value() : source.thumb(p, 384)]);
      if (thumbs.any((t) => t != null)) {
        final deep = await _work(deepLookAll, thumbs);
        for (var i = 0; i < ps.length; i++) {
          final d = deep[i];
          if (d != null) {
            ps[i]
              ..sharp2 = d.sharp
              ..cells = d.cells;
          } else if (!ps[i].checked) {
            ps[i].sharp2 = ps[i].sharp;
          }
          ps[i].checked = true;
        }
      } else {
        for (final p in ps) {
          p.checked = true;
        }
      }
      if (Vision.available) {
        for (final p in ps) {
          if (p.faces >= 0 || run != _run) continue;
          final jpg = await source.thumb(p, 1024);
          final f = jpg == null ? null : await vision.faces(jpg);
          p.faces = f?.count ?? 0;
          p.eyesOpen = f?.eyesOpen ?? 1;
          p.smile = f?.quality ?? 0;
          _remember(p);
        }
      } else {
        for (final p in ps) {
          if (p.faces < 0) p.faces = 0;
        }
      }
      if (run != _run) return;
      judge(g);
      notifyListeners();
    }
    if (run == _run) {
      await _save();
      unawaited(_readLoop(run));
    }
  }

  /// Reads the words in each photo, newest first, so Search can find them. Stops when the switch is off.
  Future<void> _readLoop(int run) async {
    if (reading || !Vision.available) {
      _countRead();
      return;
    }
    reading = true;
    try {
      for (final p in List.of(photos)) {
        if (run != _run || !readForSearch) break;
        if (p.isVideo || p.read) continue;
        final jpg = await source.thumb(p, 1024);
        final r = jpg == null ? null : await vision.read(jpg);
        p
          ..text = r?.$1 ?? ''
          ..labels = r?.$2 ?? const []
          ..read = true;
        _remember(p);
        _countRead();
        if (readDone % 10 == 0) notifyListeners();
        if (_dirty >= 150) await _save();
      }
    } finally {
      reading = false;
      _countRead();
      notifyListeners();
      await _save();
    }
  }

  void _countRead() {
    readTotal = photos.where((p) => !p.isVideo).length;
    readDone = photos.where((p) => !p.isVideo && p.read).length;
  }

  // ---------------------------------------------------------------- numbers

  int _sum(Iterable<Photo> ps) => ps.fold(0, (a, p) => a + (p.bytes > 0 ? p.bytes : 0));

  int get photoBytes => _sum(photos.where((p) => !p.isVideo));
  int get videoBytes => _sum(photos.where((p) => p.isVideo));

  /// What deleting everything Tally suggests in [k] would free.
  int possible(Kind k) => switch (k) {
        Kind.similar => similar.fold(0, (a, g) {
            var s = 0;
            for (var i = 0; i < g.photos.length; i++) {
              if (i != g.best && !g.photos[i].favourite) s += g.photos[i].bytes > 0 ? g.photos[i].bytes : 0;
            }
            return a + s;
          }),
        Kind.exact => exact.fold(0, (a, g) => a + _sum(g.skip(1))),
        Kind.videos => _sum(videos),
        Kind.screenshots => _sum(screenshots),
        Kind.blurry => _sum(blurry),
        Kind.files => fileGroups
            .where((g) => g.match != Match.almost)
            .fold(0, (a, g) => a + g.files.skip(1).fold(0, (b, f) => b + f.bytes)),
      };

  int get possibleTotal => Kind.values.fold(0, (a, k) => a + possible(k));

  int count(Kind k) => switch (k) {
        Kind.similar => similar.length,
        Kind.exact => exact.fold(0, (a, g) => a + g.length - 1),
        Kind.videos => videos.length,
        Kind.screenshots => screenshots.length,
        Kind.blurry => blurry.length,
        Kind.files => fileGroups.length,
      };

  Kind kindOf(String id) => _kind[id] ?? Kind.blurry;

  List<Photo> basketOf(Kind k) => [
        for (final id in basket)
          if (_byId[id] != null && kindOf(id) == k) _byId[id]!
      ];

  List<FileItem> get basketFiles => [
        for (final f in files)
          if (fileBasket.contains(f.path)) f
      ];

  int get basketBytes => _sum(basket.map((id) => _byId[id]).whereType<Photo>()) + basketFiles.fold(0, (a, f) => a + f.bytes);
  int get basketCount => basket.length + fileBasket.length;

  // ---------------------------------------------------------------- choosing

  String keyOf(PhotoGroup g) => g.photos.first.id;

  /// What to show as kept when a group opens.
  Set<String> keepOf(PhotoGroup g) {
    if (confirmed.contains(keyOf(g))) {
      return {
        for (final p in g.photos)
          if (!basket.contains(p.id)) p.id
      };
    }
    return {
      for (var i = 0; i < g.photos.length; i++)
        if (i == g.best || g.photos[i].favourite) g.photos[i].id
    };
  }

  /// The user pressed Next on a group: everything not kept goes in the basket.
  void confirm(PhotoGroup g, Set<String> keep) {
    for (final p in g.photos) {
      if (keep.contains(p.id)) {
        basket.remove(p.id);
      } else {
        basket.add(p.id);
      }
    }
    confirmed.add(keyOf(g));
    notifyListeners();
  }

  /// Takes Tally's pick in every look-alike group the user has not been through yet: the best one (and any
  /// favourite) is kept, the rest are marked. Nothing is deleted here; that still happens on the Review screen.
  void confirmAll() {
    for (final g in similar) {
      if (confirmed.contains(keyOf(g))) continue;
      final keep = keepOf(g);
      for (final p in g.photos) {
        if (!keep.contains(p.id)) basket.add(p.id);
      }
      confirmed.add(keyOf(g));
    }
    notifyListeners();
  }

  // ---------------------------------------------------------------- smaller copies

  bool shrinking = false;
  int shrinkAt = 0, shrinkOf = 0;
  double shrinkPart = -1; // how far the current video has got
  bool _stopShrink = false;

  void stopShrinking() => _stopShrink = true;

  /// Makes smaller copies of [ps], one after another. Originals are not touched: the screen asks about those after.
  Future<ShrinkReport> shrink(List<Photo> ps, {required String size, double? start, double? end}) async {
    final report = ShrinkReport();
    if (shrinking || ps.isEmpty) return report;
    shrinking = true;
    _stopShrink = false;
    shrinkAt = 0;
    shrinkOf = ps.length;
    shrinkPart = -1;
    notifyListeners();
    final tick = Timer.periodic(const Duration(milliseconds: 700), (_) async {
      final v = await source.shrinkProgress();
      if (shrinking && v != shrinkPart) {
        shrinkPart = v;
        notifyListeners();
      }
    });
    try {
      for (final p in ps) {
        if (_stopShrink) break;
        shrinkAt++;
        shrinkPart = -1;
        notifyListeners();
        Shrunk r;
        try {
          r = await source.shrink(p, size: size, start: start, end: end);
        } catch (e) {
          r = Shrunk(error: '$e');
        }
        if (r.ok) {
          report.made.add(p);
          report.before += p.bytes > 0 ? p.bytes : 0;
          report.after += r.bytes;
        } else if (r.skipped) {
          report.skipped++;
        } else {
          report.failed++;
          if (report.why.isEmpty) report.why = r.error;
        }
      }
    } finally {
      tick.cancel();
      shrinking = false;
      notifyListeners();
    }
    return report;
  }

  /// Deletes the originals that now have a smaller copy. iOS asks the user once before anything goes.
  Future<int> deleteOriginals(List<Photo> ps) async {
    var gone = <String>[];
    try {
      gone = await source.delete(ps);
    } catch (_) {}
    basket.removeAll(gone);
    if (gone.isNotEmpty || !source.isDemo) unawaited(scan());
    return gone.length;
  }

  /// Photos worth making lighter: the biggest ones, largest first.
  List<Photo> get bigPhotos {
    final out = [
      for (final p in photos)
        if (!p.isVideo && p.bytes >= 2500000) p
    ]..sort((a, b) => b.bytes.compareTo(a.bytes));
    return out.length > 300 ? out.sublist(0, 300) : out;
  }

  void toggle(Photo p) {
    if (!basket.remove(p.id)) basket.add(p.id);
    notifyListeners();
  }

  void setAll(Iterable<Photo> ps, bool delete) {
    for (final p in ps) {
      if (delete && !p.favourite) {
        basket.add(p.id);
      } else {
        basket.remove(p.id);
      }
    }
    notifyListeners();
  }

  /// First time a list opens: tick what is safe to tick (spare copies only).
  void open(Kind k) {
    if (!visited.add(k)) return;
    if (k == Kind.exact) {
      for (final g in exact) {
        basket.addAll(g.skip(1).map((p) => p.id));
      }
    }
    if (k == Kind.files) {
      for (final g in fileGroups) {
        if (g.match != Match.almost) fileBasket.addAll(g.files.skip(1).map((f) => f.path));
      }
    }
    notifyListeners();
  }

  void toggleFile(FileItem f) {
    if (!fileBasket.remove(f.path)) fileBasket.add(f.path);
    notifyListeners();
  }

  void clearBasket() {
    basket.clear();
    fileBasket.clear();
    confirmed.clear();
    visited.clear();
    notifyListeners();
  }

  Future<DeleteResult> deleteBasket() async {
    final ps = [
      for (final id in basket)
        if (_byId[id] != null) _byId[id]!
    ];
    var gone = <String>[];
    var refused = false;
    if (ps.isNotEmpty) {
      try {
        gone = await source.delete(ps);
      } catch (_) {
        gone = [];
      }
      refused = gone.isEmpty;
    }
    var bytes = 0;
    for (final id in gone) {
      final p = _byId.remove(id);
      if (p != null && p.bytes > 0) bytes += p.bytes;
      _cache.remove(id);
      basket.remove(id);
    }
    final goneSet = gone.toSet();
    photos.removeWhere((p) => goneSet.contains(p.id));
    var fileCount = 0;
    if (!refused) {
      final went = <String>{};
      for (final f in basketFiles) {
        try {
          await File(f.path).delete();
          bytes += f.bytes;
          fileCount++;
          went.add(f.path);
        } catch (_) {}
      }
      fileBasket.removeAll(went);
      files.removeWhere((f) => went.contains(f.path));
      fileGroups = [
        for (final g in fileGroups)
          if (g.files.where((f) => !went.contains(f.path)).length > 1)
            FileGroup(g.match, [for (final f in g.files) if (!went.contains(f.path)) f])
      ];
    }
    if (gone.isNotEmpty) {
      _dirty++;
      _regroup();
    }
    await refreshDisk();
    notifyListeners();
    unawaited(_save());
    return DeleteResult(gone.length, fileCount, bytes, refused);
  }

  // ---------------------------------------------------------------- files

  Future<bool> addFolder() async {
    final path = await Native.pickFolder();
    if (path == null) return false;
    if (!folders.contains(path)) folders = [...folders, path];
    notifyListeners();
    await scanFiles();
    return true;
  }

  Future<void> removeFolder(String path) async {
    await Native.forget(path);
    folders = [
      for (final f in folders)
        if (f != path) f
    ];
    await scanFiles();
  }

  Future<void> scanFiles() async {
    if (scanningFiles) return;
    scanningFiles = true;
    filesRead = 0;
    filesToRead = 0;
    notifyListeners();
    try {
      final found = await listFiles(folders);
      final before = {for (final f in files) '${f.path}:${f.bytes}:${f.modified.millisecondsSinceEpoch}': f.text};
      for (final f in found) {
        f.text = before['${f.path}:${f.bytes}:${f.modified.millisecondsSinceEpoch}'] ?? '';
      }
      files = found;
      fileBasket.removeWhere((p) => !files.any((f) => f.path == p));
      notifyListeners();
      fileGroups = await findFileGroups(files, onStep: (d, t) {
        filesRead = d;
        filesToRead = t;
        if (d % 5 == 0) notifyListeners();
      });
      if (visited.contains(Kind.files)) {
        visited.remove(Kind.files);
        open(Kind.files);
      }
    } finally {
      scanningFiles = false;
      notifyListeners();
    }
  }

  // ---------------------------------------------------------------- search

  /// [what]: 0 everything, 1 photos, 2 files.
  List<Found> search(String query, {int what = 0, int limit = 120}) {
    final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    if (words.isEmpty) return [];
    final out = <Found>[];
    if (what != 2) {
      var n = 0;
      for (final p in photos) {
        final hay = '${p.text.toLowerCase()} ${p.labels.join(' ')}'
            '${p.isVideo ? ' video' : ' photo'}${p.isScreenshot ? ' screenshot' : ''}${p.favourite ? ' favourite' : ''}';
        if (words.every(hay.contains)) {
          out.add(Found.photo(p));
          if (++n >= limit) break;
        }
      }
    }
    if (what != 1) {
      var n = 0;
      for (final f in files) {
        final name = f.name.toLowerCase();
        final text = f.text.toLowerCase();
        if (!words.every((w) => name.contains(w) || text.contains(w))) continue;
        var snip = '';
        final at = text.indexOf(words.first);
        if (at >= 0) {
          final a = at - 40 < 0 ? 0 : at - 40;
          final b = at + 80 > f.text.length ? f.text.length : at + 80;
          snip = '${a > 0 ? '…' : ''}${f.text.substring(a, b).replaceAll(RegExp(r'\s+'), ' ')}${b < f.text.length ? '…' : ''}';
        }
        out.add(Found.file(f, snip));
        if (++n >= limit) break;
      }
    }
    return out;
  }
}
