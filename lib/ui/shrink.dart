// Make smaller copies of big videos and photos, and cut a video shorter.
// The original stays until the user has the smaller copy and says the original can go.
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../state.dart';
import 'common.dart';
import 'grid.dart';

void openShrink(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ShrinkScreen()));

class ShrinkScreen extends StatefulWidget {
  const ShrinkScreen({super.key});
  @override
  State<ShrinkScreen> createState() => _ShrinkState();
}

class _ShrinkState extends State<ShrinkScreen> {
  bool videos = true;
  String videoSize = '1080';
  String photoSize = 'same';
  final Set<String> picked = {};
  ShrinkReport? report;
  int? deleted;

  String get _size => videos ? videoSize : photoSize;

  Future<void> _run(AppState app, List<Photo> ps, {double? start, double? end, String? size}) async {
    final r = await app.shrink(ps, size: size ?? _size, start: start, end: end);
    if (!mounted) return;
    setState(() {
      report = r;
      deleted = null;
      picked.clear();
    });
  }

  Future<void> _trim(AppState app, Photo p) async {
    var range = RangeValues(0, p.seconds.toDouble());
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, set) => AlertDialog(
          backgroundColor: C.card,
          title: Text('Cut this video shorter', style: head(20)),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            ClipRRect(borderRadius: BorderRadius.circular(12), child: SizedBox(height: 150, child: Shot(p, px: 400))),
            const SizedBox(height: 12),
            Text('Keep from ${clock(range.start.round())} to ${clock(range.end.round())}',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: C.ink)),
            RangeSlider(
              values: range,
              min: 0,
              max: p.seconds.toDouble(),
              divisions: p.seconds,
              activeColor: C.blue,
              labels: RangeLabels(clock(range.start.round()), clock(range.end.round())),
              onChanged: (v) {
                if (v.end - v.start >= 1) set(() => range = v);
              },
            ),
            Text('Drag the two ends. A new, shorter video is saved; the picture quality is not changed.',
                style: TextStyle(fontSize: 13, color: C.muted, height: 1.3)),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel', style: TextStyle(fontSize: 16))),
            TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save shorter video', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
          ],
        ),
      ),
    );
    if (go != true || !mounted) return;
    if (range.start <= 0 && range.end >= p.seconds) return;
    await _run(app, [p], start: range.start, end: range.end, size: 'same');
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final items = videos ? app.videos : app.bigPhotos;
    final chosen = [
      for (final p in items)
        if (picked.contains(p.id)) p
    ];
    final bytes = chosen.fold(0, (a, p) => a + (p.bytes > 0 ? p.bytes : 0));
    final cols = isWide(context) ? 6 : 3;
    return Scaffold(
      body: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TopRow(
            title: 'Make smaller',
            sub: videos
                ? 'Tick big videos to save a smaller copy. You decide about the originals afterwards. Tap and hold a video to cut it shorter.'
                : 'Tick big photos to save a lighter copy. You decide about the originals afterwards.',
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Narrow(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  _Choice('Videos', videos, () => setState(() { videos = true; picked.clear(); })),
                  const SizedBox(width: 8),
                  _Choice('Photos', !videos, () => setState(() { videos = false; picked.clear(); })),
                ]),
                const SizedBox(height: 8),
                Row(children: [
                  if (videos) ...[
                    _Choice('Full HD (best)', videoSize == '1080', () => setState(() => videoSize = '1080')),
                    const SizedBox(width: 8),
                    _Choice('HD (smallest)', videoSize == '720', () => setState(() => videoSize = '720')),
                  ] else ...[
                    _Choice('Same size, lighter', photoSize == 'same', () => setState(() => photoSize = 'same')),
                    const SizedBox(width: 8),
                    _Choice('Half size (smallest)', photoSize == 'half', () => setState(() => photoSize = 'half')),
                  ],
                ]),
                if (report != null) ...[const SizedBox(height: 10), _result(app, report!)],
              ]),
            ),
          ),
          Expanded(
            child: app.shrinking
                ? _working(app)
                : items.isEmpty
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(28),
                          child: Text(
                            app.scanning ? 'Still looking through your photos…' : (videos ? 'No big videos.' : 'No big photos.'),
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 16, color: C.muted),
                          ),
                        ),
                      )
                    : GridView.builder(
                        padding: const EdgeInsets.fromLTRB(14, 4, 14, 14),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisSpacing: 6, crossAxisSpacing: 6, childAspectRatio: 0.8),
                        itemCount: items.length,
                        itemBuilder: (context, n) {
                          final p = items[n];
                          final on = picked.contains(p.id);
                          return Semantics(
                            button: true,
                            label: '${p.isVideo ? 'Video' : 'Photo'} ${n + 1}, ${sizeText(p.bytes)}, ${on ? 'ticked' : 'not ticked'}',
                            child: GestureDetector(
                              onTap: () => setState(() => on ? picked.remove(p.id) : picked.add(p.id)),
                              onLongPress: () => p.isVideo && p.seconds >= 3 ? _trim(app, p) : showPhoto(context, p),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(12),
                                child: Stack(fit: StackFit.expand, children: [
                                  ColoredBox(color: C.line, child: Shot(p, px: 300)),
                                  if (on) Container(decoration: BoxDecoration(border: Border.all(color: C.blue, width: 3), borderRadius: BorderRadius.circular(12), color: Colors.white24)),
                                  Positioned(
                                    left: 5,
                                    bottom: 5,
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                                      decoration: BoxDecoration(color: C.night.withValues(alpha: 0.8), borderRadius: BorderRadius.circular(7)),
                                      child: Text(
                                        '${sizeText(p.bytes)}${p.isVideo ? ' · ${clock(p.seconds)}' : ''}',
                                        style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600),
                                      ),
                                    ),
                                  ),
                                  Positioned(
                                    right: 5,
                                    top: 5,
                                    child: Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(color: on ? C.blue : Colors.black26, shape: BoxShape.circle, border: Border.all(color: Colors.white, width: 2)),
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
          if (!app.shrinking)
            BottomBar(
              text: chosen.isEmpty ? 'Nothing ticked' : '${countText(chosen.length)} ticked · ${sizeText(bytes)} now',
              label: 'Shrink',
              onTap: chosen.isEmpty ? null : () => _run(app, chosen),
            ),
        ]),
      ),
    );
  }

  Widget _working(AppState app) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Narrow(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('Making smaller copies', style: head(22)),
              const SizedBox(height: 8),
              Text('${countText(app.shrinkAt)} of ${countText(app.shrinkOf)}', style: TextStyle(fontSize: 16, color: C.muted)),
              const SizedBox(height: 16),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: app.shrinkPart < 0 ? null : app.shrinkPart.clamp(0.0, 1.0),
                  minHeight: 8,
                  backgroundColor: C.line,
                  color: C.blue,
                ),
              ),
              const SizedBox(height: 14),
              Text('Keep Tally Finder open until this is done. Long videos take a few minutes.',
                  textAlign: TextAlign.center, style: TextStyle(fontSize: 14, color: C.muted, height: 1.3)),
              const SizedBox(height: 10),
              TextButton(onPressed: app.stopShrinking, child: const Text('Stop after this one', style: TextStyle(fontSize: 16))),
            ]),
          ),
        ),
      );

  Widget _result(AppState app, ShrinkReport r) {
    final lines = <String>[
      if (r.made.isNotEmpty)
        '${countText(r.made.length)} smaller ${r.made.length == 1 ? 'copy' : 'copies'} saved: ${sizeText(r.before)} became ${sizeText(r.after)}.',
      if (r.skipped > 0) '${countText(r.skipped)} left alone: already as small as they will go.',
      if (r.failed > 0) '${countText(r.failed)} could not be done. ${r.why}',
      if (r.made.isEmpty && r.skipped == 0 && r.failed == 0) 'Nothing was changed.',
    ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: C.note, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final l in lines) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(l, style: TextStyle(fontSize: 14, color: C.ink, height: 1.3))),
        if (deleted != null)
          Text(
            deleted == 0
                ? 'The originals were kept.'
                : '${countText(deleted!)} ${deleted == 1 ? 'original' : 'originals'} moved to Recently Deleted. They stay there 30 days.',
            style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: C.ink, height: 1.3),
          )
        else if (r.made.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text('Look at the copies in Photos first if you like. To free ${sizeText(r.saved > 0 ? r.saved : 0)}, the originals have to go.',
              style: TextStyle(fontSize: 13, color: C.muted, height: 1.3)),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: BigButton('Keep both', height: 46, bg: C.card, fg: C.ink, onTap: () => setState(() => report = null)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: BigButton(
                'Delete originals',
                height: 46,
                bg: C.red,
                fg: C.onRed,
                onTap: () async {
                  final n = await app.deleteOriginals(r.made);
                  if (mounted) setState(() => deleted = n);
                },
              ),
            ),
          ]),
        ],
      ]),
    );
  }
}

class _Choice extends StatelessWidget {
  const _Choice(this.label, this.on, this.onTap);
  final String label;
  final bool on;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: on ? C.strong : C.card,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: on ? C.strong : C.line),
              ),
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: on ? C.onStrong : C.ink)),
            ),
          ),
        ),
      );
}
