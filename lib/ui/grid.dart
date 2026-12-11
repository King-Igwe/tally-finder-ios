// A grid to tick photos or videos for deleting: big videos, spare copies, old screenshots, blurry and dark.
import 'package:material_ui/material_ui.dart';

import '../analysis.dart';
import '../models.dart';
import 'common.dart';

class GridScreen extends StatefulWidget {
  const GridScreen({super.key, required this.kind, required this.onNext, required this.nextLabel});
  final Kind kind;
  final VoidCallback onNext;
  final String nextLabel;
  @override
  State<GridScreen> createState() => _GridState();
}

class _GridState extends State<GridScreen> {
  bool _opened = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_opened) {
      _opened = true;
      final app = AppScope.of(context);
      WidgetsBinding.instance.addPostFrameCallback((_) => app.open(widget.kind));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final kind = widget.kind;
    final (title, sub, empty) = switch (kind) {
      Kind.videos => ('Big videos', 'Biggest first. Tick the ones you don’t need.', 'No big videos.'),
      Kind.exact => ('Exact duplicates', 'The very same photo saved more than once. You keep one of each; these are the spare copies.', 'No spare copies found.'),
      Kind.screenshots => ('Old screenshots', 'Screenshots over 30 days old. Tick the ones you don’t need.', 'No old screenshots.'),
      _ => ('Blurry and dark', 'Photos that came out blurred or too dark to see. Tap and hold to look closer.', 'No blurry or dark photos found.'),
    };
    final items = switch (kind) {
      Kind.videos => app.videos,
      Kind.exact => [for (final g in app.exact) ...g.skip(1)],
      Kind.screenshots => app.screenshots,
      _ => app.blurry,
    };
    final marked = [
      for (final p in items)
        if (app.basket.contains(p.id)) p
    ];
    final bytes = marked.fold(0, (a, p) => a + (p.bytes > 0 ? p.bytes : 0));
    final all = items.isNotEmpty && marked.length == items.where((p) => !p.favourite).length;
    final cols = isWide(context) ? 6 : 3;
    return Scaffold(
      body: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TopRow(
            title: title,
            sub: sub,
            action: items.isEmpty
                ? null
                : TextButton(
                    onPressed: () => app.setAll(items, !all),
                    style: TextButton.styleFrom(minimumSize: const Size(44, 44)),
                    child: Text(all ? 'Untick all' : 'Tick all', style: const TextStyle(fontSize: 16)),
                  ),
          ),
          Expanded(
            child: items.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(28),
                      child: Text(app.scanning ? 'Still looking through your photos…' : empty,
                          textAlign: TextAlign.center, style: const TextStyle(fontSize: 16, color: C.muted)),
                    ),
                  )
                : GridView.builder(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cols,
                      mainAxisSpacing: 6,
                      crossAxisSpacing: 6,
                      childAspectRatio: kind == Kind.screenshots ? 0.62 : 0.8,
                    ),
                    itemCount: items.length,
                    itemBuilder: (context, n) {
                      final p = items[n];
                      final on = app.basket.contains(p.id);
                      final tag = p.isVideo
                          ? clock(p.seconds)
                          : kind == Kind.blurry
                              ? (isDark(p) ? 'Dark' : 'Blurry')
                              : null;
                      return Semantics(
                        button: true,
                        label: '${p.isVideo ? 'Video' : 'Photo'} ${n + 1}, ${sizeText(p.bytes)}, ${on ? 'marked to delete' : 'keeping'}',
                        child: GestureDetector(
                          onTap: p.favourite ? null : () => app.toggle(p),
                          onLongPress: () => showPhoto(context, p),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Stack(fit: StackFit.expand, children: [
                              ColoredBox(color: C.line, child: Shot(p, px: 300)),
                              if (on) Container(decoration: BoxDecoration(border: Border.all(color: C.red, width: 3), borderRadius: BorderRadius.circular(12), color: Colors.white38)),
                              Positioned(
                                left: 5,
                                bottom: 5,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                  decoration: BoxDecoration(color: C.dark.withValues(alpha: 0.8), borderRadius: BorderRadius.circular(7)),
                                  child: Text(
                                    '${sizeText(p.bytes)}${tag == null ? '' : ' · $tag'}',
                                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ),
                              Positioned(
                                right: 5,
                                top: 5,
                                child: p.favourite
                                    ? const Icon(Icons.favorite_rounded, color: Colors.white, size: 22)
                                    : Container(
                                        width: 24,
                                        height: 24,
                                        decoration: BoxDecoration(
                                          color: on ? C.red : Colors.black26,
                                          shape: BoxShape.circle,
                                          border: Border.all(color: Colors.white, width: 2),
                                        ),
                                        child: on ? const Icon(Icons.check_rounded, size: 15, color: Colors.white) : null,
                                      ),
                              ),
                            ]),
                          ),
                        ),
                      );
                    },
                  ),
          ),
          BottomBar(
            text: marked.isEmpty ? 'Nothing ticked' : '${countText(marked.length)} ticked · frees ${sizeText(bytes)}',
            label: widget.nextLabel,
            onTap: widget.onNext,
          ),
        ]),
      ),
    );
  }
}

/// The strip under a list: what is ticked, and the way on.
class BottomBar extends StatelessWidget {
  const BottomBar({super.key, required this.text, required this.label, required this.onTap});
  final String text;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Container(
        decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: C.line))),
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: Narrow(
          child: Row(children: [
            Expanded(child: Text(text, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
            SizedBox(width: 150, child: BigButton(label, onTap: onTap, bg: C.navy, fg: Colors.white, arrow: true)),
          ]),
        ),
      );
}
