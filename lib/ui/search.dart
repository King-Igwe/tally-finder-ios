// Search: photos by the words in them or what they show, files by name or by the words inside.
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../state.dart';
import '../vision.dart';
import 'common.dart';

class SearchScreen extends StatefulWidget {
  const SearchScreen({super.key});
  @override
  State<SearchScreen> createState() => _SearchState();
}

class _SearchState extends State<SearchScreen> {
  final box = TextEditingController();
  int what = 0;

  @override
  void dispose() {
    box.dispose();
    super.dispose();
  }

  void _try(String word) {
    box.text = word;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final q = box.text.trim();
    final found = app.search(q, what: what);
    final photos = [
      for (final f in found)
        if (f.photo != null) f.photo!
    ];
    final files = [
      for (final f in found)
        if (f.file != null) f
    ];
    final cols = isWide(context) ? 6 : 3;
    return SafeArea(
      bottom: false,
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        behavior: HitTestBehavior.translucent,
        child: CustomScrollView(slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 14, 18, 0),
            sliver: SliverToBoxAdapter(
              child: Narrow(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text('Find anything', style: head(30)),
                  const SizedBox(height: 14),
                  TextField(
                    controller: box,
                    onChanged: (_) => setState(() {}),
                    textInputAction: TextInputAction.search,
                    style: const TextStyle(fontSize: 18),
                    decoration: InputDecoration(
                      hintText: 'receipt, dog, passport…',
                      prefixIcon: const Icon(Icons.search_rounded, size: 26),
                      suffixIcon: q.isEmpty
                          ? null
                          : IconButton(
                              icon: const Icon(Icons.cancel_rounded),
                              tooltip: 'Clear',
                              onPressed: () {
                                box.clear();
                                setState(() {});
                              },
                            ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: const EdgeInsets.symmetric(vertical: 16),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: BorderSide.none),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(18), borderSide: const BorderSide(color: C.blue, width: 2)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(children: [
                    for (final (n, label) in const ['Everything', 'Photos', 'Files'].indexed) ...[
                      if (n > 0) const SizedBox(width: 8),
                      ChoiceChip(
                        label: Text(label),
                        selected: what == n,
                        onSelected: (_) => setState(() => what = n),
                        showCheckmark: false,
                        selectedColor: C.navy,
                        backgroundColor: Colors.white,
                        side: BorderSide.none,
                        labelStyle: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: what == n ? Colors.white : C.navy),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                        materialTapTargetSize: MaterialTapTargetSize.padded,
                      ),
                    ],
                  ]),
                  const SizedBox(height: 14),
                  if (q.isEmpty) _Intro(app, _try),
                  if (q.isNotEmpty && found.isEmpty) _Nothing(app, q),
                  if (photos.isNotEmpty) _Label('${countText(photos.length)} ${photos.length == 1 ? 'photo' : 'photos'}'),
                ]),
              ),
            ),
          ),
          if (photos.isNotEmpty)
            SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: isWide(context) ? (MediaQuery.sizeOf(context).width - 760) / 2 + 18 : 18),
              sliver: SliverGrid.builder(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisSpacing: 6, crossAxisSpacing: 6),
                itemCount: photos.length,
                itemBuilder: (context, n) => GestureDetector(
                  onTap: () => showPhoto(context, photos[n]),
                  child: ClipRRect(borderRadius: BorderRadius.circular(12), child: ColoredBox(color: C.line, child: Shot(photos[n], px: 300))),
                ),
              ),
            ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(18, 0, 18, 24),
            sliver: SliverToBoxAdapter(
              child: Narrow(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (files.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    _Label('${countText(files.length)} ${files.length == 1 ? 'file' : 'files'}'),
                    for (final f in files) _FileRow(f, q),
                  ],
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: C.muted)),
      );
}

String _reading(AppState app) {
  if (app.source.isDemo) return 'Sample photos: try “receipt”, “beach” or “lease”.';
  if (!Vision.available) return '';
  if (app.readTotal == 0) return 'Tally reads the words in your photos on this device, so you can search them.';
  if (app.readDone >= app.readTotal) return 'Tally has read all ${countText(app.readTotal)} photos.';
  if (!app.readForSearch) return 'Reading photos is switched off in Settings. ${countText(app.readDone)} of ${countText(app.readTotal)} read so far.';
  return 'Tally has read ${countText(app.readDone)} of ${countText(app.readTotal)} photos. It carries on while the app is open; newest first.';
}

class _Intro extends StatelessWidget {
  const _Intro(this.app, this.onTry);
  final AppState app;
  final void Function(String) onTry;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Type a word', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          const Text(
            'Tally looks for it in the words inside your photos and screenshots, in what a photo shows, and in the names and words of your files.',
            style: TextStyle(fontSize: 14, color: C.muted, height: 1.35),
          ),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 4, children: [
            for (final w in const ['receipt', 'screenshot', 'dog', 'food', 'video'])
              ActionChip(
                label: Text(w),
                onPressed: () => onTry(w),
                backgroundColor: C.ground,
                side: BorderSide.none,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
              ),
          ]),
          if (_reading(app).isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(_reading(app), style: const TextStyle(fontSize: 13, color: C.muted, height: 1.3)),
            if (app.reading && app.readTotal > 0) ...[
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(value: app.readDone / app.readTotal, minHeight: 5, backgroundColor: C.line, color: C.blue),
              ),
            ],
          ],
        ]),
      );
}

class _Nothing extends StatelessWidget {
  const _Nothing(this.app, this.q);
  final AppState app;
  final String q;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Nothing found for “$q”', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(
            ['Try one shorter word.', _reading(app)].where((s) => s.isNotEmpty).join(' '),
            style: const TextStyle(fontSize: 14, color: C.muted, height: 1.35),
          ),
        ]),
      );
}

/// [text] with every match of the search words in bold on a yellow marker.
List<TextSpan> marked(String text, String query) {
  final words = query.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return [TextSpan(text: text)];
  final low = text.toLowerCase();
  final out = <TextSpan>[];
  var at = 0;
  while (at < text.length) {
    var best = -1, len = 0;
    for (final w in words) {
      final i = low.indexOf(w, at);
      if (i >= 0 && (best < 0 || i < best)) {
        best = i;
        len = w.length;
      }
    }
    if (best < 0) break;
    if (best > at) out.add(TextSpan(text: text.substring(at, best)));
    out.add(TextSpan(
      text: text.substring(best, best + len),
      style: const TextStyle(fontWeight: FontWeight.w700, backgroundColor: Color(0xFFFFE9A8), color: C.navy),
    ));
    at = best + len;
  }
  if (at < text.length) out.add(TextSpan(text: text.substring(at)));
  return out;
}

class _FileRow extends StatelessWidget {
  const _FileRow(this.found, this.q);
  final Found found;
  final String q;
  @override
  Widget build(BuildContext context) {
    final f = found.file!;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.description_outlined, color: C.green),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(children: marked(f.name, q)), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
            if (found.snippet.isNotEmpty) ...[
              const SizedBox(height: 3),
              Text.rich(TextSpan(children: marked(found.snippet, q)), maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, color: C.muted, height: 1.3)),
            ],
            const SizedBox(height: 3),
            Text('${f.folder} · ${sizeText(f.bytes)} · ${dateText(f.modified, year: true)}', style: const TextStyle(fontSize: 12, color: C.muted)),
          ]),
        ),
      ]),
    );
  }
}
