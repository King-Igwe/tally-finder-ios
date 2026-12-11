import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tally_finder/files.dart';
import 'package:tally_finder/models.dart';

void main() {
  test('duplicate files: exact, same words, almost', () async {
    final root = await makeDemoFolder();
    final files = await listFiles([root]);
    expect(files.length, 8);
    final groups = await findFileGroups(files);
    final exact = groups.where((g) => g.match == Match.exact).single;
    expect(exact.files.length, 3);
    expect(exact.files.first.name, 'Lease agreement.txt', reason: 'the tidy name is the one to keep');
    final same = groups.where((g) => g.match == Match.sameWords).single;
    expect(same.files.map((f) => f.name).toSet(), {'Lease agreement.txt', 'Lease agreement.md'});
    final almost = groups.where((g) => g.match == Match.almost).single;
    expect(almost.files.map((f) => f.name).toSet(), {'CV 2026.txt', 'CV draft.txt'});
    expect(groups.length, 3);
    await Directory(root).parent.delete(recursive: true);
  });

  test('hidden files and empty files are left out', () async {
    final dir = await Directory.systemTemp.createTemp('tally_t');
    await File('${dir.path}/.hidden.txt').writeAsString('x');
    await File('${dir.path}/empty.txt').writeAsString('');
    await File('${dir.path}/real.txt').writeAsString('hello');
    final files = await listFiles([dir.path]);
    expect(files.map((f) => f.name), ['real.txt']);
    await dir.delete(recursive: true);
  });

  test('normalise ignores case, punctuation and spacing', () {
    expect(normalise('Hello,   WORLD!\n\nIt’s 5pm.'), 'hello world it s 5pm');
  });
}
