// Files in folders the user picked: find the ones that are the same, and read their words for search.
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:crypto/crypto.dart';

import 'models.dart';
import 'native.dart';

const _textTypes = {'txt', 'md', 'csv', 'log', 'json', 'xml', 'html', 'htm', 'rtf'};

String extOf(String name) {
  final i = name.lastIndexOf('.');
  return i < 0 ? '' : name.substring(i + 1).toLowerCase();
}

/// Every file under [folders], hidden ones and iCloud placeholders left out.
Future<List<FileItem>> listFiles(List<String> folders) async {
  final out = <FileItem>[];
  final seen = <String>{};
  for (final root in folders) {
    final dir = Directory(root);
    if (!await dir.exists()) continue;
    final rootName = root.split(RegExp(r'[\\/]')).where((s) => s.isNotEmpty).last;
    try {
      await for (final e in dir.list(recursive: true, followLinks: false).handleError((_) {})) {
        if (e is! File) continue;
        final rel = e.path.substring(root.length).replaceAll('\\', '/');
        final parts = rel.split('/').where((s) => s.isNotEmpty).toList();
        if (parts.isEmpty || parts.any((s) => s.startsWith('.'))) continue;
        if (!seen.add(e.path)) continue;
        try {
          final st = await e.stat();
          if (st.size <= 0) continue;
          final where = [rootName, ...parts.take(parts.length - 1)].join(' / ');
          out.add(FileItem(e.path, parts.last, where, st.size, st.modified));
        } catch (_) {}
      }
    } catch (_) {}
  }
  return out;
}

