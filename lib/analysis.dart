// Looking at pictures: how alike two photos are, how sharp one is, and which of a group is best.
// Everything here is plain Dart so it runs the same on the iPhone, the PC and in tests.
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:image/image.dart' as img;

import 'models.dart';

class Quick {
  Quick(this.dhash, this.sig, this.sharp, this.bright);
  final int dhash;
  final Uint8List sig;
  final double sharp;
  final double bright;
}

class Deep {
  Deep(this.sharp, this.cells);
  final double sharp;
  final Uint8List cells;
}

Uint8List _grey(img.Image im, int w, int h) {
  final r = img.copyResize(im, width: w, height: h, interpolation: img.Interpolation.average);
  final out = Uint8List(w * h);
  var i = 0;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final p = r.getPixel(x, y);
      out[i++] = ((p.r * 299 + p.g * 587 + p.b * 114) / 1000).round().clamp(0, 255);
    }
  }
  return out;
}

/// How much fine detail there is: high for a sharp photo, low for a blurred one.
double _detail(Uint8List g, int w, int h) {
  var sum = 0.0, sq = 0.0;
  var n = 0;
  for (var y = 1; y < h - 1; y++) {
    for (var x = 1; x < w - 1; x++) {
      final i = y * w + x;
      final v = (4 * g[i] - g[i - 1] - g[i + 1] - g[i - w] - g[i + w]).toDouble();
      sum += v;
      sq += v * v;
      n++;
    }
  }
  if (n == 0) return 0;
  final mean = sum / n;
  return sq / n - mean * mean;
}

(int, int) _fit(img.Image im, int side) {
  final big = math.max(im.width, im.height);
  if (big <= side) return (im.width, im.height);
  return (math.max(8, im.width * side ~/ big), math.max(8, im.height * side ~/ big));
}

Quick quickOf(img.Image im) {
  final g = _grey(im, 9, 8);
  var hash = 0;
  for (var y = 0; y < 8; y++) {
    for (var x = 0; x < 8; x++) {
      hash = (hash << 1) | (g[y * 9 + x] > g[y * 9 + x + 1] ? 1 : 0);
    }
  }
  final small = img.copyResize(im, width: 4, height: 4, interpolation: img.Interpolation.average);
  final sig = Uint8List(48);
  var i = 0;
  for (var y = 0; y < 4; y++) {
    for (var x = 0; x < 4; x++) {
      final p = small.getPixel(x, y);
      sig[i++] = p.r.round().clamp(0, 255);
      sig[i++] = p.g.round().clamp(0, 255);
      sig[i++] = p.b.round().clamp(0, 255);
    }
  }
  final (w, h) = _fit(im, 128);
  final gg = _grey(im, w, h);
  var total = 0;
  for (final v in gg) {
    total += v;
  }
  return Quick(hash, sig, _detail(gg, w, h), total / (gg.length * 255));
}

Quick? quickLook(Uint8List bytes) {
  try {
    final im = img.decodeImage(bytes);
    return im == null ? null : quickOf(im);
  } catch (_) {
    return null;
  }
}

List<Quick?> quickLookAll(List<Uint8List?> all) => [for (final b in all) b == null ? null : quickLook(b)];

Deep deepOf(img.Image im) {
  final (w, h) = _fit(im, 384);
  final sharp = _detail(_grey(im, w, h), w, h);
  // 8 x 8 cells over a 128 x 128 copy: how much detail and what colour each cell is.
  const n = 128, c = 16;
  final r = img.copyResize(im, width: n, height: n, interpolation: img.Interpolation.average);
  final g = Uint8List(n * n);
  for (var y = 0; y < n; y++) {
    for (var x = 0; x < n; x++) {
      final p = r.getPixel(x, y);
      g[y * n + x] = ((p.r * 299 + p.g * 587 + p.b * 114) / 1000).round().clamp(0, 255);
    }
  }
  final cells = Uint8List(8 * 8 * 4);
  for (var cy = 0; cy < 8; cy++) {
    for (var cx = 0; cx < 8; cx++) {
      var d = 0.0, rr = 0.0, gs = 0.0, bb = 0.0;
      for (var y = cy * c; y < cy * c + c; y++) {
        for (var x = cx * c; x < cx * c + c; x++) {
          final p = r.getPixel(x, y);
          rr += p.r;
          gs += p.g;
          bb += p.b;
          if (x > 0 && y > 0 && x < n - 1 && y < n - 1) {
            final i = y * n + x;
            d += (4 * g[i] - g[i - 1] - g[i + 1] - g[i - n] - g[i + n]).abs();
          }
        }
      }
      final o = (cy * 8 + cx) * 4;
      const px = c * c;
      cells[o] = (d / px * 3).round().clamp(0, 255);
      cells[o + 1] = (rr / px).round().clamp(0, 255);
      cells[o + 2] = (gs / px).round().clamp(0, 255);
      cells[o + 3] = (bb / px).round().clamp(0, 255);
    }
  }
  return Deep(sharp, cells);
}

