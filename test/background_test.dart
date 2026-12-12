import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:tally_finder/library.dart';
import 'package:tally_finder/models.dart';
import 'package:tally_finder/state.dart';

/// The real app does its looking on a background worker. This runs it that way, as the iPhone does.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('scan finishes with the background worker on', () async {
    final dir = await Directory.systemTemp.createTemp('tally_bg');
    final app = AppState(DemoSource(), background: true, storeDir: dir.path);
    await tester(() async {
      await app.init();
      for (var i = 0; i < 300 && (app.scanning || app.photos.isEmpty); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    });
    expect(app.problem, '');
    expect(app.scanning, false);
    expect(app.scanDone, app.scanTotal);
    expect(app.count(Kind.similar), greaterThan(0));
  }, timeout: const Timeout(Duration(seconds: 90)));
}

Future<void> tester(Future<void> Function() body) => body();
