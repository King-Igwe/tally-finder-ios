// Review: what is marked, what happens when you press Delete, then the result.
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../state.dart';
import 'common.dart';
import 'flow.dart';

class ReviewScreen extends StatefulWidget {
  const ReviewScreen({super.key});
  @override
  State<ReviewScreen> createState() => _ReviewState();
}

class _ReviewState extends State<ReviewScreen> {
  bool busy = false;

  Future<void> _delete(AppState app) async {
    setState(() => busy = true);
    final r = await app.deleteBasket();
    if (!mounted) return;
    setState(() => busy = false);
    if (r.photos + r.files == 0) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(r.refused ? 'Nothing was deleted. Everything is still marked if you change your mind.' : 'Nothing could be deleted.'),
      ));
      return;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => DoneScreen(r)));
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final rows = <(Kind, String, int, int)>[];
    const names = {
      Kind.similar: 'Similar photos',
      Kind.exact: 'Exact duplicates',
      Kind.blurry: 'Blurry and dark',
      Kind.screenshots: 'Old screenshots',
      Kind.videos: 'Big videos',
    };
    for (final e in names.entries) {
      final ps = app.basketOf(e.key);
      if (ps.isNotEmpty) rows.add((e.key, e.value, ps.length, ps.fold(0, (a, p) => a + (p.bytes > 0 ? p.bytes : 0))));
    }
    final fs = app.basketFiles;
    if (fs.isNotEmpty) rows.add((Kind.files, 'Duplicate files', fs.length, fs.fold(0, (a, f) => a + f.bytes)));
    final n = app.basketCount;
    final hasPhotos = app.basket.isNotEmpty, hasFiles = fs.isNotEmpty;
    final device = isWide(context) ? 'iPad' : 'iPhone';
    return Scaffold(
      body: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const TopRow(title: 'Review'),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 6, 18, 16),
              child: Narrow(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Container(
                    padding: const EdgeInsets.all(22),
                    decoration: BoxDecoration(color: C.navy, borderRadius: BorderRadius.circular(28)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(n == 0 ? 'Nothing marked yet' : 'You get back', style: const TextStyle(fontSize: 15, color: C.soft)),
                      const SizedBox(height: 4),
                      Text(n == 0 ? '0 MB' : sizeText(app.basketBytes), style: head(46, color: C.mint)),
                      const SizedBox(height: 6),
                      Text(
                        n == 0 ? 'Go back and tick what you don’t need.' : '${countText(n)} ${n == 1 ? 'item' : 'items'} marked. Nothing has been deleted yet.',
                        style: const TextStyle(fontSize: 14, color: C.soft),
                      ),
                    ]),
                  ),
                  const SizedBox(height: 14),
                  if (rows.isNotEmpty)
                    Container(
                      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
                      child: Column(children: [
                        for (final (i, (kind, name, count, bytes)) in rows.indexed) ...[
                          if (i > 0) const Divider(height: 1, color: C.line, indent: 14, endIndent: 14),
                          Padding(
                            padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
                            child: Row(children: [
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text(name, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                                  Text('${countText(count)} · ${sizeText(bytes)}', style: const TextStyle(fontSize: 13, color: C.muted)),
                                ]),
                              ),
                              TextButton(
                                onPressed: busy ? null : () => openKind(context, kind, back: true),
                                style: TextButton.styleFrom(minimumSize: const Size(64, 44)),
                                child: const Text('Check', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                              ),
                            ]),
                          ),
                        ],
                      ]),
                    ),
                  if (n > 0) ...[
                    const SizedBox(height: 18),
                    const _Step(1, 'You press Delete', 'Only what is listed above goes.'),
                    if (hasPhotos) ...[
                      _Step(2, '$device asks once', 'Apple shows its own question for the photos. Tap Delete there.'),
                      const _Step(3, '30 days to undo', 'Photos wait in Recently Deleted in the Photos app. Empty that album to get the space back today.'),
                    ],
                    if (hasFiles) _Step(hasPhotos ? 4 : 2, 'Files go straight away', 'Duplicate files are removed for good, with no 30 days.'),
                  ],
                ]),
              ),
            ),
          ),
          if (n > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 8, 18, 10),
              child: Narrow(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  BigButton(
                    busy ? 'Deleting…' : 'Delete ${countText(n)} ${n == 1 ? 'item' : 'items'}',
                    onTap: busy ? null : () => _delete(app),
                    bg: C.red,
                    fg: Colors.white,
                    height: 54,
                  ),
                  TextButton(
                    onPressed: busy ? null : () => Navigator.of(context).popUntil((r) => r.isFirst),
                    style: TextButton.styleFrom(minimumSize: const Size(44, 46)),
                    child: const Text('Not now, keep everything', style: TextStyle(fontSize: 15)),
                  ),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step(this.n, this.title, this.text);
  final int n;
  final String title;
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 30,
            height: 30,
            decoration: const BoxDecoration(color: C.navy, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text('$n', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 2),
              Text(text, style: const TextStyle(fontSize: 13, color: C.muted, height: 1.3)),
            ]),
          ),
        ]),
      );
}

class DoneScreen extends StatelessWidget {
  const DoneScreen(this.result, {super.key});
  final DeleteResult result;
  @override
  Widget build(BuildContext context) {
    final r = result;
    final parts = [
      if (r.photos > 0) '${countText(r.photos)} ${r.photos == 1 ? 'photo or video' : 'photos and videos'}',
      if (r.files > 0) '${countText(r.files)} ${r.files == 1 ? 'file' : 'files'}',
    ];
    return Scaffold(
      backgroundColor: C.navy,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Narrow(
            width: 520,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              const Spacer(),
              const Align(alignment: Alignment.centerLeft, child: Icon(Icons.check_circle_rounded, color: C.mint, size: 64)),
              const SizedBox(height: 18),
              Text('Deleted ${sizeText(r.bytes)}', style: head(40, color: Colors.white)),
              const SizedBox(height: 8),
              Text('${parts.join(' and ')} gone.', style: const TextStyle(fontSize: 16, color: C.soft)),
              if (r.photos > 0) ...[
                const SizedBox(height: 18),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: C.track, borderRadius: BorderRadius.circular(18)),
                  child: const Text(
                    'To get the space back today: open Photos, go to Recently Deleted and tap Delete All. Otherwise it frees itself in 30 days, and until then you can still undo.',
                    style: TextStyle(fontSize: 14, color: Colors.white, height: 1.35),
                  ),
                ),
              ],
              const Spacer(),
              BigButton('Back to Home', onTap: () => Navigator.of(context).popUntil((route) => route.isFirst), height: 54),
            ]),
          ),
        ),
      ),
    );
  }
}
