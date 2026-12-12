// Home: how full the phone is, how much can go, and the six kinds of clean-up.
import 'package:material_ui/material_ui.dart';

import '../library.dart';
import '../models.dart';
import '../state.dart';
import 'common.dart';
import 'flow.dart';
import 'shrink.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final wide = isWide(context);
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 10, 18, 24),
        child: Narrow(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              ClipRRect(borderRadius: BorderRadius.circular(10), child: Image.asset('assets/hen.png', width: 36, height: 36)),
              const SizedBox(width: 10),
              Text('Tally Finder', style: head(21)),
              const Spacer(),
              Icon(Icons.shield_outlined, size: 15, color: C.green),
              const SizedBox(width: 4),
              Text(wide ? 'Stays on this iPad' : 'Stays on this iPhone', style: TextStyle(fontSize: 12, color: C.muted)),
            ]),
            const SizedBox(height: 16),
            if (app.access == Access.none || app.access == Access.unknown) _AskCard(app) else _Hero(app),
            if (app.basketCount > 0) ...[
              const SizedBox(height: 12),
              _Marked(app),
            ],
            const SizedBox(height: 18),
            Text('Or pick one', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: C.muted)),
            const SizedBox(height: 10),
            _Tiles(app, columns: wide ? 3 : 2),
            if (app.access == Access.some) ...[
              const SizedBox(height: 14),
              _Note(
                'Tally can only see the photos you chose. To clean all of them, allow all photos.',
                action: 'Open Settings',
                onTap: app.source.openSettings,
              ),
            ],
            if (app.source.isDemo) ...[
              const SizedBox(height: 14),
              const _Note('Sample photos. On the iPhone this shows your own library.'),
            ],
          ]),
        ),
      ),
    );
  }
}

class _AskCard extends StatelessWidget {
  const _AskCard(this.app);
  final AppState app;
  @override
  Widget build(BuildContext context) {
    final refused = app.access == Access.none;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: C.hero, borderRadius: BorderRadius.circular(28)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(refused ? 'Tally can’t see your photos' : 'Let Tally look at your photos', style: head(26, color: Colors.white)),
        const SizedBox(height: 10),
        Text(
          refused
              ? 'Photo access is switched off. Open Settings, tap Photos and choose Full Access.'
              : 'Tally finds photos that are almost the same, spare copies and blurry shots. Everything is checked on this device. Nothing is uploaded.',
          style: TextStyle(fontSize: 15, color: C.soft, height: 1.35),
        ),
        const SizedBox(height: 16),
        BigButton(
          refused ? 'Open Settings' : 'Allow photos',
          onTap: !app.ready ? null : (refused ? app.source.openSettings : app.allow),
          height: 54,
        ),
        const SizedBox(height: 8),
        Text('Nothing is deleted until you say so.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: C.soft)),
      ]),
    );
  }
}

class _Hero extends StatelessWidget {
  const _Hero(this.app);
  final AppState app;

  @override
  Widget build(BuildContext context) {
    final photo = app.photoBytes, video = app.videoBytes;
    var total = app.diskTotal, free = app.diskFree;
    if (total <= 0) {
      // No reading from the device (the PC demo): pretend a 64 GB phone.
      total = 64 * 1000 * 1000 * 1000;
      free = total - photo - video - 21 * 1000 * 1000 * 1000;
      if (free < 0) free = 0;
    }
    final used = total - free;
    final other = (used - photo - video).clamp(0, total);
    final can = app.possibleTotal;
    final busy = app.scanning;
    final nothing = !busy && can == 0;
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(color: C.hero, borderRadius: BorderRadius.circular(28)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          SizedBox(
            width: 112,
            height: 112,
            child: CustomPaint(
              painter: RingPainter([(photo / total, C.purple), (video / total, C.amber), (other / total, C.grey)]),
              child: Center(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(sizeText(used).replaceAll(' GB', ''), style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
                  Text('of ${sizeText(total)}', style: TextStyle(color: C.soft, fontSize: 11)),
                ]),
              ),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(nothing ? 'All tidy' : 'You can free up to', style: TextStyle(fontSize: 14, color: C.soft)),
              const SizedBox(height: 2),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(nothing ? 'Nothing to clean' : sizeText(can), style: head(nothing ? 24 : 42, color: C.mint)),
              ),
              const SizedBox(height: 8),
              const Wrap(spacing: 10, runSpacing: 4, children: [
                _Key('Photos', C.purple),
                _Key('Videos', C.amber),
                _Key('Other', C.grey),
              ]),
            ]),
          ),
        ]),
        const SizedBox(height: 16),
        if (busy) ...[
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: app.listing ? (app.listTotal == 0 ? null : app.listDone / app.listTotal) : (app.scanTotal == 0 ? null : app.scanDone / app.scanTotal),
              minHeight: 6,
              backgroundColor: C.track,
              color: C.mint,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            app.listing
                ? (app.listTotal == 0 ? 'Counting your photos…' : 'Counting your photos: ${countText(app.listDone)} of ${countText(app.listTotal)}')
                : 'Looking through your photos: ${countText(app.scanDone)} of ${countText(app.scanTotal)}',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: C.soft),
          ),
          const SizedBox(height: 12),
        ],
        if (app.problem.isNotEmpty) ...[
          Text(app.problem, maxLines: 6, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12, color: C.coral)),
          const SizedBox(height: 10),
        ],
        BigButton('Start cleaning', arrow: true, height: 54, onTap: can == 0 ? null : () => startCleaning(context)),
        const SizedBox(height: 8),
        Text('One group at a time. Nothing is deleted until the end.',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: C.soft)),
      ]),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key(this.label, this.colour);
  final String label;
  final Color colour;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: colour, shape: BoxShape.circle)),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 11, color: C.soft)),
      ]);
}

