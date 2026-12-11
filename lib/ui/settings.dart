// Settings: photo access, folders, reading photos for search, and what the app does with your things.
import 'package:material_ui/material_ui.dart';

import '../library.dart';
import '../models.dart';
import '../version.dart';
import '../vision.dart';
import 'common.dart';
import 'docs.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final access = switch (app.access) {
      Access.all => 'Tally can see all your photos.',
      Access.some => 'Tally can only see the photos you chose.',
      Access.none => 'Photo access is switched off.',
      Access.unknown => 'Tally has not asked yet.',
    };
    return SafeArea(
      bottom: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 24),
        child: Narrow(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Settings', style: head(30)),
            const SizedBox(height: 16),
            _Card(title: 'Theme', children: [
              LayoutBuilder(builder: (context, box) {
                final w = (box.maxWidth - 8) / 2;
                return Wrap(spacing: 8, runSpacing: 8, children: [
                  _ThemeTile('system', 'Follow system', null, app.theme == 'system', w, app.setTheme),
                  for (final p in palettes) _ThemeTile(p.id, p.name, p, app.theme == p.id, w, app.setTheme),
                ]);
              }),
            ]),
            _Card(title: 'Photos', children: [
              Text(app.source.isDemo ? 'Sample photos (this is the PC preview).' : access, style: const TextStyle(fontSize: 15)),
              if (app.photos.isNotEmpty)
                Text('${countText(app.photos.length)} photos and videos looked at.', style: TextStyle(fontSize: 13, color: C.muted)),
              const SizedBox(height: 10),
              Row(children: [
                if (!app.source.isDemo) ...[
                  Expanded(
                    child: BigButton(
                      app.access == Access.unknown ? 'Allow photos' : 'Change in Settings',
                      onTap: app.access == Access.unknown ? app.allow : app.source.openSettings,
                      bg: C.ground,
                      fg: C.blue,
                      height: 46,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: BigButton(app.scanning ? 'Looking…' : 'Look again', onTap: app.scanning ? null : app.scan, bg: C.ground, fg: C.blue, height: 46),
                ),
              ]),
            ]),
            _Card(title: 'Folders for duplicate files', children: [
              Text('Tally looks only in the folders you pick here.', style: TextStyle(fontSize: 13, color: C.muted)),
              const SizedBox(height: 10),
              Theme(data: Theme.of(context), child: FolderList(app)),
            ]),
            if (Vision.available)
              _Card(title: 'Search inside photos', children: [
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  value: app.readForSearch,
                  onChanged: app.setReadForSearch,
                  title: const Text('Read the words in my photos', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                  subtitle: Text(
                    app.readTotal == 0
                        ? 'Done on this device while the app is open.'
                        : '${countText(app.readDone)} of ${countText(app.readTotal)} read. Done on this device while the app is open.',
                    style: TextStyle(fontSize: 13, color: C.muted),
                  ),
                ),
              ]),
            _Card(title: 'Your things stay yours', children: [
              Text(
                'Everything is checked on this device. No photo, file or word is sent anywhere, and the app has no account and no adverts.\n\n'
                'Nothing is deleted until you press Delete on the Review screen. Deleted photos wait 30 days in Recently Deleted in the Photos app. Favourites are never suggested for deleting.',
                style: TextStyle(fontSize: 14, color: C.muted, height: 1.4),
              ),
            ]),
            const SizedBox(height: 4),
            Text('Tally Finder $appVersion', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: C.muted)),
          ]),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.children});
  final String title;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: C.card, borderRadius: BorderRadius.circular(20)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: head(17)),
          const SizedBox(height: 8),
          ...children,
        ]),
      );
}

class _ThemeTile extends StatelessWidget {
  const _ThemeTile(this.id, this.name, this.p, this.on, this.width, this.pick);
  final String id;
  final String name;
  final Palette? p; // null = follow the device: half white, half dark
  final bool on;
  final double width;
  final void Function(String) pick;

  @override
  Widget build(BuildContext context) {
    final a = p ?? palettes[0], b = p ?? palettes[1];
    Widget half(Palette x) => Expanded(
          child: Container(
            color: x.ground,
            padding: const EdgeInsets.all(6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(height: 14, decoration: BoxDecoration(color: x.hero, borderRadius: BorderRadius.circular(4))),
              const SizedBox(height: 4),
              Row(children: [
                Expanded(child: Container(height: 9, decoration: BoxDecoration(color: x.card, borderRadius: BorderRadius.circular(3), border: Border.all(color: x.line)))),
                const SizedBox(width: 4),
                Container(width: 16, height: 9, decoration: BoxDecoration(color: x.strong, borderRadius: BorderRadius.circular(3))),
              ]),
            ]),
          ),
        );
    return SizedBox(
      width: width,
      child: Semantics(
        button: true,
        selected: on,
        label: '$name theme',
        child: GestureDetector(
          onTap: () => pick(id),
          child: Container(
            decoration: BoxDecoration(
              color: C.ground,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: on ? C.blue : C.line, width: on ? 2.5 : 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              SizedBox(height: 44, child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [half(a), if (p == null) half(b)])),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 8, 6, 9),
                child: Row(children: [
                  Expanded(child: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: C.ink))),
                  if (on) Icon(Icons.check_circle_rounded, size: 18, color: C.blue),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
