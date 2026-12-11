// Runs the real app on an iPhone Simulator whose Photos app holds the sample photos (see tool/samples_test.dart).
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:tally_finder/library.dart';
import 'package:tally_finder/main.dart';
import 'package:tally_finder/native.dart';
import 'package:tally_finder/state.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('real photo library on iOS', (tester) async {
    final app = AppState(defaultSource());
    await app.init();
    await tester.pumpWidget(TallyApp(app));
    if (app.access == Access.unknown) await app.allow();

    bool done() =>
        !app.scanning &&
        app.photos.length >= 10 &&
        app.similar.isNotEmpty &&
        app.similar.every((g) => g.photos.every((p) => p.checked && p.faces >= 0)) &&
        app.readTotal > 0 &&
        app.readDone >= app.readTotal;
    for (var i = 0; i < 240 && !done(); i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    // ignore: avoid_print
    print('TALLY access=${app.access} photos=${app.photos.length} similar=${app.similar.map((g) => g.photos.length).toList()} '
        'exact=${app.exact.length} blurry=${app.blurry.length} disk=${app.diskTotal}/${app.diskFree} read=${app.readDone}/${app.readTotal}');
    for (final p in app.photos) {
      // ignore: avoid_print
      print('TALLY photo ${p.width}x${p.height} bytes=${p.bytes} sharp=${p.sharp.toStringAsFixed(0)} faces=${p.faces} '
          'labels=${p.labels.take(4).toList()} text="${p.text.length > 40 ? p.text.substring(0, 40) : p.text}"');
    }
    for (final g in app.similar) {
      // ignore: avoid_print
      print('TALLY group best=${g.best} notes=${g.verdicts.map((v) => v.note).toList()}');
    }

    expect(app.access, Access.all, reason: 'photo access');
    expect(app.photos.length, greaterThanOrEqualTo(10), reason: 'photos listed');
    expect(app.photos.every((p) => p.bytes > 0), isTrue, reason: 'sizes read');
    expect(app.diskTotal, greaterThan(0), reason: 'storage numbers from iOS');
    expect(app.similar.length, greaterThanOrEqualTo(2), reason: 'look-alike groups');
    final four = app.similar.firstWhere((g) => g.photos.length == 4);
    expect(four.verdicts.where((v) => !v.clearOk).length, 1, reason: 'the finger photo');
    expect(four.verdicts.where((v) => !v.sharpOk).length, 1, reason: 'the blurred photo');
    expect(four.verdicts[four.best].clearOk && four.verdicts[four.best].sharpOk, isTrue);
    expect(app.blurry, isNotEmpty, reason: 'the blurry single photo');

    // Apple Vision: words in a photo, found by Search.
    expect(app.search('receipt', what: 1), isNotEmpty, reason: 'words read from the receipt photo');
    final jpg = await app.source.thumb(app.photos.first, 512);
    expect(await Native.call<Map>('faces', jpg), isNotNull, reason: 'face check answers');

    // Tap through the clean-up to the Review screen.
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.text('Start cleaning'));
    await tester.pump(const Duration(seconds: 4));
    expect(find.textContaining('almost the same'), findsOneWidget);
    for (var i = 0; i < app.similar.length - 1; i++) {
      await tester.tap(find.text('Next group'));
      await tester.pump(const Duration(seconds: 3));
    }
    expect(app.basket, isNotEmpty);
    for (var i = 0; i < 6 && find.text('Review').evaluate().isEmpty; i++) {
      await tester.tap(find.text('Next'));
      await tester.pump(const Duration(seconds: 3));
    }
    await tester.tap(find.text('Review'));
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('You get back'), findsOneWidget);
    expect(find.textContaining('Delete '), findsWidgets);
  });
}
