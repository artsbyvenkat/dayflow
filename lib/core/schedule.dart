/// DAYFLOW schedule engine.
///
/// A day is 1440 minutes. Each day uses a template (by weekday) unless it has
/// its own override. Gaps between blocks become "Unscheduled" blocks, so the
/// timeline always covers the whole day and nothing pretends to be focus time.
library;

enum Mode { focus, breakTime, rest, routine, activity, sleep, free }

const modeKeys = {
  Mode.focus: 'focus',
  Mode.breakTime: 'break',
  Mode.rest: 'rest',
  Mode.routine: 'routine',
  Mode.activity: 'activity',
  Mode.sleep: 'sleep',
  Mode.free: 'free',
};
const modeLabels = {
  Mode.focus: 'Strict focus',
  Mode.breakTime: 'Break',
  Mode.rest: 'Rest',
  Mode.routine: 'Routine',
  Mode.activity: 'Activity',
  Mode.sleep: 'Sleep',
  Mode.free: 'Unscheduled',
};
Mode modeFrom(String? k) =>
    modeKeys.entries.firstWhere((e) => e.value == k, orElse: () => const MapEntry(Mode.free, 'free')).key;

class Block {
  final int start; // minute of day
  final int end; // exclusive, up to 1440
  final String name;
  final Mode mode;
  const Block(this.start, this.end, this.name, this.mode);

  int get minutes => end - start;
  bool contains(double minute) => minute >= start && minute < end;

  Map<String, dynamic> toJson() => {'s': start, 'e': end, 'name': name, 'mode': modeKeys[mode]};
  factory Block.fromJson(Map<String, dynamic> j) =>
      Block((j['s'] as num).toInt(), (j['e'] as num).toInt(), (j['name'] ?? '').toString(), modeFrom(j['mode'] as String?));

  Block copyWith({int? start, int? end, String? name, Mode? mode}) =>
      Block(start ?? this.start, end ?? this.end, name ?? this.name, mode ?? this.mode);
}

int hm(String s) {
  if (s == '24:00') return 1440;
  final p = s.split(':');
  return int.parse(p[0]) * 60 + int.parse(p[1]);
}

Block _b(String s, String e, String n, Mode m) => Block(hm(s), hm(e), n, m);

final weekdayTemplate = [
  _b('00:00', '06:00', 'Sleep', Mode.sleep),
  _b('06:00', '08:00', 'Wake up + Gym', Mode.routine),
  _b('08:00', '09:00', 'Return + Bath', Mode.routine),
  _b('09:00', '10:30', 'Focus 01', Mode.focus),
  _b('10:30', '10:50', 'Break 01', Mode.breakTime),
  _b('10:50', '12:20', 'Focus 02', Mode.focus),
  _b('12:20', '12:40', 'Break 02', Mode.breakTime),
  _b('12:40', '14:10', 'Focus 03', Mode.focus),
  _b('14:10', '14:30', 'Break 03', Mode.breakTime),
  _b('14:30', '16:00', 'Focus 04', Mode.focus),
  _b('16:00', '17:30', 'Rest', Mode.rest),
  _b('17:30', '18:30', 'Evening walk', Mode.activity),
  _b('18:30', '20:00', 'Focus 05', Mode.focus),
  _b('20:00', '20:30', 'Dinner', Mode.breakTime),
  _b('20:30', '22:00', 'Focus 06', Mode.focus),
  _b('22:00', '22:30', 'Rest', Mode.rest),
  _b('22:30', '24:00', 'Focus 07', Mode.focus),
];
final saturdayTemplate = [
  _b('00:00', '06:00', 'Sleep', Mode.sleep),
  _b('06:00', '08:00', 'Wake up + Gym', Mode.routine),
  _b('08:00', '09:00', 'Return + Bath', Mode.routine),
  _b('09:00', '10:30', 'Focus 01', Mode.focus),
  _b('10:30', '10:50', 'Break 01', Mode.breakTime),
  _b('10:50', '12:20', 'Focus 02', Mode.focus),
  _b('12:20', '13:30', 'Lunch', Mode.breakTime),
  _b('13:30', '15:00', 'Focus 03', Mode.focus),
  _b('15:00', '18:30', 'Rest', Mode.rest),
  _b('18:30', '19:30', 'Evening walk', Mode.activity),
  _b('19:30', '21:00', 'Focus 04', Mode.focus),
  _b('21:00', '24:00', 'Rest', Mode.rest),
];
final sundayTemplate = [
  _b('00:00', '07:00', 'Sleep', Mode.sleep),
  _b('07:00', '09:00', 'Slow morning', Mode.routine),
  _b('09:00', '10:00', 'Weekly review', Mode.routine),
  _b('10:00', '12:00', 'Personal project', Mode.focus),
  _b('12:00', '17:00', 'Rest', Mode.rest),
  _b('17:00', '18:30', 'Walk', Mode.activity),
  _b('18:30', '20:00', 'Personal project', Mode.focus),
  _b('20:00', '21:00', 'Dinner', Mode.breakTime),
  _b('21:00', '23:00', 'Rest', Mode.rest),
  _b('23:00', '24:00', 'Sleep', Mode.sleep),
];

String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
DateTime parseDay(String k) {
  final p = k.split('-').map(int.parse).toList();
  return DateTime(p[0], p[1], p[2]);
}

String addDays(String k, int n) {
  final d = parseDay(k);
  return dayKey(DateTime(d.year, d.month, d.day + n));
}

/// Weekly routine and per-day changes.
class ScheduleConfig {
  /// template id -> {name, blocks}
  final Map<String, ({String name, List<Block> blocks})> templates;

