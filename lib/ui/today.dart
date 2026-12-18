import 'package:material_ui/material_ui.dart';

import '../app_state.dart';
import '../core/schedule.dart';
import 'theme.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, required this.app, required this.go});
  final AppState app;
  final void Function(int tab) go;

  @override
  Widget build(BuildContext context) {
    final n = app.now;
    final t = DateTime.now();
    final m = t.hour * 60 + t.minute + t.second / 60;
    final real = n.blocks.where((b) => b.mode != Mode.free && b.mode != Mode.sleep).toList();
    final done = real.where((b) => b.end <= m).length;
    final need = app.workDueToday(), left = focusLeft(app.schedule, t);
    final task = app.nextTask();
    final wide = MediaQuery.sizeOf(context).width > 900;

    final timer = Panel(
      padding: const EdgeInsets.all(28),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 10, height: 10, decoration: BoxDecoration(color: DF.mode(n.block.mode), shape: BoxShape.circle)),
          const SizedBox(width: 10),
          Text('${modeLabels[n.block.mode]} mode', style: const TextStyle(color: DF.mute)),
        ]),
        const SizedBox(height: 10),
        Text(n.block.name, style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w500)),
        const SizedBox(height: 8),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(hms(n.secondsLeft),
              style: const TextStyle(fontSize: 112, fontWeight: FontWeight.w300, height: 1, fontFeatures: [FontFeature.tabularFigures()])),
        ),
        const SizedBox(height: 6),
        Text('remaining · ${clock(n.block.start)} to ${clock(n.block.end)}', style: const TextStyle(color: DF.mute)),
        const SizedBox(height: 16),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(value: n.progress.clamp(0, 1), minHeight: 6, backgroundColor: DF.line, color: DF.acc),
        ),
        const SizedBox(height: 14),
        Text('Next: ${n.next.name} at ${clock(n.next.start)}${n.nextIsTomorrow ? ' tomorrow' : ''}', style: const TextStyle(color: DF.mute)),
      ]),
    );

    final next = Panel(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(n.block.mode == Mode.focus ? 'Your next task' : 'Up next in your next focus session',
            style: const TextStyle(color: DF.mute, fontSize: 13)),
        const SizedBox(height: 10),
        if (task == null) ...[
          const Text('Nothing planned', style: TextStyle(fontSize: 24)),
          const SizedBox(height: 8),
          const Text('Add tasks and DAYFLOW picks what to do next from your schedule, deadlines and priority.', style: TextStyle(color: DF.mute)),
          const SizedBox(height: 16),
          FilledButton(onPressed: () => go(2), child: const Text('Add a task')),
        ] else ...[
          Text('${task['title']}', style: const TextStyle(fontSize: 24)),
          const SizedBox(height: 10),
          for (final (l, v) in [
            ('Client', task['client']),
            ('Project', task['project']),
            ('Estimate', (task['est'] as num? ?? 0) > 0 ? dur((task['est'] as num) * 60) : null),
            ('Spent', (task['act'] as num? ?? 0) > 0 ? dur(task['act'] as num) : null),
            ('Deadline', (task['due'] as String? ?? '').isEmpty ? null : (task['due'] == app.today ? 'Today' : fdate(task['due'] as String))),
          ])
            if (v != null && '$v'.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(children: [SizedBox(width: 80, child: Text(l, style: const TextStyle(color: DF.mute))), Expanded(child: Text('$v'))]),
              ),
          const SizedBox(height: 14),
          Wrap(spacing: 8, children: [
            FilledButton(onPressed: () => app.completeTask(task['id'] as String, true), child: const Text('Mark complete')),
            OutlinedButton(onPressed: () => go(2), child: const Text('All tasks')),
          ]),
        ],
      ]),
    );

    return ListView(padding: const EdgeInsets.all(24), children: [
      if (wide)
        IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [Expanded(flex: 3, child: timer), const SizedBox(width: 16), Expanded(flex: 2, child: next)]))
      else ...[timer, const SizedBox(height: 16), next],
      const SizedBox(height: 16),
      Timeline(blocks: n.blocks, minute: m),
      const SizedBox(height: 16),
      Tiles(children: [
        Stat('Activities done', '$done/${real.length}'),
        Stat('Focus left today', dur(left)),
        Stat('Pending tasks', '${app.openTasks.length}'),
        Stat('Awaiting client', '${app.awaitingClient}'),
        Stat('Work due today', dur(need), warn: need > left),
      ]),
      if (need > left && need > 0) ...[
        const SizedBox(height: 12),
        Panel(child: Text('Overloaded: ${dur(need)} of work is due today but only ${dur(left)} of focus time is left. Move a task or a deadline.',
            style: const TextStyle(color: DF.warn))),
      ],
      const SizedBox(height: 16),
      Panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text("Today's timeline", style: TextStyle(fontSize: 18)),
          const SizedBox(height: 8),
          for (final b in n.blocks.where((b) => b.mode != Mode.free || b.minutes >= 15))
            Opacity(
              opacity: b.end <= m ? .55 : 1,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(children: [
                  SizedBox(width: 90, child: Text(clock(b.start), style: const TextStyle(color: DF.mute))),
                  Container(width: 8, height: 8, decoration: BoxDecoration(color: DF.mode(b.mode), shape: BoxShape.circle)),
                  const SizedBox(width: 10),
                  Expanded(child: Text(b.name, style: TextStyle(color: b.contains(m) ? DF.acc : DF.ink))),
                  if (b.contains(m)) const Text('Now', style: TextStyle(color: DF.acc)),
                ]),
              ),
            ),
        ]),
      ),
    ]);
  }
}

class Timeline extends StatelessWidget {
  const Timeline({super.key, required this.blocks, required this.minute, this.height = 44});
  final List<Block> blocks;
  final double minute;
  final double height;
  @override
  Widget build(BuildContext context) => Column(children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            height: height,
            child: LayoutBuilder(builder: (c, box) {
              return Stack(children: [
                Row(children: [
                  for (final b in blocks)
                    Container(
                      width: box.maxWidth * b.minutes / 1440,
                      decoration: BoxDecoration(
                        color: b.mode == Mode.free ? DF.panel : DF.mode(b.mode).withValues(alpha: b.end <= minute ? .45 : 1),
                        border: const Border(right: BorderSide(color: DF.bg)),
                      ),
                    ),
                ]),
                Positioned(left: box.maxWidth * minute / 1440 - 1, top: 0, bottom: 0, child: Container(width: 2, color: DF.ink)),
              ]);
            }),
          ),
        ),
        const SizedBox(height: 6),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (final l in const ['12 AM', '6 AM', '12 PM', '6 PM', '12 AM']) Text(l, style: const TextStyle(color: DF.mute, fontSize: 12)),
        ]),
      ]);
}
