// Colours, type and small pieces every screen shares.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../state.dart';

class C {
  static const navy = Color(0xFF0F1B2D);
  static const dark = Color(0xFF0C1320);
  static const ground = Color(0xFFF4F6F9);
  static const mint = Color(0xFF6FE0A0);
  static const coral = Color(0xFFFF9D8C);
  static const blue = Color(0xFF0B6BCB);
  static const sky = Color(0xFF8EC2FF);
  static const muted = Color(0xFF4A5A70);
  static const soft = Color(0xFFA9B8CC);
  static const line = Color(0xFFE2E7EE);
  static const track = Color(0xFF23344D);
  static const edge = Color(0xFF3A4C66);
  static const purple = Color(0xFFB79CF0);
  static const amber = Color(0xFFFFB45C);
  static const grey = Color(0xFF7D8DA3);
  static const green = Color(0xFF1F8A4C);
  static const red = Color(0xFFC4312B);
}

/// Big headings: tight and heavy.
TextStyle head(double size, {Color color = C.navy}) =>
    TextStyle(fontSize: size, fontWeight: FontWeight.w800, letterSpacing: -0.6, height: 1.08, color: color);

ThemeData tallyTheme() => ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: C.blue, surface: C.ground),
      scaffoldBackgroundColor: C.ground,
      splashFactory: InkSparkle.splashFactory,
      textTheme: const TextTheme(bodyMedium: TextStyle(fontSize: 15, color: C.navy, height: 1.3)),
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
  const Pill(this.text, {super.key, required this.bg, this.fg = C.dark, this.icon});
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
  const BigButton(this.label, {super.key, required this.onTap, this.bg = Colors.white, this.fg = C.dark, this.arrow = false, this.border, this.height = 52});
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
    final fg = dark ? Colors.white : C.navy;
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
