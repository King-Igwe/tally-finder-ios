// Makes the iPhone/iPad app icons from the blue hen: dart run tool/icons.dart
import 'dart:convert';
import 'dart:io';
import 'package:image/image.dart' as img;

void main() {
  const dir = 'ios/Runner/Assets.xcassets/AppIcon.appiconset';
  final hen = img.decodePng(File('assets/hen.png').readAsBytesSync())!;
  // One big master: pale blue square, the hen in the middle. iOS rounds the corners itself.
  const big = 1024;
  final master = img.Image(width: big, height: big, numChannels: 3)..clear(img.ColorRgb8(0xEA, 0xF2, 0xFC));
  final h = img.copyResize(hen, width: 860, height: 860, interpolation: img.Interpolation.cubic);
  img.compositeImage(master, h, dstX: (big - 860) ~/ 2 + 10, dstY: (big - 860) ~/ 2 + 20);
  final spec = jsonDecode(File('$dir/Contents.json').readAsStringSync()) as Map<String, dynamic>;
  final done = <String>{};
  for (final e in spec['images'] as List) {
    final name = e['filename'] as String;
    if (!done.add(name)) continue;
    final pt = double.parse((e['size'] as String).split('x').first);
    final px = (pt * int.parse((e['scale'] as String).replaceAll('x', ''))).round();
    final out = px == big ? master : img.copyResize(master, width: px, height: px, interpolation: img.Interpolation.average);
    File('$dir/$name').writeAsBytesSync(img.encodePng(out));
    stdout.writeln('$name ${px}px');
  }
}
