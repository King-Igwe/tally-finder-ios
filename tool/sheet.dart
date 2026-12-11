// Puts screen shots side by side on one sheet: dart run tool/sheet.dart out.png a.png b.png ...
import 'dart:io';
import 'package:image/image.dart' as img;

void main(List<String> a) {
  final pics = [for (final f in a.skip(1)) img.decodePng(File(f).readAsBytesSync())!];
  final h = int.parse(Platform.environment['SHEET_H'] ?? '844');
  final small = [for (final p in pics) img.copyResize(p, height: h, interpolation: img.Interpolation.average)];
  final w = small.fold(0, (s, p) => s + p.width + 12) + 12;
  final sheet = img.Image(width: w, height: h + 24)..clear(img.ColorRgb8(120, 130, 145));
  var x = 12;
  for (final p in small) {
    img.compositeImage(sheet, p, dstX: x, dstY: 12);
    x += p.width + 12;
  }
  File(a.first).writeAsBytesSync(img.encodePng(sheet));
}
