// Colours, type and small pieces every screen shares.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../state.dart';

/// One Tally colour theme. The same families as Tally Finder on the PC, Tally Recorder and Tally TV.
class Palette {
  const Palette({
    required this.id,
    required this.name,
    required this.light,
    required this.ground,
    required this.card,
    required this.ink,
    required this.muted,
    required this.line,
    required this.blue,
    required this.hero,
    required this.track,
    required this.edge,
    required this.soft,
    required this.dark,
    required this.sky,
    required this.strong,
    required this.onStrong,
    required this.note,
    required this.keepBg,
    required this.goneBg,
    required this.mark,
    required this.green,
    required this.red,
    required this.onRed,
    required this.violet,
    required this.orange,
  });
  final String id, name;
  final bool light;
  final Color ground, card, ink, muted, line, blue, hero, track, edge, soft, dark, sky, strong, onStrong;
  final Color note, keepBg, goneBg, mark, green, red, onRed, violet, orange;
}

const palettes = [
  Palette(
    id: 'white', name: 'White', light: true,
    ground: Color(0xFFFFFFFF), card: Color(0xFFF2F4F8), ink: Color(0xFF0F1B2D), muted: Color(0xFF4A5A70), line: Color(0xFFE2E7EE),
    blue: Color(0xFF0B6BCB), hero: Color(0xFF0F1B2D), track: Color(0xFF23344D), edge: Color(0xFF3A4C66), soft: Color(0xFFA9B8CC),
    dark: Color(0xFF0C1320), sky: Color(0xFF8EC2FF), strong: Color(0xFF0F1B2D), onStrong: Color(0xFFFFFFFF), note: Color(0xFFE7EEF7),
    keepBg: Color(0xFFEFF9F3), goneBg: Color(0xFFFFF1EE), mark: Color(0xFFFFE9A8), green: Color(0xFF1F8A4C), red: Color(0xFFC4312B),
    onRed: Color(0xFFFFFFFF), violet: Color(0xFF7A4FD0), orange: Color(0xFFB26A00),
  ),
  Palette(
    id: 'dark', name: 'Dark', light: false,
    ground: Color(0xFF141414), card: Color(0xFF202020), ink: Color(0xFFF2F2F2), muted: Color(0xFFB3B3B3), line: Color(0xFF2E2E2E),
    blue: Color(0xFF8EC2FF), hero: Color(0xFF262626), track: Color(0xFF3E3E3E), edge: Color(0xFF595959), soft: Color(0xFFB3B3B3),
    dark: Color(0xFF0E0E0E), sky: Color(0xFF8EC2FF), strong: Color(0xFFE6E6E6), onStrong: Color(0xFF111111), note: Color(0xFF2A2A2A),
    keepBg: Color(0xFF132219), goneBg: Color(0xFF2C1517), mark: Color(0xFF6A5514), green: Color(0xFF52C592), red: Color(0xFFFF6B61),
    onRed: Color(0xFF1A0706), violet: Color(0xFFC3A6FF), orange: Color(0xFFE2B24A),
  ),
  Palette(
    id: 'midnight', name: 'Midnight', light: false,
    ground: Color(0xFF09090A), card: Color(0xFF151517), ink: Color(0xFFE4E4E6), muted: Color(0xFF8D8D94), line: Color(0xFF262628),
    blue: Color(0xFF9DB0FF), hero: Color(0xFF16171D), track: Color(0xFF2C2E3A), edge: Color(0xFF44475A), soft: Color(0xFFA0A3B0),
    dark: Color(0xFF050506), sky: Color(0xFF9DB0FF), strong: Color(0xFF9DB0FF), onStrong: Color(0xFF09090A), note: Color(0xFF19191B),
    keepBg: Color(0xFF132219), goneBg: Color(0xFF2C1517), mark: Color(0xFF6A5514), green: Color(0xFF52C592), red: Color(0xFFFF6B61),
    onRed: Color(0xFF1A0706), violet: Color(0xFFC3A6FF), orange: Color(0xFFE2B24A),
  ),
  Palette(
    id: 'teal', name: 'Teal & off-white', light: true,
    ground: Color(0xFFE6E1D6), card: Color(0xFFF4F1EA), ink: Color(0xFF10302A), muted: Color(0xFF52625C), line: Color(0xFFD3CCBD),
    blue: Color(0xFF08705E), hero: Color(0xFF0C3A32), track: Color(0xFF1D5248), edge: Color(0xFF2F6A5E), soft: Color(0xFFA8CCC3),
    dark: Color(0xFF0A2520), sky: Color(0xFF8FE0CC), strong: Color(0xFF08705E), onStrong: Color(0xFFFFFFFF), note: Color(0xFFDDD6C8),
    keepBg: Color(0xFFDCEFE6), goneBg: Color(0xFFF6DFD8), mark: Color(0xFFF5DE86), green: Color(0xFF1D8656), red: Color(0xFFC4312B),
    onRed: Color(0xFFFFFFFF), violet: Color(0xFF6B3FB5), orange: Color(0xFFA56A10),
  ),
];