String normalise(String text) =>
    text.toLowerCase().replaceAll(RegExp(r'[^a-z0-9À-ɏ]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

String docxText(List<int> bytes) {
  try {
    final zip = ZipDecoder().decodeBytes(bytes);
    final doc = zip.findFile('word/document.xml');
    if (doc == null) return '';
    final xml = utf8.decode(doc.content as List<int>, allowMalformed: true);
    return xml
        .replaceAll(RegExp(r'</w:p>'), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), '')
        .replaceAll('&amp;', '&')
        .replaceAll('&lt;', '<')
        .replaceAll('&gt;', '>')
        .replaceAll('&quot;', '"')
        .replaceAll('&apos;', "'");
  } catch (_) {
    return '';
  }
}

/// The words in a file, or '' when it is not a kind Tally can read.
Future<String> readText(FileItem f) async {
  final ext = extOf(f.name);
  try {
    if (ext == 'pdf' && f.bytes < 60 * 1000 * 1000) return await Native.pdfText(f.path);
    if (ext == 'docx' && f.bytes < 30 * 1000 * 1000) return docxText(await File(f.path).readAsBytes());
    if (_textTypes.contains(ext) && f.bytes < 4 * 1000 * 1000) {
      return utf8.decode(await File(f.path).readAsBytes(), allowMalformed: true);
    }
  } catch (_) {}
  return '';
}

bool canRead(String name) {
  final e = extOf(name);
  return e == 'pdf' || e == 'docx' || _textTypes.contains(e);
}

int _tidy(String name) {
  final n = name.toLowerCase();
  var bad = 0;
  if (RegExp(r'\(\d+\)').hasMatch(n)) bad += 2;
  if (RegExp(r'\bcopy\b|- copy| copy').hasMatch(n)) bad += 2;
  if (RegExp(r'[ _-]\d\.[a-z0-9]+$').hasMatch(n)) bad += 1;
  return bad;
}

/// Best one to keep first: the tidiest name, then the oldest.
void _keepFirst(List<FileItem> g) => g.sort((a, b) {
      final t = _tidy(a.name).compareTo(_tidy(b.name));
      if (t != 0) return t;
      final m = a.modified.compareTo(b.modified);
      return m != 0 ? m : a.name.length.compareTo(b.name.length);
    });

Set<int> _shingles(String norm) {
  final w = norm.split(' ');
  final out = <int>{};
  for (var i = 0; i + 4 < w.length; i++) {
    out.add(Object.hash(w[i], w[i + 1], w[i + 2], w[i + 3], w[i + 4]));
  }
  return out;
}

/// Groups of files with the same content. Fills in each file's [FileItem.text] on the way.
Future<List<FileGroup>> findFileGroups(List<FileItem> files, {void Function(int done, int total)? onStep}) async {
  final groups = <FileGroup>[];
  final grouped = <String>{};

  // 1. Exactly the same: same size, then the same fingerprint of the whole file.
  final bySize = <int, List<FileItem>>{};
  for (final f in files) {
    bySize.putIfAbsent(f.bytes, () => []).add(f);
  }
  final byHash = <String, List<FileItem>>{};
  for (final g in bySize.values) {
    if (g.length < 2) continue;
    for (final f in g) {
      try {
        final d = await md5.bind(File(f.path).openRead()).first;
        byHash.putIfAbsent('${f.bytes}:$d', () => []).add(f);
      } catch (_) {}
    }
  }
  for (final g in byHash.values) {
    if (g.length < 2) continue;
    _keepFirst(g);
    groups.add(FileGroup(Match.exact, g));
    grouped.addAll(g.skip(1).map((f) => f.path));
  }

  // 2. Read the words of documents.
  final docs = [
    for (final f in files)
      if (canRead(f.name)) f
  ];
  final norm = <String, String>{};
  for (var i = 0; i < docs.length; i++) {
    final f = docs[i];
    if (f.text.isEmpty) f.text = await readText(f);
    norm[f.path] = normalise(f.text);
    onStep?.call(i + 1, docs.length);
  }

  // 3. Same words in a different file (say a PDF and the Word file it was made from).
  final byWords = <String, List<FileItem>>{};
  for (final f in docs) {
    if (grouped.contains(f.path)) continue;
    final n = norm[f.path]!;
    if (n.length < 120) continue;
    byWords.putIfAbsent(md5.convert(utf8.encode(n)).toString(), () => []).add(f);
  }
  final left = <FileItem>[];
  for (final g in byWords.values) {
    if (g.length < 2) {
      left.add(g.first);
      continue;
    }
    _keepFirst(g);
    groups.add(FileGroup(Match.sameWords, g));
  }

  // 4. Almost the same words (an older draft). Pairs only, and the user decides.
  if (left.length <= 600) {
    final sh = {for (final f in left) f.path: _shingles(norm[f.path]!)};
    final used = <String>{};
    for (var i = 0; i < left.length; i++) {
      final a = left[i];
      if (used.contains(a.path) || sh[a.path]!.length < 30) continue;
      for (var j = i + 1; j < left.length; j++) {
        final b = left[j];
        if (used.contains(b.path)) continue;
        final sa = sh[a.path]!, sb = sh[b.path]!;
        if (sb.length < 30 || sa.length > sb.length * 1.25 || sb.length > sa.length * 1.25) continue;
        final both = sa.intersection(sb).length;
        if (both / (sa.length + sb.length - both) >= 0.8) {
          final g = [a, b]..sort((x, y) => y.modified.compareTo(x.modified));
          groups.add(FileGroup(Match.almost, g));
          used
            ..add(a.path)
            ..add(b.path);
          break;
        }
      }
    }
  }
  groups.sort((a, b) {
    final k = a.match.index.compareTo(b.match.index);
    return k != 0 ? k : b.files.first.bytes.compareTo(a.files.first.bytes);
  });
  return groups;
}

/// A few files to try the app with on a PC.
Future<String> makeDemoFolder() async {
  final dir = Directory('${Directory.systemTemp.path}/tally_finder_demo/Documents');
  if (await dir.exists()) await dir.delete(recursive: true);
  await Directory('${dir.path}/Old').create(recursive: true);
  final lease = List.generate(60, (i) => 'Clause ${i + 1}. The tenant agrees to keep the flat clean and to pay the rent on the first day of each month.').join('\n');
  await File('${dir.path}/Lease agreement.txt').writeAsString(lease);
  await File('${dir.path}/Lease agreement (1).txt').writeAsString(lease);
  await File('${dir.path}/Old/Lease agreement copy.txt').writeAsString(lease);
  await File('${dir.path}/Lease agreement.md').writeAsString(lease.replaceAll('\n', '\n\n'));
  final cv = List.generate(50, (i) => 'Line ${i + 1}: managed a team of six and delivered the claims project on time and under budget.').join('\n');
  await File('${dir.path}/CV 2026.txt').writeAsString(cv);
  await File('${dir.path}/Old/CV draft.txt').writeAsString('$cv\nReferences on request.');
  await File('${dir.path}/Receipt boiler service.txt').writeAsString('Receipt for the boiler service, paid by card, 84.00.');
  await File('${dir.path}/Shopping list.txt').writeAsString('Milk, eggs, bread, rice.');
  return dir.path;
}
