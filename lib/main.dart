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

class TallyApp extends StatelessWidget {
  const TallyApp(this.app, {super.key});
  final AppState app;
  @override
  Widget build(BuildContext context) => AppScope(
        app: app,
        child: MaterialApp(
          title: 'Tally Finder',
          debugShowCheckedModeBanner: false,
          theme: tallyTheme(),
          home: const Shell(),
        ),
      );
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;

  @override
  Widget build(BuildContext context) {
    const tabs = [
      ('Clean up', Icons.cleaning_services_outlined),
      ('Search', Icons.search_rounded),
      ('Settings', Icons.settings_outlined),
    ];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: IndexedStack(index: tab, children: const [HomeScreen(), SearchScreen(), SettingsScreen()]),
        bottomNavigationBar: Container(
          decoration: const BoxDecoration(color: Colors.white, border: Border(top: BorderSide(color: C.line))),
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
                      onTap: () => setState(() => tab = n),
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
