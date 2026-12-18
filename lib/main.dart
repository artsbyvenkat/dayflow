import 'package:material_ui/material_ui.dart';

import 'app_state.dart';
import 'core/schedule.dart';
import 'data/store.dart';
import 'data/sync.dart';
import 'notify.dart';
import 'ui/projects.dart';
import 'ui/schedule_screen.dart';
import 'ui/settings.dart';
import 'ui/tasks.dart';
import 'ui/theme.dart';
import 'ui/today.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await Store.open();
  final sync = SyncService(store);
  final app = AppState(store, sync);
  final notifier = Notifier();
  await notifier.init();
  app.onTransition = (b) {
    final len = dur(b.minutes * 60);
    final body = switch (b.mode) {
      Mode.focus => '${b.name} starts now. $len of strict focus.',
      Mode.breakTime => '${b.name} starts now. $len. Step away from the screen.',
      Mode.sleep => 'Time to sleep.',
      _ => '${b.name} starts now.',
    };
    notifier.show('DAYFLOW', body);
  };
  runApp(DayflowApp(app: app));
  sync.start();
}

class DayflowApp extends StatelessWidget {
  const DayflowApp({super.key, required this.app});
  final AppState app;
  @override
  Widget build(BuildContext context) =>
      MaterialApp(title: 'DAYFLOW', debugShowCheckedModeBanner: false, theme: DF.theme(), home: Shell(app: app));
}

class Shell extends StatefulWidget {
  const Shell({super.key, required this.app});
  final AppState app;
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> {
  int tab = 0;
  static const dests = [
    (Icons.schedule, 'Today'),
    (Icons.work_outline, 'Projects'),
    (Icons.checklist, 'Tasks'),
    (Icons.calendar_month_outlined, 'Schedule'),
    (Icons.settings_outlined, 'Settings'),
  ];

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width > 800;
    return ListenableBuilder(
      listenable: widget.app,
      builder: (context, _) {
        final app = widget.app;
        final page = switch (tab) {
          0 => TodayScreen(app: app, go: (t) => setState(() => tab = t)),
          1 => ProjectsScreen(app: app),
          2 => TasksScreen(app: app),
          3 => ScheduleScreen(app: app),
          _ => SettingsScreen(app: app),
        };
        if (!wide) {
          return Scaffold(
            body: SafeArea(child: page),
            bottomNavigationBar: NavigationBar(
              selectedIndex: tab,
              backgroundColor: DF.bg,
              onDestinationSelected: (i) => setState(() => tab = i),
              destinations: [for (final d in dests) NavigationDestination(icon: Icon(d.$1), label: d.$2)],
            ),
          );
        }
        return Scaffold(
          body: Row(children: [
            NavigationRail(
              backgroundColor: DF.bg,
              extended: MediaQuery.sizeOf(context).width > 1100,
              selectedIndex: tab,
              onDestinationSelected: (i) => setState(() => tab = i),
              leading: const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Text('DAYFLOW', style: TextStyle(fontWeight: FontWeight.w600, fontSize: 18))),
              trailing: Expanded(
                  child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Text(app.sync.message.split('.').first, style: const TextStyle(color: DF.mute, fontSize: 12))))),
              destinations: [for (final d in dests) NavigationRailDestination(icon: Icon(d.$1), label: Text(d.$2))],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1240), child: page))),
          ]),
        );
      },
    );
  }
}
