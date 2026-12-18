import 'dart:async';

import 'package:flutter/foundation.dart';

import 'core/schedule.dart';
import 'data/store.dart';
import 'data/sync.dart';

/// Status values for deliverables. Approval and delivery are separate.
const itemStatuses = {
  'ns': 'Not started',
  'ip': 'In progress',
  'ir': 'Internal review',
  'sc': 'Sent to client',
  'rv': 'Revision requested',
  'ap': 'Approved',
  'dn': 'Delivered',
};
const itemTypes = ['Reel', 'AI video', 'Poster', 'Video', 'Other'];
const projectStages = [
  'Brief received', 'Planning', 'Script / storyboard', 'Production', 'Editing', 'Internal review', 'Sent to client',
  'Revision requested', 'Approved', 'Final delivery', 'Invoice generated', 'Payment cleared', 'Archived'
];

class AppState extends ChangeNotifier {
  AppState(this.store, this.sync) {
    store.addListener(_reload);
    sync.addListener(notifyListeners);
    _reload();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
  }

  final Store store;
  final SyncService sync;
  late ScheduleConfig schedule;
  late Now now;
  Timer? _tick;
  int? _lastIndex;
  String? _lastDay;

  /// Called when the schedule moves to a new block (for notifications).
  void Function(Block block)? onTransition;

  void _reload() {
    schedule = ScheduleConfig.fromJson(store.get('config', 'schedule'));
    now = currentBlock(schedule, DateTime.now());
    notifyListeners();
  }

  void _onTick() {
    now = currentBlock(schedule, DateTime.now());
    if (_lastDay == now.day && _lastIndex != null && _lastIndex != now.index) {
      onTransition?.call(now.block);
    }
    _lastIndex = now.index;
    _lastDay = now.day;
    notifyListeners();
  }

  String get today => dayKey(DateTime.now());

  void saveSchedule() => store.put('config', 'schedule', schedule.toJson());

  // ---- tasks ----
  List<Map<String, dynamic>> get tasks => store.list('tasks');
  List<Map<String, dynamic>> get openTasks => tasks.where((t) => t['done'] != true).toList();

  /// Picks what to do now from the current session, deadlines and priority.
  Map<String, dynamic>? nextTask() {
    final k = today;
    final sess = now.block.mode == Mode.focus ? now.block.name : null;
    int score(Map<String, dynamic> t) {
      var s = 0;
      final due = t['due'] as String? ?? '', date = t['date'] as String? ?? '';
      if (sess != null && date == k && t['sess'] == sess) s -= 1000;
      if (due.isNotEmpty && due.compareTo(k) < 0) {
        s -= 500;
      } else if (due == k) {
        s -= 400;
      } else if (due.isNotEmpty && due.compareTo(addDays(k, 2)) <= 0) {
        s -= 200;
      }
      if (date.isNotEmpty && date.compareTo(k) <= 0) s -= 100;
      s += ((t['pri'] as num?)?.toInt() ?? 2) * 30;
      return s;
    }

    final open = openTasks..sort((a, b) {
        final c = score(a).compareTo(score(b));
        return c != 0 ? c : ((a['created'] as num?) ?? 0).compareTo((b['created'] as num?) ?? 0);
      });
    return open.isEmpty ? null : open.first;
  }

  void completeTask(String id, bool done) {
    final t = store.get('tasks', id);
    if (t == null) return;
    store.patch('tasks', id, {'done': done, 'doneAt': done ? DateTime.now().millisecondsSinceEpoch : 0});
    final rep = t['repeat'] as String? ?? '';
    if (done && rep.isNotEmpty) {
      final base = (t['date'] as String? ?? '').compareTo(today) > 0 ? t['date'] as String : today;
      var nd = rep == 'weekly' ? addDays(base, 7) : addDays(base, 1);
      if (rep == 'weekdays') {
        while ({6, 7}.contains(parseDay(nd).weekday)) {
          nd = addDays(nd, 1);
        }
      }
      store.add('tasks', {
        ...(Map<String, dynamic>.from(t)..remove('id')),
        'done': false, 'doneAt': 0, 'act': 0, 'date': nd, 'due': (t['due'] as String? ?? '').isEmpty ? '' : nd,
        'created': DateTime.now().millisecondsSinceEpoch,
      });
    }
  }