class _Marked extends StatelessWidget {
  const _Marked(this.app);
  final AppState app;
  @override
  Widget build(BuildContext context) => Material(
        color: C.card,
        borderRadius: BorderRadius.circular(18),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openReview(context),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Row(children: [
              Icon(Icons.delete_outline_rounded, color: C.red),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${countText(app.basketCount)} marked to delete · ${sizeText(app.basketBytes)}',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                ),
              ),
              Text('Review', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: C.blue)),
              Icon(Icons.chevron_right_rounded, color: C.blue),
            ]),
          ),
        ),
      );
}

class _Tiles extends StatelessWidget {
  const _Tiles(this.app, {required this.columns});
  final AppState app;
  final int columns;

  @override
  Widget build(BuildContext context) {
    String n(int v, String one, String many) => '${countText(v)} ${v == 1 ? one : many}';
    final tiles = [
      (Kind.similar, Icons.filter_none_rounded, C.violet, 'Similar photos', n(app.count(Kind.similar), 'group', 'groups')),
      (Kind.videos, Icons.videocam_outlined, C.orange, 'Big videos', 'Biggest first'),
      (Kind.exact, Icons.copy_rounded, C.blue, 'Exact duplicates', n(app.count(Kind.exact), 'spare copy', 'spare copies')),
      (Kind.screenshots, Icons.smartphone_rounded, C.muted, 'Old screenshots', 'Over 30 days old'),
      (Kind.blurry, Icons.blur_on_rounded, C.red, 'Blurry and dark', n(app.count(Kind.blurry), 'photo', 'photos')),
      (Kind.files, Icons.description_outlined, C.green, 'Duplicate files', app.folders.isEmpty ? 'In folders you pick' : n(app.count(Kind.files), 'match', 'matches')),
    ];
    return LayoutBuilder(builder: (context, box) {
      const gap = 10.0;
      final w = (box.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(spacing: gap, runSpacing: gap, children: [
        for (final (kind, icon, colour, title, sub) in tiles)
          SizedBox(
            width: w,
            child: Material(
              color: C.card,
              borderRadius: BorderRadius.circular(18),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => openKind(context, kind),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Icon(icon, size: 24, color: colour),
                      const Spacer(),
                      Text(
                        app.possible(kind) == 0 ? (app.scanning && kind != Kind.files ? '…' : '0') : sizeText(app.possible(kind)),
                        style: head(15),
                      ),
                    ]),
                    const SizedBox(height: 8),
                    Text(title, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 3),
                    Text(sub, style: TextStyle(fontSize: 12, color: C.muted)),
                  ]),
                ),
              ),
            ),
          ),
        SizedBox(
          width: box.maxWidth,
          child: Material(
            color: C.card,
            borderRadius: BorderRadius.circular(18),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => openShrink(context),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(children: [
                  Icon(Icons.compress_rounded, size: 24, color: C.blue),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Text('Make smaller', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 3),
                      Text('Shrink big videos and photos, or cut a video shorter', style: TextStyle(fontSize: 12, color: C.muted)),
                    ]),
                  ),
                  Icon(Icons.chevron_right_rounded, color: C.muted),
                ]),
              ),
            ),
          ),
        ),
      ]);
    });
  }
}

class _Note extends StatelessWidget {
  const _Note(this.text, {this.action, this.onTap});
  final String text;
  final String? action;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
        decoration: BoxDecoration(color: C.note, borderRadius: BorderRadius.circular(14)),
        child: Row(children: [
          Expanded(child: Text(text, style: TextStyle(fontSize: 13, color: C.muted))),
          if (action != null) TextButton(onPressed: onTap, child: Text(action!)),
        ]),
      );
}
