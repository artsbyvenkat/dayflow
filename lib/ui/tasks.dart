import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../core/schedule.dart';
import 'theme.dart';

class TasksScreen extends StatefulWidget {
  const TasksScreen({super.key, required this.app});
  final AppState app;
  @override
  State<TasksScreen> createState() => _TasksScreenState();
}

class _TasksScreenState extends State<TasksScreen> {
  String filter = 'open';

  @override
  Widget build(BuildContext context) {
    final app = widget.app, k = app.today;
    bool late(Map t) =>
        t['done'] != true && (('${t['due'] ?? ''}'.isNotEmpty && '${t['due']}'.compareTo(k) < 0) || ('${t['date'] ?? ''}'.isNotEmpty && '${t['date']}'.compareTo(k) < 0));
    final list = app.tasks.where((t) => switch (filter) {
          'today' => t['done'] != true && (t['date'] == k || t['due'] == k),
          'late' => late(t),
          'done' => t['done'] == true,
          _ => t['done'] != true,
        }).toList()
      ..sort((a, b) => filter == 'done'
          ? ((b['doneAt'] as num?) ?? 0).compareTo((a['doneAt'] as num?) ?? 0)
          : '${a['due'] ?? '9'}'.compareTo('${b['due'] ?? '9'}'));
    final doneEst = app.tasks.where((t) => t['done'] == true && (t['est'] as num? ?? 0) > 0 && (t['act'] as num? ?? 0) > 60).toList();
    final ratio = doneEst.isEmpty ? null : doneEst.fold<double>(0, (s, t) => s + (t['act'] as num) / ((t['est'] as num) * 60)) / doneEst.length;

    return ListView(padding: const EdgeInsets.all(24), children: [
      H2('Tasks',
          trailing: FilledButton.icon(onPressed: () => editTask(context, app), icon: const Icon(Icons.add), label: const Text('Add task'))),
      if (ratio != null && doneEst.length >= 3)
        Padding(padding: const EdgeInsets.only(bottom: 12), child: Text('Tasks take ${ratio.toStringAsFixed(1)}× your estimate on average.', style: const TextStyle(color: DF.mute))),
      Wrap(spacing: 8, children: [
        for (final (v, l) in [('open', 'Open'), ('today', 'Today'), ('late', 'Overdue'), ('done', 'Done')])
          ChoiceChip(label: Text(l), selected: filter == v, onSelected: (_) => setState(() => filter = v)),
      ]),
      const SizedBox(height: 12),
      if (list.isEmpty) const Padding(padding: EdgeInsets.all(20), child: Text('No tasks here.', style: TextStyle(color: DF.mute))),
      for (final t in list)
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            leading: Checkbox(value: t['done'] == true, onChanged: (v) => app.completeTask(t['id'] as String, v == true)),
            title: Text('${t['title']}',
                style: TextStyle(decoration: t['done'] == true ? TextDecoration.lineThrough : null, color: t['done'] == true ? DF.mute : DF.ink)),
            subtitle: Text(
                [
                  t['client'], t['project'], t['kind'],
                  if ((t['est'] as num? ?? 0) > 0) '${dur(t['act'] as num? ?? 0)} of ${dur((t['est'] as num) * 60)}',
                  if ('${t['due'] ?? ''}'.isNotEmpty) 'due ${t['due'] == k ? 'today' : fdate('${t['due']}')}',
                  if ('${t['repeat'] ?? ''}'.isNotEmpty) 'repeats ${t['repeat']}',
                ].where((x) => x != null && '$x'.isNotEmpty).join(' · '),
                style: TextStyle(color: late(t) ? DF.warn : DF.mute)),
            trailing: Wrap(children: [
              if (late(t))
                TextButton(onPressed: () => app.store.patch('tasks', t['id'] as String, {'date': addDays(k, 1), 'sess': ''}), child: const Text('Tomorrow')),
              IconButton(tooltip: 'Edit', onPressed: () => editTask(context, app, t), icon: const Icon(Icons.edit_outlined)),
            ]),
          ),
        ),
    ]);
  }
}

