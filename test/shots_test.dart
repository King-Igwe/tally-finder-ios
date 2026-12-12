// Draws every screen to a PNG in test/shots, at iPhone and iPad size, from the sample library.
// Run: flutter test test/shots_test.dart
// ignore_for_file: unawaited_futures
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:tally_finder/library.dart';
import 'package:tally_finder/main.dart';
import 'package:tally_finder/state.dart';
import 'package:tally_finder/ui/common.dart';

Future<void> loadFonts() async {
  const dir = r'C:\dev\flutter\bin\cache\artifacts\material_fonts';
  if (!Directory(dir).existsSync()) return;
  Future<ByteData> f(String n) async => ByteData.view((await File('$dir\\$n').readAsBytes()).buffer);
  final roboto = FontLoader('Roboto');
  for (final n in ['roboto-regular.ttf', 'roboto-medium.ttf', 'roboto-bold.ttf', 'roboto-black.ttf']) {
    roboto.addFont(f(n));
  }
  await roboto.load();
  final icons = FontLoader('MaterialIcons')..addFont(f('materialicons-regular.otf'));
  await icons.load();
}

Future<AppState> ready(WidgetTester tester) async {
  final app = AppState(DemoSource(), background: false);
  await tester.runAsync(() async {
    await loadFonts();
    await app.init();
    for (var i = 0; i < 200; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (!app.scanning && !app.scanningFiles && app.similar.isNotEmpty && app.similar.every((g) => g.photos.every((p) => p.checked))) break;
    }
  });
  return app;
}

Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
    await tester.pump(const Duration(milliseconds: 200));
  }
}

Future<void> shot(WidgetTester tester, String name) async {
  await settle(tester);
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('shots/$name.png'));
}

Future<void> start(WidgetTester tester, AppState app, Size size, {EdgeInsets safe = EdgeInsets.zero}) async {
  shellTab = 0;
  C.use('white', systemDark: false);
  tester.view.devicePixelRatio = 2;
  tester.view.physicalSize = size * 2;
  tester.view.padding = FakeViewPadding(top: safe.top * 2, bottom: safe.bottom * 2);
  tester.view.viewPadding = FakeViewPadding(top: safe.top * 2, bottom: safe.bottom * 2);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(TallyApp(app));
  final el = tester.element(find.byType(Shell));
  await tester.runAsync(() async {
    await precacheImage(const AssetImage('assets/hen.png'), el);
    for (final p in app.photos) {
      await precacheImage(MemoryImage(p.demoBytes!), el);
    }
  });
}