/// The colours in use right now. [use] swaps the theme; the app then rebuilds its screens.
class C {
  static Palette p = palettes.first;

  /// [id] is a theme id, or 'system' to follow the device's light or dark setting.
  static void use(String id, {required bool systemDark}) {
    final want = id == 'system' ? (systemDark ? 'dark' : 'white') : id;
    p = palettes.firstWhere((x) => x.id == want, orElse: () => palettes.first);
  }

  static Color get ground => p.ground;
  static Color get card => p.card;
  static Color get ink => p.ink;
  static Color get muted => p.muted;
  static Color get line => p.line;
  static Color get blue => p.blue;
  static Color get hero => p.hero;
  static Color get track => p.track;
  static Color get edge => p.edge;
  static Color get soft => p.soft;
  static Color get dark => p.dark;
  static Color get sky => p.sky;
  static Color get strong => p.strong;
  static Color get onStrong => p.onStrong;
  static Color get note => p.note;
  static Color get keepBg => p.keepBg;
  static Color get goneBg => p.goneBg;
  static Color get mark => p.mark;
  static Color get green => p.green;
  static Color get red => p.red;
  static Color get onRed => p.onRed;
  static Color get violet => p.violet;
  static Color get orange => p.orange;

  // The same in every theme.
  static const night = Color(0xFF0C1320); // text on a mint, coral or white pill
  static const mint = Color(0xFF6FE0A0);
  static const coral = Color(0xFFFF9D8C);
  static const purple = Color(0xFFB79CF0);
  static const amber = Color(0xFFFFB45C);
  static const grey = Color(0xFF7D8DA3);
}

/// Big headings: tight and heavy.
TextStyle head(double size, {Color? color}) =>
    TextStyle(fontSize: size, fontWeight: FontWeight.w800, letterSpacing: -0.6, height: 1.08, color: color ?? C.ink);

ThemeData tallyTheme() => ThemeData(
      useMaterial3: true,
      brightness: C.p.light ? Brightness.light : Brightness.dark,
      colorScheme: ColorScheme.fromSeed(seedColor: C.blue, brightness: C.p.light ? Brightness.light : Brightness.dark, surface: C.ground, primary: C.blue),
      scaffoldBackgroundColor: C.ground,
      splashFactory: InkSparkle.splashFactory,
      textTheme: TextTheme(bodyMedium: TextStyle(fontSize: 15, color: C.ink, height: 1.3)),
    );

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState app, required super.child}) : super(notifier: app);
  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

bool isWide(BuildContext context) => MediaQuery.sizeOf(context).width >= 900;

/// Keeps content a comfortable width on an iPad.
class Narrow extends StatelessWidget {
  const Narrow({super.key, required this.child, this.width = 760});
  final Widget child;
  final double width;
  @override
  Widget build(BuildContext context) =>
      Align(alignment: Alignment.topCenter, child: ConstrainedBox(constraints: BoxConstraints(maxWidth: width), child: child));
}

class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.bg, this.fg = C.night, this.icon});
  final String text;
  final Color bg;
  final Color fg;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 14, color: fg), const SizedBox(width: 5)],
          Text(text, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: fg, height: 1.1)),
        ]),
      );
}