Future<void> editTask(BuildContext context, AppState app, [Map<String, dynamic>? t]) async {
  final title = TextEditingController(text: t?['title'] ?? ''), client = TextEditingController(text: t?['client'] ?? ''),
      project = TextEditingController(text: t?['project'] ?? ''), est = TextEditingController(text: '${t?['est'] ?? 60}');
  var kind = (t?['kind'] as String?) ?? 'Reel', pri = (t?['pri'] as num?)?.toInt() ?? 2, repeat = (t?['repeat'] as String?) ?? '';
  var due = (t?['due'] as String?) ?? '', date = (t?['date'] as String?) ?? app.today, sess = (t?['sess'] as String?) ?? '';
  await showDialog(
    context: context,
    builder: (c) => StatefulBuilder(builder: (c, set) {
      final sessions = app.schedule.blocksFor(date.isEmpty ? app.today : date).where((b) => b.mode == Mode.focus).map((b) => b.name).toSet().toList();
      Future<void> pick(String cur, void Function(String) f) async {
        final d = await showDatePicker(context: c, firstDate: DateTime(2024), lastDate: DateTime(2035), initialDate: cur.isEmpty ? DateTime.now() : parseDay(cur));
        if (d != null) set(() => f(dayKey(d)));
      }

      return AlertDialog(
        title: Text(t == null ? 'Add task' : 'Edit task'),
        content: SizedBox(
          width: 480,
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(controller: title, autofocus: true, decoration: const InputDecoration(labelText: 'Task')),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: TextField(controller: client, decoration: const InputDecoration(labelText: 'Client'))),
                const SizedBox(width: 10),
                Expanded(child: TextField(controller: project, decoration: const InputDecoration(labelText: 'Project'))),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                    child: DropdownButtonFormField(
                        initialValue: kind,
                        decoration: const InputDecoration(labelText: 'Type'),
                        items: [for (final k in const ['Reel', 'AI video', 'Poster', 'Video edit', 'Revision', 'Admin', 'Personal', 'Other']) DropdownMenuItem(value: k, child: Text(k))],
                        onChanged: (v) => kind = v ?? kind)),
                const SizedBox(width: 10),
                Expanded(child: TextField(controller: est, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Estimate (min)'))),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(
                    child: DropdownButtonFormField(
                        initialValue: pri,
                        decoration: const InputDecoration(labelText: 'Priority'),
                        items: const [DropdownMenuItem(value: 1, child: Text('High')), DropdownMenuItem(value: 2, child: Text('Normal')), DropdownMenuItem(value: 3, child: Text('Low'))],
                        onChanged: (v) => pri = v ?? 2)),
                const SizedBox(width: 10),
                Expanded(
                    child: DropdownButtonFormField(
                        initialValue: repeat,
                        decoration: const InputDecoration(labelText: 'Repeats'),
                        items: const [
                          DropdownMenuItem(value: '', child: Text('Never')), DropdownMenuItem(value: 'daily', child: Text('Daily')),
                          DropdownMenuItem(value: 'weekdays', child: Text('Weekdays')), DropdownMenuItem(value: 'weekly', child: Text('Weekly')),
                        ],
                        onChanged: (v) => repeat = v ?? '')),
              ]),
              const SizedBox(height: 10),
              Row(children: [
                Expanded(child: OutlinedButton(onPressed: () => pick(due, (v) => due = v), child: Text(due.isEmpty ? 'Set deadline' : 'Due ${fdate(due)}'))),
                const SizedBox(width: 10),
                Expanded(child: OutlinedButton(onPressed: () => pick(date, (v) => date = v), child: Text('Planned ${fdate(date)}'))),
              ]),
              const SizedBox(height: 10),
              DropdownButtonFormField(
                  initialValue: sessions.contains(sess) ? sess : '',
                  decoration: const InputDecoration(labelText: 'Focus session'),
                  items: [const DropdownMenuItem(value: '', child: Text('Any focus session')), for (final s in sessions) DropdownMenuItem(value: s, child: Text(s))],
                  onChanged: (v) => sess = v ?? ''),
            ]),
          ),
        ),
        actions: [
          if (t != null)
            TextButton(
                onPressed: () {
                  app.store.delete('tasks', t['id'] as String);
                  Navigator.pop(c);
                },
                child: const Text('Delete', style: TextStyle(color: DF.warn))),
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(
              onPressed: () {
                if (title.text.trim().isEmpty) return;
                final data = {
                  ...?t,
                  'title': title.text.trim(), 'client': client.text.trim(), 'project': project.text.trim(), 'kind': kind,
                  'est': int.tryParse(est.text) ?? 0, 'pri': pri, 'due': due, 'date': date, 'sess': sess, 'repeat': repeat,
                  'done': t?['done'] ?? false, 'act': t?['act'] ?? 0, 'created': t?['created'] ?? DateTime.now().millisecondsSinceEpoch,
                };
                if (t == null) {
                  app.store.add('tasks', data);
                } else {
                  app.store.put('tasks', t['id'] as String, data);
                }
                Navigator.pop(c);
              },
              child: const Text('Save')),
        ],
      );
    }),
  );
}