Deep? deepLook(Uint8List bytes) {
  try {
    final im = img.decodeImage(bytes);
    return im == null ? null : deepOf(im);
  } catch (_) {
    return null;
  }
}

List<Deep?> deepLookAll(List<Uint8List?> all) => [for (final b in all) b == null ? null : deepLook(b)];

int hamming(int a, int b) {
  var x = a ^ b;
  var n = 0;
  while (x != 0) {
    x &= x - 1;
    n++;
  }
  return n;
}

double sigDistance(Uint8List a, Uint8List b) {
  var d = 0;
  for (var i = 0; i < 48; i++) {
    d += (a[i] - b[i]).abs();
  }
  return d / 48;
}

bool alike(Photo a, Photo b) {
  if (a.sig == null || b.sig == null) return false;
  if ((a.width >= a.height) != (b.width >= b.height)) return false;
  if (b.taken.difference(a.taken).inMinutes.abs() > 10) return false;
  return hamming(a.dhash, b.dhash) <= 10 && sigDistance(a.sig!, b.sig!) <= 20;
}

/// Photos that are the very same picture saved more than once. The first of each list is the one to keep.
List<List<Photo>> exactGroups(Iterable<Photo> photos) {
  final by = <String, List<Photo>>{};
  for (final p in photos) {
    if (p.isVideo || !p.looked || p.bytes <= 0) continue;
    by.putIfAbsent('${p.width}x${p.height}:${p.bytes}:${p.dhash}', () => []).add(p);
  }
  final out = <List<Photo>>[];
  for (final g in by.values) {
    if (g.length < 2) continue;
    g.sort((a, b) {
      if (a.favourite != b.favourite) return a.favourite ? -1 : 1;
      return a.taken.compareTo(b.taken);
    });
    out.add(g);
  }
  out.sort((a, b) => b.first.taken.compareTo(a.first.taken));
  return out;
}

/// Photos taken close together that look almost the same. Newest groups first.
List<PhotoGroup> similarGroups(Iterable<Photo> photos, {Set<String> skip = const {}}) {
  final list = [
    for (final p in photos)
      if (!p.isVideo && !p.isScreenshot && p.looked && !skip.contains(p.id)) p
  ]..sort((a, b) => a.taken.compareTo(b.taken));
  final parent = List<int>.generate(list.length, (i) => i);
  int find(int i) {
    while (parent[i] != i) {
      parent[i] = parent[parent[i]];
      i = parent[i];
    }
    return i;
  }

  for (var i = 1; i < list.length; i++) {
    for (var j = i - 1; j >= 0 && j >= i - 15; j--) {
      if (list[i].taken.difference(list[j].taken).inMinutes > 10) break;
      if (alike(list[j], list[i])) parent[find(i)] = find(j);
    }
  }
  final by = <int, List<Photo>>{};
  for (var i = 0; i < list.length; i++) {
    by.putIfAbsent(find(i), () => []).add(list[i]);
  }
  final out = [
    for (final g in by.values)
      if (g.length > 1) PhotoGroup(g)
  ]..sort((a, b) => b.photos.first.taken.compareTo(a.photos.first.taken));
  return out;
}