  /// Index 0 = Sunday ... 6 = Saturday (matches JS getDay and the web app).
  final List<String> week;

  /// date key -> blocks for that one day
  final Map<String, List<Block>> overrides;

  ScheduleConfig({required this.templates, required this.week, required this.overrides});

  factory ScheduleConfig.defaults() => ScheduleConfig(
        templates: {
          'wk': (name: 'Weekdays', blocks: weekdayTemplate),
          'sat': (name: 'Saturday', blocks: saturdayTemplate),
          'sun': (name: 'Sunday', blocks: sundayTemplate),
        },
        week: const ['sun', 'wk', 'wk', 'wk', 'wk', 'wk', 'sat'],
        overrides: {},
      );

  factory ScheduleConfig.fromJson(Map<String, dynamic>? j) {
    if (j == null) return ScheduleConfig.defaults();
    final d = ScheduleConfig.defaults();
    final t = <String, ({String name, List<Block> blocks})>{};
    final tj = j['templates'];
    if (tj is Map) {
      tj.forEach((k, v) {
        t[k.toString()] = (
          name: (v['name'] ?? k).toString(),
          blocks: [for (final b in (v['blocks'] as List? ?? const [])) Block.fromJson(Map<String, dynamic>.from(b))],
        );
      });
    }
    final o = <String, List<Block>>{};
    final oj = j['overrides'];
    if (oj is Map) {
      oj.forEach((k, v) {
        o[k.toString()] = [for (final b in (v['blocks'] as List? ?? const [])) Block.fromJson(Map<String, dynamic>.from(b))];
      });
    }
    final w = (j['week'] as List?)?.map((e) => e.toString()).toList();
    return ScheduleConfig(
      templates: t.isEmpty ? d.templates : t,
      week: (w != null && w.length == 7) ? w : d.week,
      overrides: o,
    );
  }

  Map<String, dynamic> toJson() => {
        'templates': {
          for (final e in templates.entries) e.key: {'name': e.value.name, 'blocks': [for (final b in e.value.blocks) b.toJson()]}
        },
        'week': week,
        'overrides': {
          for (final e in overrides.entries) e.key: {'blocks': [for (final b in e.value) b.toJson()]}
        },
      };

  /// The blocks as entered for a day (template or override).
  List<Block> rawBlocks(String day) {
    final o = overrides[day];
    if (o != null) return o;
    final tid = week[parseDay(day).weekday % 7];
    return (templates[tid] ?? templates.values.first).blocks;
  }

  /// Sorted, non-overlapping blocks covering 0..1440 with gaps filled.
  List<Block> blocksFor(String day) => normalize(rawBlocks(day));
}

List<Block> normalize(List<Block> raw) {
  final b = [...raw.where((x) => x.end > x.start)]..sort((a, c) => a.start.compareTo(c.start));
  final out = <Block>[];
  var t = 0;
  for (var x in b) {
    if (x.start < t) x = x.copyWith(start: t);
    if (x.end <= x.start) continue;
    if (x.start > t) out.add(Block(t, x.start, 'Unscheduled', Mode.free));
    out.add(x);
    t = x.end;
  }
  if (t < 1440) out.add(Block(t, 1440, 'Unscheduled', Mode.free));
  return out;
}

class Now {
  final String day;
  final List<Block> blocks;
  final int index;
  final Block block;
  final Block next;
  final bool nextIsTomorrow;
  final int secondsLeft;
  final double progress;
  Now(this.day, this.blocks, this.index, this.block, this.next, this.nextIsTomorrow, this.secondsLeft, this.progress);
}

/// Where the day is right now. Never needs a start button.
Now currentBlock(ScheduleConfig cfg, DateTime t) {
  final day = dayKey(t);
  final bs = cfg.blocksFor(day);
  final sec = t.hour * 3600 + t.minute * 60 + t.second;
  final m = sec / 60;
  final i = bs.indexWhere((b) => b.contains(m));
  final b = bs[i];
  final tomorrow = i + 1 >= bs.length;
  final n = tomorrow ? cfg.blocksFor(addDays(day, 1)).first : bs[i + 1];
  final left = b.end * 60 - sec;
  return Now(day, bs, i, b, n, tomorrow, left, 1 - left / (b.minutes * 60));
}

/// Remaining focus seconds today from time t.
int focusLeft(ScheduleConfig cfg, DateTime t) {
  final now = currentBlock(cfg, t);
  final m = t.hour * 60 + t.minute + t.second / 60;
  var s = 0.0;
  for (final b in now.blocks) {
    if (b.mode != Mode.focus || b.end <= m) continue;
    s += (b.end - (b.start > m ? b.start : m)) * 60;
  }
  return s.round();
}

String clock(int minute) {
  final m = ((minute % 1440) + 1440) % 1440;
  var h = m ~/ 60;
  final ap = h < 12 ? 'AM' : 'PM';
  h = h % 12 == 0 ? 12 : h % 12;
  return '$h:${(m % 60).toString().padLeft(2, '0')} $ap';
}

String hms(int s) {
  if (s < 0) s = 0;
  String p(int n) => n.toString().padLeft(2, '0');
  return '${p(s ~/ 3600)}:${p(s % 3600 ~/ 60)}:${p(s % 60)}';
}

String dur(num secs) {
  final s = secs.round() < 0 ? 0 : secs.round();
  final h = s ~/ 3600, m = s % 3600 ~/ 60;
  return h > 0 ? '${h}h ${m.toString().padLeft(2, '0')}m' : '${m}m';
}