  /// Seconds of work due today (estimate minus time already spent).
  int workDueToday() => openTasks
      .where((t) => (t['due'] as String? ?? '').isNotEmpty && (t['due'] as String).compareTo(today) <= 0)
      .fold(0, (s, t) => s + (((t['est'] as num? ?? 0) * 60) - (t['act'] as num? ?? 0)).clamp(0, 1 << 30).toInt());

  // ---- projects ----
  List<Map<String, dynamic>> get clients => store.list('clients')..sort((a, b) => '${a['name']}'.compareTo('${b['name']}'));
  List<Map<String, dynamic>> projectsOf(String clientId) => store.list('projects').where((p) => p['clientId'] == clientId).toList();
  List<Map<String, dynamic>> itemsOf(String projectId) =>
      store.list('items').where((i) => i['projectId'] == projectId).toList()..sort((a, b) => ((a['no'] as num?) ?? 0).compareTo((b['no'] as num?) ?? 0));
  String clientName(String? id) => (id == null ? null : store.get('clients', id))?['name'] as String? ?? '';
  int get awaitingClient => store.list('items').where((i) => i['status'] == 'sc').length;

  void setItemStatus(String id, String st, {String note = ''}) {
    final i = store.get('items', id);
    if (i == null) return;
    final t = DateTime.now().millisecondsSinceEpoch;
    final u = <String, dynamic>{'status': st};
    if (st == 'sc') u['sentAt'] = t;
    if (st == 'rv') {
      u['revs'] = ((i['revs'] as num?) ?? 0).toInt() + 1;
      u['feedbackAt'] = t;
    }
    if (st == 'ap') u['approvedAt'] = t;
    if (st == 'dn') u['deliveredAt'] = t;
    u['log'] = [...(i['log'] as List? ?? const []), {'at': t, 'st': st, 'note': note}];
    store.patch('items', id, u);
    if (st == 'rv') {
      final p = store.get('projects', i['projectId'] as String? ?? '');
      store.add('tasks', {
        'title': 'Revision ${u['revs']}: ${i['name']}', 'client': clientName(p?['clientId'] as String?), 'project': p?['name'] ?? '',
        'kind': 'Revision', 'est': 30, 'pri': 1, 'due': addDays(today, 1), 'date': today, 'sess': '', 'done': false, 'act': 0,
        'created': t, 'itemId': id,
      });
    }
  }

  ({int total, int done, double pct, Map<String, int> by, int agreed, int extra}) projectStats(Map<String, dynamic> p) {
    final its = itemsOf(p['id'] as String);
    final by = {for (final k in itemStatuses.keys) k: 0};
    final typeCount = <String, int>{};
    for (final i in its) {
      by[i['status'] as String? ?? 'ns'] = (by[i['status'] as String? ?? 'ns'] ?? 0) + 1;
      typeCount['${i['type']}'] = (typeCount['${i['type']}'] ?? 0) + 1;
    }
    final scope = Map<String, dynamic>.from(p['scope'] as Map? ?? {});
    final agreed = scope.values.fold<int>(0, (s, v) => s + ((v as num?)?.toInt() ?? 0));
    var extra = 0;
    for (final t in itemTypes) {
      final over = (typeCount[t] ?? 0) - ((scope[t] as num?)?.toInt() ?? 0);
      if (over > 0) extra += over;
    }
    final done = (by['ap'] ?? 0) + (by['dn'] ?? 0);
    return (total: its.length, done: done, pct: its.isEmpty ? 0 : done / its.length, by: by, agreed: agreed, extra: extra);
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }
}
