import 'package:dayflow/app_state.dart';
import 'package:dayflow/data/store.dart';
import 'package:dayflow/data/sync.dart';
import 'package:dayflow/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final size in [const Size(1400, 1000), const Size(400, 860)]) {
    testWidgets('every screen opens without errors at ${size.width}', (t) async {
      t.view.physicalSize = size;
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      final store = Store.memory();
      final app = AppState(store, SyncService(store));
      store.add('tasks', {'title': 'Edit Reel 06', 'client': 'Priya Jewellers', 'est': 90, 'due': app.today, 'done': false});
      final c = store.add('clients', {'name': 'Priya Jewellers'});
      final p = store.add('projects', {'clientId': c, 'name': 'December campaign', 'price': 39000, 'discount': 4000, 'scope': {'Reel': 1}});
      store.add('items', {'projectId': p, 'no': 1, 'name': 'Reel 01', 'type': 'Reel', 'status': 'sc'});
      store.add('items', {'projectId': p, 'no': 2, 'name': 'Reel 02', 'type': 'Reel', 'status': 'ns'});
      await t.pumpWidget(DayflowApp(app: app));
      await t.pump();
      expect(find.text('Edit Reel 06'), findsWidgets);
      for (final label in ['Projects', 'Tasks', 'Schedule', 'Settings', 'Today']) {
        await t.tap(find.text(label).last);
        await t.pump();
        expect(t.takeException(), isNull);
      }
      await t.tap(find.text('Projects').last);
      await t.pump();
      await t.tap(find.text('Priya Jewellers').last);
      await t.pump();
      await t.tap(find.text('December campaign'));
      await t.pump();
      expect(find.textContaining('Scope has grown'), findsOneWidget);
      app.dispose();
    });
  }
}
