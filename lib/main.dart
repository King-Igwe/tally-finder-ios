import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'library.dart';
import 'state.dart';
import 'ui/common.dart';
import 'ui/home.dart';
import 'ui/search.dart';
import 'ui/settings.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final app = AppState(defaultSource());
  app.init();
  runApp(TallyApp(app));
}

class TallyApp extends StatefulWidget {
  const TallyApp(this.app, {super.key});
  final AppState app;
  @override
  State<TallyApp> createState() => _TallyAppState();
}

class _TallyAppState extends State<TallyApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.app.addListener(_changed);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.app.removeListener(_changed);
    super.dispose();
  }

  String _shown = '';

  void _changed() {
    if (widget.app.theme != _shown) setState(() {});
  }

  /// The device switched between light and dark: follow it when the theme is "Follow system".
  @override
  void didChangePlatformBrightness() => setState(() {});

  @override
  Widget build(BuildContext context) {
    _shown = widget.app.theme;
    final systemDark = WidgetsBinding.instance.platformDispatcher.platformBrightness == Brightness.dark;
    C.use(_shown, systemDark: systemDark);
    return AppScope(
      app: widget.app,
      child: MaterialApp(
        title: 'Tally Finder',
        debugShowCheckedModeBanner: false,
        theme: tallyTheme(),
        // A new key per theme rebuilds every screen in the new colours.
        home: Shell(key: ValueKey(C.p.id)),
      ),
    );
  }
}

/// The tab on show. Kept outside the widget so a theme change (which rebuilds the shell) stays on the same tab.
int shellTab = 0;

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int get tab => shellTab;

  @override
  Widget build(BuildContext context) {
    const tabs = [
      ('Clean up', Icons.cleaning_services_outlined),
      ('Search', Icons.search_rounded),
      ('Settings', Icons.settings_outlined),
    ];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: C.p.light ? SystemUiOverlayStyle.dark : SystemUiOverlayStyle.light,
      child: Scaffold(
        body: IndexedStack(index: tab, children: const [HomeScreen(), SearchScreen(), SettingsScreen()]),
        bottomNavigationBar: Container(
          decoration: BoxDecoration(color: C.card, border: Border(top: BorderSide(color: C.line))),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 4),
              child: Row(mainAxisAlignment: MainAxisAlignment.spaceAround, children: [
                for (final (n, (label, icon)) in tabs.indexed)
                  Semantics(
                    button: true,
                    selected: tab == n,
                    child: InkResponse(
                      onTap: () => setState(() => shellTab = n),
                      radius: 44,
                      child: SizedBox(
                        width: 96,
                        height: 50,
                        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                          Icon(icon, size: 25, color: tab == n ? C.blue : C.muted),
                          const SizedBox(height: 2),
                          Text(label,
                              style: TextStyle(fontSize: 11, fontWeight: tab == n ? FontWeight.w700 : FontWeight.w500, color: tab == n ? C.blue : C.muted)),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
