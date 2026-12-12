// Pick the best of photos that are almost the same. Dark, so the photos stand out.
import 'package:material_ui/material_ui.dart';

import '../models.dart';
import '../state.dart';
import 'common.dart';
import 'flow.dart';

class PickerScreen extends StatefulWidget {
  const PickerScreen({super.key, required this.onDone, required this.doneLabel});
  final VoidCallback onDone;
  final String doneLabel;
  @override
  State<PickerScreen> createState() => _PickerState();
}

class _PickerState extends State<PickerScreen> {
  late AppState app;
  List<PhotoGroup> groups = const [];
  int i = 0;
  Set<String> keep = {};
  String view = '';
  bool edited = false;
  int seenBest = -1;
  bool _started = false;

  PhotoGroup get g => groups[i];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    app = AppScope.of(context);
    if (!_started) {
      _started = true;
      groups = List.of(app.similar);
      // Start at the first group not yet done.
      final at = groups.indexWhere((x) => !app.confirmed.contains(app.keyOf(x)));
      _show(at < 0 ? 0 : at, notify: false);
    } else if (groups.isNotEmpty && !edited && g.best != seenBest) {
      // Tally finished its closer look and changed its mind before the user touched anything.
      _show(i, notify: false);
    }
  }

  void _show(int index, {bool notify = true}) {
    if (groups.isEmpty) return;
    i = index;
    keep = app.keepOf(g);
    view = g.photos[g.best].id;
    seenBest = g.best;
    edited = false;
    app.lookFirst(g);
    if (notify) setState(() {});
  }

  void _next() {
    app.confirm(g, keep);
    _step();
  }

  /// Back to the group before this one, with the choice made there still in place.
  void _back() {
    if (i > 0) _show(i - 1);
  }

  /// Marks this group as chosen and goes straight to the Review screen, where deleting happens.
  void _reviewNow() {
    app.confirm(g, keep);
    openReview(context);
  }

  /// One tap for everything: this group as chosen, Tally's pick in all the others, then the Review screen.
  void _acceptAll() {
    app.confirm(g, keep);
    app.confirmAll();
    openReview(context);
  }

  void _step() {
    if (i + 1 < groups.length) {
      _show(i + 1);
    } else {
      widget.onDone();
    }
  }

  void _toggle(Photo p) {
    if (p.favourite) return;
    setState(() {
      edited = true;
      if (!keep.remove(p.id)) keep.add(p.id);
    });
  }

  int get _frees => g.photos.where((p) => !keep.contains(p.id)).fold(0, (a, p) => a + (p.bytes > 0 ? p.bytes : 0));

  String get _summary {
    final n = keep.length;
    return 'Keeping ${n == 0 ? 'none' : n} · deleting ${g.photos.length - n}';
  }

  List<(String, bool)> _checks(int index) {
    if (!g.judged) return const [];
    final v = g.verdicts[index];
    return [
      ('Sharp', v.sharpOk),
      if (v.eyesOk != null) ('Eyes open', v.eyesOk!) else ('Well lit', v.lightOk),
      ('Clear view', v.clearOk),
    ];
  }

  @override
  Widget build(BuildContext context) {
    if (groups.isEmpty) {
      return Scaffold(
        backgroundColor: C.dark,
        body: SafeArea(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const TopRow(title: 'Similar photos', dark: true),
            const Spacer(),
            Padding(
              padding: const EdgeInsets.all(28),
              child: Text(
                app.scanning ? 'Still looking through your photos. Groups show up here as Tally finds them.' : 'No photos that are almost the same. Nothing to do here.',
                textAlign: TextAlign.center,
                style: TextStyle(color: C.soft, fontSize: 16, height: 1.35),
              ),
            ),
            const Spacer(),
            Padding(padding: const EdgeInsets.all(16), child: BigButton(widget.doneLabel, onTap: widget.onDone, arrow: true)),
          ]),
        ),
      );
    }
    return Scaffold(
      backgroundColor: C.dark,
      body: SafeArea(child: isWide(context) ? _wide(context) : _phone(context)),
    );
  }

  // ------------------------------------------------------------ iPhone

  Widget _phone(BuildContext context) {
    final at = g.photos.indexWhere((p) => p.id == view);
    final sel = g.photos[at < 0 ? 0 : at];
    final idx = at < 0 ? 0 : at;
    final kept = keep.contains(sel.id);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      _header(context),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(value: (i + 1) / groups.length, minHeight: 4, backgroundColor: C.track, color: C.mint),
          ),
          const SizedBox(height: 10),
          Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Expanded(child: Text('${g.photos.length} photos, almost the same', style: head(22, color: Colors.white))),
            Text(dateText(g.photos.first.taken, time: true), style: TextStyle(fontSize: 13, color: C.soft)),
          ]),
        ]),
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: GestureDetector(
            onTap: () => showPhoto(context, sel),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(22),
              child: Stack(fit: StackFit.expand, children: [
                ColoredBox(color: C.track, child: Shot(sel, px: 1200, key: ValueKey(sel.id))),
                if (g.judged && idx == g.best)
                  const Positioned(top: 12, left: 12, child: Pill('Tally’s pick', bg: C.night, fg: C.mint, icon: Icons.star_rounded)),
                Positioned(top: 12, right: 12, child: Pill(kept ? 'Keep' : 'Delete', bg: kept ? C.mint : C.coral)),
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: 12,
                  child: Row(children: [
                    for (final (n, (label, ok)) in _checks(idx).indexed) ...[
                      if (n > 0) const SizedBox(width: 6),
                      Expanded(child: _Check(label, ok)),
                    ],
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      SizedBox(
        height: 84,
        child: g.photos.length <= 4
            ? Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(children: [
                  for (final (n, p) in g.photos.indexed) ...[
                    if (n > 0) const SizedBox(width: 8),
                    Expanded(child: _thumb(p, n)),
                  ],
                  for (var n = g.photos.length; n < 4; n++) ...[const SizedBox(width: 8), const Spacer()],
                ]),
              )
            : ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: g.photos.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, n) => SizedBox(width: 78, child: _thumb(g.photos[n], n)),
              ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Text(
          g.judged ? g.verdicts[idx].note : 'Checking…',
          textAlign: TextAlign.center,
          maxLines: 2,
          style: TextStyle(fontSize: 13, color: C.soft),
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(children: [
          Row(children: [
            Expanded(child: Text(_summary, style: TextStyle(fontSize: 14, color: C.soft))),
            Text('Frees ${sizeText(_frees)}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: C.mint)),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: BigButton(
                sel.favourite ? 'Favourite: kept' : (kept ? 'Don’t keep this one' : 'Keep this one too'),
                onTap: sel.favourite ? null : () => _toggle(sel),
                bg: Colors.transparent,
                fg: Colors.white,
                border: C.edge,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: BigButton(i + 1 < groups.length ? 'Next group' : widget.doneLabel, onTap: _next, arrow: true)),
          ]),
          if (groups.length > 1) ...[
            const SizedBox(height: 8),
            BigButton('Accept Tally’s picks in all ${countText(groups.length)} groups', onTap: _acceptAll, bg: Colors.transparent, fg: C.mint, border: C.edge, height: 46),
          ],
          if (i + 1 < groups.length)
            TextButton(
              onPressed: _reviewNow,
              style: TextButton.styleFrom(foregroundColor: C.sky, minimumSize: const Size(44, 40)),
              child: const Text('Stop here and review what to delete', style: TextStyle(fontSize: 14)),
            ),
        ]),
      ),
    ]);
  }

  Widget _header(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 0, 6, 0),
        child: Row(children: [
          TextButton.icon(
            onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
            style: TextButton.styleFrom(foregroundColor: C.sky, minimumSize: const Size(44, 44)),
            icon: const Icon(Icons.chevron_left_rounded, size: 24),
            label: const Text('Home', style: TextStyle(fontSize: 16)),
          ),
          Expanded(
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              IconButton(
                onPressed: i > 0 ? _back : null,
                tooltip: 'Previous group',
                color: C.sky,
                disabledColor: C.edge,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                icon: const Icon(Icons.arrow_back_rounded, size: 22),
              ),
              Flexible(
                child: Text('Group ${i + 1} of ${countText(groups.length)}',
                    maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, color: C.soft)),
              ),
            ]),
          ),
          TextButton(
            onPressed: _step,
            style: TextButton.styleFrom(foregroundColor: C.sky, minimumSize: const Size(64, 44)),
            child: const Text('Skip', style: TextStyle(fontSize: 16)),
          ),
        ]),
      );

  Widget _thumb(Photo p, int n) {
    final kept = keep.contains(p.id);
    final on = p.id == view;
    return Semantics(
      button: true,
      label: 'Photo ${n + 1}, ${kept ? 'keeping' : 'deleting'}',
      child: GestureDetector(
        onTap: () => setState(() => view = p.id),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: on ? Colors.white : Colors.transparent, width: 3),
          ),
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: kept ? C.mint : C.track, width: 3),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: Stack(fit: StackFit.expand, children: [
                Opacity(opacity: kept ? 1 : 0.5, child: Shot(p, px: 240)),
                if (kept)
                  Positioned(
                    right: 4,
                    bottom: 4,
                    child: Container(
                      width: 22,
                      height: 22,
                      decoration: const BoxDecoration(color: C.mint, shape: BoxShape.circle),
                      child: const Icon(Icons.check_rounded, size: 16, color: C.night),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ iPad

  Widget _wide(BuildContext context) {
    final marked = app.basketBytes;
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Container(
        width: 290,
        color: C.hero,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 12, 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => Navigator.of(context).popUntil((r) => r.isFirst),
                style: TextButton.styleFrom(foregroundColor: C.sky, minimumSize: const Size(44, 44)),
                icon: const Icon(Icons.chevron_left_rounded, size: 24),
                label: const Text('Home', style: TextStyle(fontSize: 16)),
              ),
            ),
          ),
          Padding(padding: const EdgeInsets.fromLTRB(18, 0, 18, 10), child: Text('Similar photos', style: head(22, color: Colors.white))),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              itemCount: groups.length,
              itemBuilder: (_, n) {
                final x = groups[n];
                final done = app.confirmed.contains(app.keyOf(x));
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Material(
                    color: n == i ? C.track : Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => _show(n),
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Row(children: [
                          ClipRRect(borderRadius: BorderRadius.circular(9), child: SizedBox(width: 46, height: 46, child: Shot(x.photos[x.best], px: 140))),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${x.photos.length} photos', style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                              Text(dateText(x.photos.first.taken, time: true), style: TextStyle(color: C.soft, fontSize: 12)),
                            ]),
                          ),
                          if (done) const Icon(Icons.check_circle_rounded, color: C.mint, size: 20),
                        ]),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: C.track, borderRadius: BorderRadius.circular(16)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Marked so far', style: TextStyle(color: C.soft, fontSize: 13)),
              const SizedBox(height: 2),
              Text(sizeText(marked), style: head(26, color: C.mint)),
            ]),
          ),
        ]),
      ),
      Expanded(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(child: Text('${g.photos.length} photos, almost the same', style: head(28, color: Colors.white))),
              Text('Group ${i + 1} of ${countText(groups.length)}  ·  ${dateText(g.photos.first.taken, time: true)}',
                  style: TextStyle(fontSize: 14, color: C.soft)),
            ]),
            const SizedBox(height: 6),
            Text('Tap a photo to keep it or let it go. Tap and hold to see it big.', style: TextStyle(fontSize: 14, color: C.soft)),
            const SizedBox(height: 14),
            Expanded(
              child: LayoutBuilder(builder: (context, box) {
                final n = g.photos.length;
                final w = n <= 4 ? (box.maxWidth - 12 * (n - 1)) / n : (box.maxWidth - 36) / 4.3;
                return ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: n,
                  separatorBuilder: (_, _) => const SizedBox(width: 12),
                  itemBuilder: (_, k) => SizedBox(width: w, child: _card(context, g.photos[k], k)),
                );
              }),
            ),
            const SizedBox(height: 14),
            Row(children: [
              Expanded(child: Text(_summary, style: TextStyle(fontSize: 15, color: C.soft))),
              Text('Frees ${sizeText(_frees)}', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: C.mint)),
              const SizedBox(width: 18),
              SizedBox(width: 120, child: BigButton('Previous', onTap: i > 0 ? _back : null, bg: Colors.transparent, fg: Colors.white, border: C.edge)),
              const SizedBox(width: 10),
              SizedBox(width: 120, child: BigButton('Skip', onTap: _step, bg: Colors.transparent, fg: Colors.white, border: C.edge)),
              const SizedBox(width: 10),
              SizedBox(width: 170, child: BigButton(i + 1 < groups.length ? 'Next group' : widget.doneLabel, onTap: _next, arrow: true)),
              if (i + 1 < groups.length) ...[
                const SizedBox(width: 10),
                SizedBox(width: 150, child: BigButton('Accept all', onTap: _acceptAll, bg: Colors.transparent, fg: C.mint, border: C.edge)),
              ],
            ]),
          ]),
        ),
      ),
    ]);
  }

  Widget _card(BuildContext context, Photo p, int k) {
    final kept = keep.contains(p.id);
    return GestureDetector(
      onTap: () => _toggle(p),
      onLongPress: () => showPhoto(context, p),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), border: Border.all(color: kept ? C.mint : C.track, width: 3)),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(19),
              child: Stack(fit: StackFit.expand, children: [
                Opacity(opacity: kept ? 1 : 0.55, child: Shot(p, px: 900)),
                if (g.judged && k == g.best)
                  const Positioned(top: 10, left: 10, child: Pill('Tally’s pick', bg: C.night, fg: C.mint, icon: Icons.star_rounded)),
                Positioned(top: 10, right: 10, child: Pill(p.favourite ? 'Favourite' : (kept ? 'Keep' : 'Delete'), bg: kept ? C.mint : C.coral)),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 8),
        for (final (label, ok) in _checks(k))
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(children: [
              Icon(ok ? Icons.check_rounded : Icons.close_rounded, size: 17, color: ok ? C.mint : C.coral),
              const SizedBox(width: 6),
              Text(label, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: ok ? C.mint : C.coral)),
            ]),
          ),
        const SizedBox(height: 2),
        SizedBox(
          height: 36,
          child: Text(g.judged ? g.verdicts[k].note : 'Checking…', maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 13, color: C.soft)),
        ),
      ]),
    );
  }
}

class _Check extends StatelessWidget {
  const _Check(this.label, this.ok);
  final String label;
  final bool ok;
  @override
  Widget build(BuildContext context) {
    final colour = ok ? C.mint : C.coral;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      decoration: BoxDecoration(color: C.night.withValues(alpha: 0.82), borderRadius: BorderRadius.circular(12)),
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Icon(ok ? Icons.check_rounded : Icons.close_rounded, size: 15, color: colour),
        const SizedBox(width: 4),
        Flexible(child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: colour))),
      ]),
    );
  }
}