void main() {
  autoUpdateGoldenFiles = true;
  testWidgets('iPhone screens', (tester) async {
    final app = await ready(tester);
    await start(tester, app, const Size(390, 844), safe: const EdgeInsets.only(top: 47, bottom: 34));
    await shot(tester, 'phone-1-home');

    await tester.tap(find.text('Start cleaning'));
    await shot(tester, 'phone-2-picker');
    expect(find.text('4 photos, almost the same'), findsOneWidget);
    expect(find.text('Sharp, eyes open, nothing in the way.'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Photo 2, deleting'));
    await shot(tester, 'phone-3-picker-finger');
    expect(find.text('Something is covering part of this photo.'), findsOneWidget);
    await tester.tap(find.text('Keep this one too'));
    await settle(tester);
    expect(find.text('Keeping 2 · deleting 2'), findsOneWidget);
    await tester.tap(find.text('Don\u2019t keep this one'));
    await settle(tester);

    await tester.tap(find.text('Next group'));
    await settle(tester);
    expect(app.basket.length, 3);
    await tester.tap(find.text('Next group'));
    await settle(tester);
    await tester.tap(find.text('Next'));
    await shot(tester, 'phone-4-exact');
    expect(find.text('Exact duplicates'), findsOneWidget);
    expect(find.textContaining('3 ticked'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await settle(tester);
    await tester.tap(find.text('Tick all'));
    await shot(tester, 'phone-5-blurry');
    await tester.tap(find.text('Next'));
    await shot(tester, 'phone-6-screenshots');
    await tester.tap(find.text('Next'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel(RegExp(r'^Video 4')));
    await shot(tester, 'phone-7-videos');
    await tester.tap(find.text('Next'));
    await shot(tester, 'phone-8-files');
    expect(find.text('Exactly the same'), findsOneWidget);
    await tester.tap(find.text('Review'));
    await shot(tester, 'phone-9-review');
    expect(find.textContaining('Delete 1'), findsOneWidget);

    await tester.tap(find.textContaining('Delete 1'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await shot(tester, 'phone-10-done');
    expect(find.textContaining('Deleted 1'), findsOneWidget);
    await tester.tap(find.text('Back to Home'));
    await shot(tester, 'phone-11-home-after');

    await tester.tap(find.text('Search'));
    await shot(tester, 'phone-12-search');
    await tester.enterText(find.byType(TextField), 'receipt');
    await shot(tester, 'phone-13-search-receipt');
    await tester.tap(find.text('Settings'));
    await shot(tester, 'phone-14-settings');
    await tester.tap(find.text('Midnight'));
    await settle(tester);
    expect(app.theme, 'midnight');
    await tester.tap(find.text('Follow system'));
    await settle(tester);
    expect(app.theme, 'system');
  });

  testWidgets('make smaller', (tester) async {
    final app = await ready(tester);
    await start(tester, app, const Size(390, 844), safe: const EdgeInsets.only(top: 47, bottom: 34));
    await tester.scrollUntilVisible(find.text('Make smaller'), 200, scrollable: find.byType(Scrollable).first);
    await shot(tester, 'shrink-0-home');
    await tester.tap(find.text('Make smaller'));
    await shot(tester, 'shrink-1-videos');
    final before = app.photos.length;
    await tester.tap(find.bySemanticsLabel(RegExp('^Video 1,')));
    await tester.tap(find.bySemanticsLabel(RegExp('^Video 2,')));
    await shot(tester, 'shrink-2-ticked');
    await tester.tap(find.text('Shrink'));
    await shot(tester, 'shrink-3-done');
    expect(find.textContaining('2 smaller copies saved'), findsOneWidget);
    expect(app.photos.length, before); // originals untouched so far
    await tester.tap(find.text('Delete originals'));
    await shot(tester, 'shrink-4-originals-gone');
    expect(find.textContaining('2 originals moved'), findsOneWidget);
    await tester.longPress(find.bySemanticsLabel(RegExp('^Video 1,')));
    await shot(tester, 'shrink-5-trim');
    await tester.tap(find.text('Cancel'));
    await settle(tester);
    await tester.tap(find.text('Photos').first);
    await shot(tester, 'shrink-6-photos');
  });

  testWidgets('themes', (tester) async {
    final app = await ready(tester);
    await start(tester, app, const Size(390, 844), safe: const EdgeInsets.only(top: 47, bottom: 34));
    for (final id in const ['white', 'dark', 'midnight', 'teal']) {
      app.setTheme(id); // not awaited: saving the choice never finishes inside a widget test
      await shot(tester, 'theme-$id-1-home');
      await tester.tap(find.text('Start cleaning'));
      await shot(tester, 'theme-$id-2-picker');
      await tester.tap(find.text('Home'));
      await settle(tester);
      await tester.tap(find.text('Duplicate files'));
      await shot(tester, 'theme-$id-3-files');
      await tester.tap(find.text('Back'));
      await settle(tester);
      await tester.tap(find.text('Settings'));
      await shot(tester, 'theme-$id-4-settings');
      await tester.tap(find.text('Clean up'));
      await settle(tester);
    }
  });

  testWidgets('iPad screens', (tester) async {
    final app = await ready(tester);
    await start(tester, app, const Size(1180, 820), safe: const EdgeInsets.only(top: 24, bottom: 20));
    await shot(tester, 'ipad-1-home');
    await tester.tap(find.text('Start cleaning'));
    await shot(tester, 'ipad-2-picker');
    await tester.tap(find.text('Next group'));
    await settle(tester);
    await tester.tap(find.text('Next group'));
    await settle(tester);
    await tester.tap(find.text('Next'));
    await shot(tester, 'ipad-3-exact');
    await tester.tap(find.text('Next'));
    await settle(tester);
    await tester.tap(find.text('Next'));
    await settle(tester);
    await tester.tap(find.text('Next'));
    await settle(tester);
    await tester.tap(find.text('Next'));
    await shot(tester, 'ipad-4-files');
    await tester.tap(find.text('Review'));
    await shot(tester, 'ipad-5-review');
  });

  testWidgets('small iPhone (SE) fits', (tester) async {
    final app = await ready(tester);
    await start(tester, app, const Size(375, 667), safe: const EdgeInsets.only(top: 20));
    await shot(tester, 'se-1-home');
    await tester.tap(find.text('Start cleaning'));
    await shot(tester, 'se-2-picker');
  });
}