/// True for each photo where something smooth (a finger, a strap) covers a part that the others show clearly.
List<bool> blockedOf(List<Uint8List?> cells) {
  final n = cells.length;
  final out = List<bool>.filled(n, false);
  if (n < 2 || cells.any((c) => c == null)) return out;
  double apart(Uint8List a, int ao, List<int> rgb) =>
      ((a[ao + 1] - rgb[0]).abs() + (a[ao + 2] - rgb[1]).abs() + (a[ao + 3] - rgb[2]).abs()) / 3;
  for (var m = 0; m < n; m++) {
    final mine = cells[m]!;
    var hit = 0, edge = 0;
    for (var c = 0; c < 64; c++) {
      final o = c * 4;
      var best = 0;
      final rs = <int>[], gs = <int>[], bs = <int>[];
      for (var k = 0; k < n; k++) {
        if (k == m) continue;
        best = math.max(best, cells[k]![o]);
        rs.add(cells[k]![o + 1]);
        gs.add(cells[k]![o + 2]);
        bs.add(cells[k]![o + 3]);
      }
      int mid(List<int> v) => (v..sort())[(v.length - 1) ~/ 2];
      final usual = [mid(rs), mid(gs), mid(bs)];
      if (apart(mine, o, usual) <= 26) continue;
      bool odd;
      if (n == 2) {
        // Only two photos: the covered one is the one with clearly less detail there.
        odd = best >= 8 && mine[o] <= best * 0.5;
      } else {
        // Three or more: the others must agree with each other, and this cell must be smooth.
        var agree = 0;
        for (var k = 0; k < n; k++) {
          if (k != m && apart(cells[k]!, o, usual) <= 26) agree++;
        }
        odd = agree >= 2 && agree * 2 >= n - 1 && (mine[o] <= 10 || mine[o] <= best * 0.6);
      }
      if (odd) {
        hit++;
        final x = c % 8, y = c ~/ 8;
        if (x == 0 || y == 0 || x == 7 || y == 7) edge++;
      }
    }
    out[m] = hit >= 4 && edge >= 2;
  }
  return out;
}

/// Decide which photo of a group is the best and say why the others are not.
void judge(PhotoGroup g) {
  final ps = g.photos;
  final allChecked = ps.every((p) => p.checked && p.cells != null);
  if (allChecked) {
    final b = blockedOf([for (final p in ps) p.cells]);
    for (var i = 0; i < ps.length; i++) {
      ps[i].blocked = b[i];
    }
  }
  double sharpOf(Photo p) => allChecked ? p.sharp2 : p.sharp;
  final top = ps.map(sharpOf).fold<double>(0, math.max);
  final faces = g.hasFaces;
  // Eyes are judged against the most open eyes in the group, so glasses or a small face do not fool it.
  final widest = ps.where((p) => p.faces > 0).map((p) => p.eyesOpen).fold<double>(0, math.max);
  final verdicts = <Verdict>[];
  for (final p in ps) {
    final rel = top <= 0 ? 1.0 : sharpOf(p) / top;
    final sharpOk = rel >= 0.55;
    final bool? eyesOk = !faces ? null : (p.faces <= 0 ? true : p.eyesOpen >= 0.13 && p.eyesOpen >= widest * 0.62);
    final lightOk = p.bright >= 0.1 && p.bright <= 0.96;
    var score = rel * 3;
    if (eyesOk != null) score += eyesOk ? 2 : -1.5;
    if (faces && p.faces > 0) score += p.smile * 1.2;
    if (p.blocked) score -= 3;
    if (!lightOk) score -= 1;
    score += math.min(p.width * p.height / 12e6, 1) * 0.2;
    verdicts.add(Verdict(
      sharpOk: sharpOk,
      eyesOk: eyesOk,
      clearOk: !p.blocked,
      lightOk: lightOk,
      score: score,
      note: '',
    ));
  }
  var best = 0;
  for (var i = 1; i < ps.length; i++) {
    final d = verdicts[i].score - verdicts[best].score;
    if (d > 0.001 || (d.abs() <= 0.001 && ps[i].bytes > ps[best].bytes)) best = i;
  }
  for (var i = 0; i < ps.length; i++) {
    final v = verdicts[i];
    if (!v.clearOk) {
      v.note = 'Something is covering part of this photo.';
    } else if (v.eyesOk == false) {
      v.note = 'Eyes are closed.';
    } else if (!v.sharpOk) {
      v.note = 'A bit blurry: the phone moved.';
    } else if (!v.lightOk) {
      v.note = ps[i].bright < 0.1 ? 'Too dark.' : 'Too bright.';
    } else if (i == best) {
      v.note = [
        'Sharp',
        if (v.eyesOk == true) 'eyes open',
        'nothing in the way',
      ].join(', ');
      v.note = '${v.note}.';
    } else {
      v.note = "Fine too, but Tally's pick is a little better.";
    }
    if (ps[i].favourite) v.note = 'One of your favourites: always kept.';
  }
  g
    ..best = best
    ..verdicts = verdicts
    ..judged = true;
}

bool isBlurry(Photo p) => !p.isVideo && !p.isScreenshot && p.looked && p.sharp < 18;
bool isDark(Photo p) => !p.isVideo && !p.isScreenshot && p.looked && p.bright < 0.07;
