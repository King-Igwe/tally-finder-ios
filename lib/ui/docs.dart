// Duplicate files: two files side by side with "=" (exactly the same) or "≈" (same words).
import 'package:material_ui/material_ui.dart';

import '../files.dart';
import '../models.dart';
import '../state.dart';
import 'common.dart';
import 'grid.dart';

class DocsScreen extends StatefulWidget {
  const DocsScreen({super.key, required this.onNext, required this.nextLabel});
  final VoidCallback onNext;
  final String nextLabel;
  @override
  State<DocsScreen> createState() => _DocsState();
}

class _DocsState extends State<DocsScreen> {
  bool _opened = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_opened) {
      _opened = true;
      final app = AppScope.of(context);
      WidgetsBinding.instance.addPostFrameCallback((_) => app.open(Kind.files));
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final marked = app.basketFiles;
    final bytes = marked.fold(0, (a, f) => a + f.bytes);
    return Scaffold(
      body: SafeArea(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const TopRow(title: 'Duplicate files', sub: 'Tally looks only in the folders you pick. Tap a file to keep it or let it go.'),
          Expanded(
            child: ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 16), children: [
              Narrow(
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  FolderList(app),
                  const SizedBox(height: 14),
                  if (app.scanningFiles)
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 12),
                        Text(
                          app.filesToRead == 0 ? 'Looking through your files…' : 'Reading documents: ${app.filesRead} of ${app.filesToRead}',
                          style: const TextStyle(color: C.muted),
                        ),
                      ]),
                    )
                  else if (app.folders.isEmpty)
                    const _Empty('Pick a folder (say Downloads or Documents in the Files app) and Tally will find files you have more than once.')
                  else if (app.fileGroups.isEmpty)
                    _Empty('No duplicates among ${countText(app.files.length)} files. Nothing to do here.')
                  else
                    for (final g in app.fileGroups) _GroupCard(app, g),
                ]),
              ),
            ]),
          ),
          BottomBar(
            text: marked.isEmpty ? 'Nothing marked' : '${countText(marked.length)} marked · frees ${sizeText(bytes)}',
            label: widget.nextLabel,
            onTap: widget.onNext,
          ),
        ]),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)),
        child: Text(text, style: const TextStyle(fontSize: 15, color: C.muted, height: 1.35)),
      );
}

/// The folders Tally may look in, with a button to add one. Used here and in Settings.
class FolderList extends StatelessWidget {
  const FolderList(this.app, {super.key});
  final AppState app;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final f in app.folders)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.fromLTRB(14, 4, 4, 4),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              const Icon(Icons.folder_outlined, color: C.blue),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  f.split(RegExp(r'[\\/]')).where((s) => s.isNotEmpty).last,
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (!app.source.isDemo)
                IconButton(
                  onPressed: () => app.removeFolder(f),
                  icon: const Icon(Icons.close_rounded, color: C.muted),
                  tooltip: 'Stop looking in this folder',
                  constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                )
              else
                const SizedBox(height: 44),
            ]),
          ),
        if (!app.source.isDemo)
          BigButton(
            app.folders.isEmpty ? 'Pick a folder' : 'Add another folder',
            onTap: app.scanningFiles ? null : app.addFolder,
            bg: Colors.white,
            fg: C.blue,
            border: C.line,
            height: 48,
          ),
      ]);
}

class _GroupCard extends StatelessWidget {
  const _GroupCard(this.app, this.g);
  final AppState app;
  final FileGroup g;

  @override
  Widget build(BuildContext context) {
    final (sign, title, note) = switch (g.match) {
      Match.exact => ('=', 'Exactly the same', 'The same file, saved ${g.files.length == 2 ? 'twice' : '${g.files.length} times'}.'),
      Match.sameWords => ('≈', 'Same words, different file', 'The words are the same. Only the kind of file differs.'),
      Match.almost => ('≈', 'Almost the same words', 'Probably an older draft. Tap the one you don’t need.'),
    };
    final rows = <Widget>[];
    for (var i = 0; i < g.files.length; i += 2) {
      final a = g.files[i], b = i + 1 < g.files.length ? g.files[i + 1] : null;
      rows.add(IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Expanded(child: _Page(app, a)),
          SizedBox(
            width: 30,
            child: Center(child: Text(b == null ? '' : sign, style: head(24, color: C.muted))),
          ),
          Expanded(child: b == null ? const SizedBox() : _Page(app, b)),
        ]),
      ));
      if (i + 2 < g.files.length) rows.add(const SizedBox(height: 8));
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(20)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: head(17)),
        const SizedBox(height: 3),
        Text(note, style: const TextStyle(fontSize: 13, color: C.muted)),
        const SizedBox(height: 12),
        ...rows,
      ]),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page(this.app, this.f);
  final AppState app;
  final FileItem f;
  @override
  Widget build(BuildContext context) {
    final gone = app.fileBasket.contains(f.path);
    final ext = extOf(f.name).toUpperCase();
    return Semantics(
      button: true,
      label: '${f.name}, ${gone ? 'marked to delete' : 'keeping'}',
      child: Material(
        color: gone ? const Color(0xFFFFF1EE) : const Color(0xFFEFF9F3),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: gone ? C.coral : C.mint, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => app.toggleFile(f),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                // A little sheet of paper with the kind of file on it.
                Container(
                  width: 40,
                  height: 50,
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(5), border: Border.all(color: C.line)),
                  padding: const EdgeInsets.all(5),
                  child: Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Container(height: 3, width: 22, color: C.soft),
                    Container(height: 3, width: 28, color: C.line),
                    Container(height: 3, width: 18, color: C.line),
                    Text(ext.length > 4 ? ext.substring(0, 4) : ext, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: C.blue, height: 1)),
                  ]),
                ),
                const Spacer(),
                Pill(gone ? 'Delete' : 'Keep', bg: gone ? C.coral : C.mint),
              ]),
              const SizedBox(height: 8),
              Text(f.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, height: 1.2)),
              const SizedBox(height: 3),
              Text(f.folder, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: C.muted)),
              Text('${sizeText(f.bytes)} · ${dateText(f.modified, year: true)}', style: const TextStyle(fontSize: 12, color: C.muted)),
            ]),
          ),
        ),
      ),
    );
  }
}
