import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../core/schedule.dart';
import 'theme.dart';

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key, required this.app});
  final AppState app;
  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  String editing = 'wk'; // template id, or a date key for a one-day change
  AppState get app => widget.app;
  ScheduleConfig get cfg => app.schedule;
  bool get isDay => cfg.overrides.containsKey(editing);

  List<Block> get list => isDay ? cfg.overrides[editing]! : cfg.templates[editing]!.blocks;
  set list(List<Block> v) {
    if (isDay) {
      cfg.overrides[editing] = v;
    } else {
      cfg.templates[editing] = (name: cfg.templates[editing]!.name, blocks: v);
    }
    app.saveSchedule();
  }

  @override
  Widget build(BuildContext context) {
    if (!cfg.templates.containsKey(editing) && !cfg.overrides.containsKey(editing)) editing = cfg.templates.keys.first;
    const days = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    final focus = list.where((b) => b.mode == Mode.focus).fold<int>(0, (s, b) => s + b.minutes);
    return ListView(padding: const EdgeInsets.all(24), children: [
      const H2('Schedule'),
      const Text('The timer follows this automatically. No start or stop.', style: TextStyle(color: DF.mute)),
      const SizedBox(height: 16),
      Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Weekly routine', style: TextStyle(fontSize: 18)),
        const SizedBox(height: 10),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final i in [1, 2, 3, 4, 5, 6, 0])
            SizedBox(
              width: 170,
              child: DropdownButtonFormField(
                isExpanded: true,
                initialValue: cfg.week[i],
                decoration: InputDecoration(labelText: days[i]),
                items: [for (final e in cfg.templates.entries) DropdownMenuItem(value: e.key, child: Text(e.value.name))],
                onChanged: (v) {
                  if (v == null) return;
                  cfg.week[i] = v;
                  app.saveSchedule();
                },
              ),
            ),
        ]),
      ])),
      const SizedBox(height: 16),
      Panel(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          for (final e in cfg.templates.entries)
            ChoiceChip(label: Text(e.value.name), selected: editing == e.key, onSelected: (_) => setState(() => editing = e.key)),
          for (final k in cfg.overrides.keys.where((k) => k.compareTo(app.today) >= 0).toList()..sort())
            ChoiceChip(label: Text(fdate(k)), selected: editing == k, onSelected: (_) => setState(() => editing = k)),
          OutlinedButton.icon(onPressed: _customizeDay, icon: const Icon(Icons.event), label: const Text('Change one day')),
          OutlinedButton.icon(onPressed: _newTemplate, icon: const Icon(Icons.add), label: const Text('New template')),
          if (isDay)
            TextButton(
                onPressed: () {
                  cfg.overrides.remove(editing);
                  editing = cfg.week[parseDay(editing).weekday % 7];
                  app.saveSchedule();
                  setState(() {});
                },
                child: const Text('Reset day to routine')),
        ]),
        const SizedBox(height: 14),
        for (var i = 0; i < list.length; i++) _row(i),
        const SizedBox(height: 10),
        Wrap(spacing: 12, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
          OutlinedButton.icon(
              onPressed: () {
                final last = list.isEmpty ? null : list.last;
                final s = last == null ? 540 : (last.end > 1410 ? 1410 : last.end);
                list = [...list, Block(s, (s + 30).clamp(0, 1440), 'New activity', Mode.focus)];
                setState(() {});
              },
              icon: const Icon(Icons.add),
              label: const Text('Add block')),
          Text('${list.where((b) => b.mode == Mode.focus).length} focus sessions · ${dur(focus * 60)}', style: const TextStyle(color: DF.mute)),
        ]),
      ])),
    ]);
  }

  Widget _row(int i) {
    final b = list[i];
    Future<void> time(bool start) async {
      final cur = start ? b.start : b.end;
      final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: (cur ~/ 60) % 24, minute: cur % 60));
      if (t == null) return;
      var v = t.hour * 60 + t.minute;
      if (!start && v == 0) v = 1440;
      final nb = start ? b.copyWith(start: v) : b.copyWith(end: v);
      if (nb.end <= nb.start) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('An activity must end after it starts.')));
        return;
      }
      final l = [...list]..[i] = nb;
      l.sort((a, c) => a.start.compareTo(c.start));
      list = l;
      setState(() {});
    }

    final times = [
      TextButton(onPressed: () => time(true), child: Text(clock(b.start))),
      const Text('–', style: TextStyle(color: DF.mute)),
      TextButton(onPressed: () => time(false), child: Text(clock(b.end))),
    ];
    final name = CommitField(
      key: ValueKey('n$editing$i${b.start}'),
      text: b.name,
      onCommit: (v) {
        if (v.trim().isEmpty || v == b.name) return;
        list = [...list]..[i] = b.copyWith(name: v.trim());
      },
    );
    final mode = DropdownButton<Mode>(
      value: b.mode,
      underline: const SizedBox(),
      items: [for (final m in Mode.values.where((m) => m != Mode.free)) DropdownMenuItem(value: m, child: Text(modeLabels[m]!))],
      onChanged: (m) {
        if (m == null) return;
        list = [...list]..[i] = b.copyWith(mode: m);
        setState(() {});
      },
    );
    final remove = IconButton(
        tooltip: 'Remove',
        onPressed: list.length <= 1
            ? null
            : () {
                list = [...list]..removeAt(i);
                setState(() {});
              },
        icon: const Icon(Icons.close));
    return LayoutBuilder(builder: (c, box) {
      if (box.maxWidth >= 640) {
        return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(children: [...times, const SizedBox(width: 8), Expanded(child: name), const SizedBox(width: 8), mode, remove]));
      }
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: DF.line))),
        child: Column(children: [
          Row(children: [Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: Row(children: times))), remove]),
          Row(children: [Expanded(child: name), const SizedBox(width: 8), mode]),
        ]),
      );
    });
  }

  Future<void> _customizeDay() async {
    final d = await showDatePicker(context: context, firstDate: DateTime.now().subtract(const Duration(days: 1)), lastDate: DateTime(2035), initialDate: DateTime.now());
    if (d == null) return;
    final k = dayKey(d);
    cfg.overrides[k] ??= [...cfg.rawBlocks(k)];
    app.saveSchedule();
    setState(() => editing = k);
  }

  Future<void> _newTemplate() async {
    final c = TextEditingController();
    final ok = await showDialog<bool>(
        context: context,
        builder: (d) => AlertDialog(
              title: const Text('New template'),
              content: TextField(controller: c, autofocus: true, decoration: const InputDecoration(labelText: 'Name, like Client shoot day')),
              actions: [
                TextButton(onPressed: () => Navigator.pop(d, false), child: const Text('Cancel')),
                FilledButton(onPressed: () => Navigator.pop(d, true), child: const Text('Create')),
              ],
            ));
    if (ok != true || c.text.trim().isEmpty) return;
    final id = 't${DateTime.now().millisecondsSinceEpoch}';
    cfg.templates[id] = (name: c.text.trim(), blocks: [...list]);
    app.saveSchedule();
    setState(() => editing = id);
  }
}

/// Text field that saves when you press Enter or leave it.
class CommitField extends StatefulWidget {
  const CommitField({super.key, required this.text, required this.onCommit, this.label});
  final String text;
  final String? label;
  final void Function(String) onCommit;
  @override
  State<CommitField> createState() => _CommitFieldState();
}

class _CommitFieldState extends State<CommitField> {
  late final c = TextEditingController(text: widget.text);
  final f = FocusNode();
  @override
  void initState() {
    super.initState();
    f.addListener(() {
      if (!f.hasFocus) widget.onCommit(c.text);
    });
  }

  @override
  void dispose() {
    c.dispose();
    f.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
      controller: c, focusNode: f, onSubmitted: widget.onCommit, decoration: InputDecoration(isDense: true, labelText: widget.label));
}
