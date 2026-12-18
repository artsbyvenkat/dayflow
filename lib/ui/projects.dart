import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../core/schedule.dart';
import 'theme.dart';

class ProjectsScreen extends StatefulWidget {
  const ProjectsScreen({super.key, required this.app});
  final AppState app;
  @override
  State<ProjectsScreen> createState() => _ProjectsScreenState();
}

class _ProjectsScreenState extends State<ProjectsScreen> {
  String? clientId, projectId;

  AppState get app => widget.app;

  @override
  Widget build(BuildContext context) {
    if (projectId != null && app.store.get('projects', projectId!) == null) projectId = null;
    if (clientId != null && app.store.get('clients', clientId!) == null) clientId = null;
    final body = projectId != null ? _project() : clientId != null ? _client() : _clients();
    return ListView(padding: const EdgeInsets.all(24), children: [
      if (clientId != null)
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, children: [
          TextButton(onPressed: () => setState(() => clientId = projectId = null), child: const Text('Clients')),
          const Text('/', style: TextStyle(color: DF.mute)),
          TextButton(onPressed: () => setState(() => projectId = null), child: Text(app.clientName(clientId))),
        ]),
      ...body,
    ]);
  }

  List<Widget> _clients() {
    final waiting = app.store.list('items').where((i) => i['status'] == 'sc').toList()
      ..sort((a, b) => ((a['sentAt'] as num?) ?? 0).compareTo((b['sentAt'] as num?) ?? 0));
    return [
      H2('Projects', trailing: FilledButton.icon(onPressed: () => _editClient(), icon: const Icon(Icons.add), label: const Text('Add client'))),
      if (waiting.isNotEmpty) ...[
        Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Waiting on clients', style: TextStyle(fontSize: 18)),
          for (final i in waiting)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('${i['name']}'),
              subtitle: Text(_projLabel(i['projectId'] as String?), style: const TextStyle(color: DF.mute)),
              trailing: Text(_ago(i['sentAt']), style: TextStyle(color: _days(i['sentAt']) >= 3 ? DF.warn : DF.mute)),
              onTap: () => _openProject(i['projectId'] as String?),
            ),
        ])),
        const SizedBox(height: 16),
      ],
      if (app.clients.isEmpty) const Text('No clients yet. Add your first client.', style: TextStyle(color: DF.mute)),
      Tiles(min: 240, children: [
        for (final c in app.clients)
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => setState(() => clientId = c['id'] as String),
            child: Panel(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${c['name']}', style: const TextStyle(fontSize: 20)),
              const SizedBox(height: 4),
              Text('${app.projectsOf(c['id'] as String).where((p) => p['archived'] != true).length} active projects',
                  style: const TextStyle(color: DF.mute)),
            ])),
          ),
      ]),
    ];
  }

  String _projLabel(String? pid) {
    final p = pid == null ? null : app.store.get('projects', pid);
    return p == null ? '' : '${app.clientName(p['clientId'] as String?)} · ${p['name']}';
  }

  int _days(dynamic ts) => ts is num ? DateTime.now().difference(DateTime.fromMillisecondsSinceEpoch(ts.toInt())).inDays : 0;
  String _ago(dynamic ts) => _days(ts) == 0 ? 'Today' : '${_days(ts)} days';

  void _openProject(String? pid) {
    final p = pid == null ? null : app.store.get('projects', pid);
    if (p != null) {
      setState(() {
        clientId = p['clientId'] as String?;
        projectId = pid;
      });
    }
  }

  List<Widget> _client() {
    final c = app.store.get('clients', clientId!)!;
    final ps = app.projectsOf(clientId!);
    final value = ps.fold<num>(0, (s, p) => s + ((p['price'] as num? ?? 0) - (p['discount'] as num? ?? 0)));
    final its = [for (final p in ps) ...app.itemsOf(p['id'] as String)];
    return [
      H2('${c['name']}', trailing: OutlinedButton(onPressed: () => _editClient(c), child: const Text('Edit profile'))),
      Tiles(children: [
        Stat('Active projects', '${ps.where((p) => p['archived'] != true).length}'),
        Stat('Pending deliverables', '${its.where((i) => i['status'] != 'dn').length}'),
        Stat('Awaiting approval', '${its.where((i) => i['status'] == 'sc').length}'),
        Stat('Business value', inr(value)),
      ]),
      const SizedBox(height: 16),
      Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: Text('Projects', style: TextStyle(fontSize: 18))),
          FilledButton.icon(onPressed: _newProject, icon: const Icon(Icons.add), label: const Text('New project')),
        ]),
        for (final p in ps)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('${p['name']}'),
            subtitle: Text(
                '${app.projectStats(p).done}/${app.projectStats(p).total} approved · ${'${p['deadline'] ?? ''}'.isEmpty ? 'no deadline' : 'due ${fdate('${p['deadline']}')}'} · ${projectStages[((p['stage'] as num?) ?? 0).toInt()]}',
                style: const TextStyle(color: DF.mute)),
            trailing: Text('${(app.projectStats(p).pct * 100).round()}%'),
            onTap: () => setState(() => projectId = p['id'] as String),
          ),
      ])),
      const SizedBox(height: 16),
      Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Profile', style: TextStyle(fontSize: 18)),
        const SizedBox(height: 8),
        for (final (l, k) in [
          ('Contact', 'contact'), ('Communication', 'comm'), ('Email', 'email'), ('Phone', 'phone'), ('Brand colours', 'colors'),
          ('Fonts', 'fonts'), ('Video style', 'style'), ('Editing requirements', 'reqs'), ('Revision limit', 'revLimit'),
          ('Payment terms', 'terms'), ('Notes', 'notes')
        ])
          if ('${c[k] ?? ''}'.isNotEmpty)
            Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(width: 160, child: Text(l, style: const TextStyle(color: DF.mute))),
                  Expanded(child: SelectableText('${c[k]}')),
                ])),
      ])),
    ];
  }

  List<Widget> _project() {
    final p = app.store.get('projects', projectId!)!;
    final s = app.projectStats(p);
    final its = app.itemsOf(projectId!);
    final stage = ((p['stage'] as num?) ?? 0).toInt();
    final finalAmt = (p['price'] as num? ?? 0) - (p['discount'] as num? ?? 0);
    return [
      H2('${p['name']}'),
      Tiles(min: 220, children: [
        Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Completion', style: TextStyle(color: DF.mute)),
          Text('${(s.pct * 100).round()}%', style: const TextStyle(fontSize: 64, fontWeight: FontWeight.w300)),
          Text('${s.done} of ${s.total} approved or delivered', style: const TextStyle(color: DF.mute)),
        ])),
        Panel(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Scope and price', style: TextStyle(color: DF.mute)),
          const SizedBox(height: 6),
          if (s.extra > 0)
            Text('Scope has grown. Original agreement: ${s.agreed} deliverables. Additional requests: ${s.extra}. Current workload: ${s.total}.',
                style: const TextStyle(color: DF.warn)),
          Text('Agreed ${inr(p['price'] as num? ?? 0)} · discount ${inr(p['discount'] as num? ?? 0)} · final ${inr(finalAmt)}'),
        ])),
      ]),
      const SizedBox(height: 12),
      Tiles(min: 120, children: [for (final e in itemStatuses.entries) Stat(e.value, '${s.by[e.key]}')]),
      const SizedBox(height: 16),
      Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Project stage', style: TextStyle(fontSize: 18)),
        const SizedBox(height: 10),
        Wrap(spacing: 6, runSpacing: 6, children: [
          for (var i = 0; i < projectStages.length; i++)
            ChoiceChip(label: Text(projectStages[i]), selected: i == stage, onSelected: (_) => app.store.patch('projects', projectId!, {'stage': i})),
        ]),
      ])),
      const SizedBox(height: 16),
      Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          const Expanded(child: Text('Deliverables', style: TextStyle(fontSize: 18))),
          FilledButton.icon(onPressed: () => _addItems(p), icon: const Icon(Icons.add), label: const Text('Add')),
        ]),
        const SizedBox(height: 8),
        if (its.isEmpty) const Text('No deliverables yet.', style: TextStyle(color: DF.mute)),
        for (final i in its)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [
              SizedBox(width: 32, child: Text(((i['no'] as num?) ?? 0).toInt().toString().padLeft(2, '0'), style: const TextStyle(color: DF.mute))),
              Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${i['name']}'),
                Text(
                    [i['type'], if ('${i['due'] ?? ''}'.isNotEmpty) 'due ${fdate('${i['due']}')}', '${i['revs'] ?? 0} revisions'].join(' · '),
                    style: const TextStyle(color: DF.mute, fontSize: 13)),
              ])),
              DropdownButton<String>(
                value: i['status'] as String? ?? 'ns',
                underline: const SizedBox(),
                items: [for (final e in itemStatuses.entries) DropdownMenuItem(value: e.key, child: Text(e.value))],
                onChanged: (v) => v == null ? null : app.setItemStatus(i['id'] as String, v),
              ),
              IconButton(
                  tooltip: 'Add as task',
                  icon: const Icon(Icons.playlist_add),
                  onPressed: () {
                    app.store.add('tasks', {
                      'title': '${i['type'] == 'Poster' ? 'Design' : 'Edit'} ${i['name']}', 'client': app.clientName(p['clientId'] as String?),
                      'project': p['name'], 'kind': i['type'], 'est': i['est'] ?? 60, 'pri': 2, 'due': i['due'] ?? '', 'date': app.today,
                      'sess': '', 'done': false, 'act': 0, 'created': DateTime.now().millisecondsSinceEpoch, 'itemId': i['id'],
                    });
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Task added for ${i['name']}')));
                  }),
            ]),
          ),
      ])),
    ];
  }

  Future<void> _editClient([Map<String, dynamic>? c]) async {
    const fields = [
      ('name', 'Client name'), ('brand', 'Brand name'), ('contact', 'Contact person'), ('comm', 'Communication'), ('email', 'Email'),
      ('phone', 'Phone'), ('colors', 'Brand colours'), ('fonts', 'Fonts'), ('style', 'Preferred video style'), ('reqs', 'Editing requirements'),
      ('pricing', 'Pricing agreement'), ('revLimit', 'Revision limit'), ('terms', 'Payment terms'), ('notes', 'Important notes'),
    ];
    final ctl = {for (final f in fields) f.$1: TextEditingController(text: '${c?[f.$1] ?? ''}')};
    final ok = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
              title: Text(c == null ? 'Add client' : 'Edit client'),
              content: SizedBox(
                  width: 480,
                  child: SingleChildScrollView(
                      child: Column(children: [
                    for (final f in fields)
                      Padding(padding: const EdgeInsets.only(bottom: 8), child: TextField(controller: ctl[f.$1], decoration: InputDecoration(labelText: f.$2))),
                  ]))),
              actions: [
                TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
                FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Save')),
              ],
            ));
    if (ok != true || ctl['name']!.text.trim().isEmpty) return;
    final data = {...?c, for (final e in ctl.entries) e.key: e.value.text.trim()};
    if (c == null) {
      final id = app.store.add('clients', {...data, 'created': DateTime.now().millisecondsSinceEpoch});
      setState(() => clientId = id);
    } else {
      app.store.put('clients', c['id'] as String, data);
    }
  }

  Future<void> _newProject() async {
    final name = TextEditingController(), price = TextEditingController(), disc = TextEditingController(text: '0');
    final scope = {for (final t in itemTypes.take(3)) t: TextEditingController(text: '0')};
    final rev = TextEditingController(text: '2');
    String due = '';
    final ok = await showDialog<bool>(
        context: context,
        builder: (d) => StatefulBuilder(
            builder: (d, set) => AlertDialog(
                  title: const Text('New project'),
                  content: SizedBox(
                      width: 480,
                      child: SingleChildScrollView(
                          child: Column(children: [
                        TextField(controller: name, autofocus: true, decoration: const InputDecoration(labelText: 'Project name')),
                        const SizedBox(height: 8),
                        Row(children: [
                          Expanded(child: TextField(controller: price, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Agreed price (₹)'))),
                          const SizedBox(width: 8),
                          Expanded(child: TextField(controller: disc, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Discount (₹)'))),
                        ]),
                        const SizedBox(height: 8),
                        Row(children: [
                          for (final e in scope.entries) ...[
                            Expanded(child: TextField(controller: e.value, keyboardType: TextInputType.number, decoration: InputDecoration(labelText: '${e.key}s agreed'))),
                            const SizedBox(width: 8),
                          ]
                        ]),
                        TextField(controller: rev, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Revision rounds')),
                        const SizedBox(height: 8),
                        OutlinedButton(
                            onPressed: () async {
                              final x = await showDatePicker(context: d, firstDate: DateTime(2024), lastDate: DateTime(2035), initialDate: DateTime.now());
                              if (x != null) set(() => due = dayKey(x));
                            },
                            child: Text(due.isEmpty ? 'Set deadline' : 'Due ${fdate(due)}')),
                      ]))),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
                    FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Create')),
                  ],
                )));
    if (ok != true || name.text.trim().isEmpty) return;
    final id = app.store.add('projects', {
      'clientId': clientId, 'name': name.text.trim(), 'start': app.today, 'deadline': due, 'price': num.tryParse(price.text) ?? 0,
      'discount': num.tryParse(disc.text) ?? 0, 'scope': {for (final e in scope.entries) e.key: int.tryParse(e.value.text) ?? 0},
      'revLimit': int.tryParse(rev.text) ?? 0, 'stage': 0, 'archived': false, 'created': DateTime.now().millisecondsSinceEpoch,
    });
    setState(() => projectId = id);
  }

  Future<void> _addItems(Map<String, dynamic> p) async {
    final name = TextEditingController(), n = TextEditingController(text: '1'), est = TextEditingController(text: '90');
    var type = 'Reel';
    final ok = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
              title: const Text('Add deliverables'),
              content: SizedBox(
                  width: 420,
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    TextField(controller: name, decoration: const InputDecoration(labelText: 'Name (leave empty for a numbered batch)')),
                    const SizedBox(height: 8),
                    DropdownButtonFormField(
                        initialValue: type,
                        decoration: const InputDecoration(labelText: 'Type'),
                        items: [for (final t in itemTypes) DropdownMenuItem(value: t, child: Text(t))],
                        onChanged: (v) => type = v ?? type),
                    const SizedBox(height: 8),
                    Row(children: [
                      Expanded(child: TextField(controller: n, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'How many'))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: est, keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Estimate each (min)'))),
                    ]),
                  ])),
              actions: [
                TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
                FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Add')),
              ],
            ));
    if (ok != true) return;
    final its = app.itemsOf(p['id'] as String);
    var no = its.fold<int>(0, (m, i) => ((i['no'] as num?) ?? 0).toInt() > m ? ((i['no'] as num?) ?? 0).toInt() : m);
    var tc = its.where((i) => i['type'] == type).length;
    final count = (int.tryParse(n.text) ?? 1).clamp(1, 50);
    for (var j = 0; j < count; j++) {
      no++;
      tc++;
      final nm = name.text.trim();
      app.store.add('items', {
        'projectId': p['id'], 'no': no, 'type': type, 'status': 'ns', 'due': p['deadline'] ?? '', 'est': int.tryParse(est.text) ?? 0, 'revs': 0,
        'log': [], 'created': DateTime.now().millisecondsSinceEpoch + j,
        'name': nm.isEmpty ? '$type ${tc.toString().padLeft(2, '0')}' : (count > 1 ? '$nm ${(j + 1).toString().padLeft(2, '0')}' : nm),
      });
    }
  }
}
