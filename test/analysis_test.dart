import 'package:flutter_test/flutter_test.dart';
import 'package:tally_finder/analysis.dart';
import 'package:tally_finder/library.dart';
import 'package:tally_finder/models.dart';
import 'package:tally_finder/state.dart';

Photo make(String id, List<int> bytes, DateTime t) {
  final p = Photo(id: id, taken: t, width: 3024, height: 4032, demoBytes: null)..bytes = 1000000;
  final q = quickLook(bytes as dynamic)!;
  final d = deepLook(bytes as dynamic)!;
  p
    ..dhash = q.dhash
    ..sig = q.sig
    ..sharp = q.sharp
    ..bright = q.bright
    ..looked = true
    ..sharp2 = d.sharp
    ..cells = d.cells
    ..checked = true
    ..faces = 0;
  return p;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final t = DateTime(2026, 12, 5, 14, 12);

  test('the same scene groups together, a different scene does not', () {
    final a = make('a', demoScene(0), t);
    final b = make('b', demoScene(0, shift: 2), t.add(const Duration(seconds: 3)));
    final c = make('c', demoScene(1), t.add(const Duration(seconds: 6)));
    final groups = similarGroups([a, b, c]);
    expect(groups.length, 1);
    expect(groups.first.photos.map((p) => p.id).toSet(), {'a', 'b'});
  });

  test('photos far apart in time are not grouped', () {
    final a = make('a', demoScene(0), t);
    final b = make('b', demoScene(0), t.add(const Duration(hours: 2)));
    expect(similarGroups([a, b]), isEmpty);
  });

  test('a blurred copy scores as less sharp and is not the pick', () {
    final a = make('a', demoScene(0), t);
    final b = make('b', demoScene(0, blur: 5), t.add(const Duration(seconds: 2)));
    expect(b.sharp2, lessThan(a.sharp2 * 0.5));
    final g = similarGroups([b, a]).single;
    judge(g);
    expect(g.photos[g.best].id, 'a');
    expect(g.verdicts[g.photos.indexWhere((p) => p.id == 'b')].sharpOk, isFalse);
  });

  test('a finger over the corner is spotted and is not the pick', () {
    final a = make('a', demoScene(0), t);
    final b = make('b', demoScene(0, finger: true), t.add(const Duration(seconds: 2)));
    final c = make('c', demoScene(0, shift: 2), t.add(const Duration(seconds: 4)));
    final g = similarGroups([a, b, c]).single;
    expect(g.photos.length, 3);
    judge(g);
    final bi = g.photos.indexWhere((p) => p.id == 'b');
    expect(g.verdicts[bi].clearOk, isFalse);
    expect(g.best, isNot(bi));
    expect(g.verdicts.where((v) => !v.clearOk).length, 1);
  });

  test('closed eyes lose to open eyes', () {
    final a = make('a', demoScene(0), t)..faces = 1;
    final b = make('b', demoScene(0, shift: 1), t.add(const Duration(seconds: 2)))
      ..faces = 1
      ..eyesOpen = 0.05;
    final g = similarGroups([b, a]).single;
    judge(g);
    expect(g.photos[g.best].id, 'a');
    expect(g.verdicts[g.photos.indexWhere((p) => p.id == 'b')].eyesOk, isFalse);
  });

  test('exact copies are found, the oldest is kept', () {
    final a = make('a', demoScene(3), t);
    final b = make('b', demoScene(3), t.subtract(const Duration(days: 4)));
    final c = make('c', demoScene(4), t);
    final g = exactGroups([a, b, c]).single;
    expect(g.first.id, 'b');
    expect(g.length, 2);
  });

  test('blurry and dark photos are flagged, a normal one is not', () {
    expect(isBlurry(make('a', demoScene(5, blur: 9), t)), isTrue);
    expect(isDark(make('b', demoScene(6, dark: true), t)), isTrue);
    final ok = make('c', demoScene(2), t);
    expect(isBlurry(ok) || isDark(ok), isFalse);
  });

  test('the sample library: scan, mark, delete', () async {
    final app = AppState(DemoSource(), background: false);
    await app.init();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    while (app.scanning) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    for (var i = 0; i < 100 && app.similar.any((g) => g.photos.any((p) => !p.checked)); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    expect(app.similar.length, 3, reason: 'three groups of look-alikes');
    expect(app.similar.map((g) => g.photos.length).toList()..sort(), [2, 3, 4]);
    expect(app.count(Kind.exact), 3);
    expect(app.videos.length, 4);
    expect(app.screenshots.length, 5);
    expect(app.blurry.length, 2);
    final four = app.similar.firstWhere((g) => g.photos.length == 4);
    expect(four.judged, isTrue);
    expect(four.photos[four.best].id, 'demo0');
    expect(four.verdicts.map((v) => v.note).toList(), [
      'Sharp, eyes open, nothing in the way.',
      'Something is covering part of this photo.',
      'A bit blurry: the phone moved.',
      'Eyes are closed.',
    ]);
    // Nothing is marked until the user goes through a group.
    expect(app.basket, isEmpty);
    app.confirm(four, app.keepOf(four));
    expect(app.basket.length, 3);
    app.open(Kind.exact);
    expect(app.basket.length, 6);
    final before = app.photos.length;
    final r = await app.deleteBasket();
    expect(r.photos, 6);
    expect(app.photos.length, before - 6);
    expect(app.basket, isEmpty);
    expect(app.similar.length, 2);
    expect(app.count(Kind.exact), 0);
    expect(app.search('receipt', what: 1).length, 2);
    expect(app.search('receipt', what: 2).length, 1);
    expect(app.search('beach').length, 3);
  });
}
