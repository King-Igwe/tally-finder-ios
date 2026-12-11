// Writes sample photos to build/samples for the iPhone Simulator test: flutter test tool/samples_test.dart
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:tally_finder/library.dart';

void main() {
  test('write samples', () {
    final dir = Directory('build/samples')..createSync(recursive: true);
    void save(String name, List<int> bytes) => File('${dir.path}/$name').writeAsBytesSync(bytes);
    save('a1.jpg', demoScene(0));
    save('a2.jpg', demoScene(0, finger: true));
    save('a3.jpg', demoScene(0, blur: 5));
    save('a4.jpg', demoScene(0, shift: 2));
    save('b1.jpg', demoScene(1));
    save('b2.jpg', demoScene(1, shift: 3));
    save('c1.jpg', demoScene(5, blur: 9));
    save('d1.jpg', demoScene(12));
    save('d2.jpg', demoScene(14));
    final r = img.Image(width: 900, height: 1200)..clear(img.ColorRgb8(255, 255, 255));
    img.drawString(r, 'RECEIPT', font: img.arial48, x: 80, y: 120, color: img.ColorRgb8(20, 20, 20));
    img.drawString(r, 'Boiler service', font: img.arial48, x: 80, y: 260, color: img.ColorRgb8(20, 20, 20));
    img.drawString(r, 'TOTAL 84.00', font: img.arial48, x: 80, y: 400, color: img.ColorRgb8(20, 20, 20));
    save('r1.jpg', img.encodeJpg(r, quality: 92));
  });
}