/// The main button of a screen: 52 high, rounded.
class BigButton extends StatelessWidget {
  const BigButton(this.label, {super.key, required this.onTap, this.bg = Colors.white, this.fg = C.night, this.arrow = false, this.border, this.height = 52});
  final String label;
  final VoidCallback? onTap;
  final Color bg;
  final Color fg;
  final bool arrow;
  final Color? border;
  final double height;
  @override
  Widget build(BuildContext context) => Opacity(
        opacity: onTap == null ? 0.45 : 1,
        child: Material(
          color: bg,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: border == null ? BorderSide.none : BorderSide(color: border!, width: 1.5),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: height),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  Flexible(
                    child: Text(label,
                        textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: fg, height: 1.15)),
                  ),
                  if (arrow) ...[const SizedBox(width: 6), Icon(Icons.arrow_forward_rounded, size: 19, color: fg)],
                ]),
              ),
            ),
          ),
        ),
      );
}

/// A photo from the library, cropped to fill its box.
class Shot extends StatelessWidget {
  const Shot(this.photo, {super.key, this.px = 300, this.fit = BoxFit.cover});
  final Photo photo;
  final int px;
  final BoxFit fit;
  @override
  Widget build(BuildContext context) => AppScope.of(context).source.image(photo, px: px, fit: fit);
}

String clock(int seconds) {
  final m = seconds ~/ 60, s = seconds % 60;
  if (m >= 60) return '${m ~/ 60}:${(m % 60).toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  return '$m:${s.toString().padLeft(2, '0')}';
}

/// The storage ring on the home card.
class RingPainter extends CustomPainter {
  RingPainter(this.parts);

  /// (share of the whole, colour), drawn one after another from the top.
  final List<(double, Color)> parts;

  @override
  void paint(Canvas canvas, Size size) {
    const w = 13.0;
    final rect = Offset.zero & size;
    final r = rect.deflate(w / 2);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..color = C.track;
    canvas.drawArc(r, 0, math.pi * 2, false, p);
    var at = -math.pi / 2;
    for (final (share, colour) in parts) {
      if (share <= 0) continue;
      final sweep = share * math.pi * 2;
      canvas.drawArc(r, at, math.max(sweep - 0.03, 0.01), false, p..color = colour);
      at += sweep;
    }
  }

  @override
  bool shouldRepaint(RingPainter old) => true;
}

/// Full-screen look at one photo: pinch to zoom.
void showPhoto(BuildContext context, Photo p) {
  Navigator.of(context).push(PageRouteBuilder<void>(
    opaque: false,
    barrierColor: Colors.black,
    pageBuilder: (context, _, _) => Scaffold(
      backgroundColor: Colors.black,
      body: Stack(fit: StackFit.expand, children: [
        InteractiveViewer(maxScale: 5, child: Shot(p, px: 1600, fit: BoxFit.contain)),
        SafeArea(
          child: Align(
            alignment: Alignment.topRight,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: Colors.white24, foregroundColor: Colors.white, minimumSize: const Size(44, 44)),
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded),
                tooltip: 'Close',
              ),
            ),
          ),
        ),
        SafeArea(
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                '${dateText(p.taken, time: true, year: true)}  ·  ${sizeText(p.bytes)}${p.isVideo ? '  ·  video ${clock(p.seconds)}' : ''}',
                style: const TextStyle(color: Colors.white, fontSize: 14),
              ),
            ),
          ),
        ),
      ]),
    ),
  ));
}

/// The top row of a light screen: back, title, and an optional action on the right.
class TopRow extends StatelessWidget {
  const TopRow({super.key, required this.title, this.sub, this.action, this.dark = false});
  final String title;
  final String? sub;
  final Widget? action;
  final bool dark;
  @override
  Widget build(BuildContext context) {
    final fg = dark ? Colors.white : C.ink;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 12, 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          TextButton.icon(
            onPressed: () => Navigator.of(context).maybePop(),
            style: TextButton.styleFrom(foregroundColor: dark ? C.sky : C.blue, minimumSize: const Size(44, 44)),
            icon: const Icon(Icons.chevron_left_rounded, size: 24),
            label: const Text('Back', style: TextStyle(fontSize: 16)),
          ),
          const Spacer(),
          ?action,
        ]),
        Padding(
          padding: const EdgeInsets.only(left: 12, top: 2),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: head(26, color: fg)),
            if (sub != null) ...[
              const SizedBox(height: 6),
              Text(sub!, style: TextStyle(fontSize: 14, color: dark ? C.soft : C.muted, height: 1.3)),
            ],
          ]),
        ),
      ]),
    );
  }
}
