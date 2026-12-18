import 'package:dayflow/core/schedule.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final cfg = ScheduleConfig.defaults();

  test('weekday covers the whole day', () {
    final b = cfg.blocksFor('2026-12-18'); // Friday
    expect(b.first.start, 0);
    expect(b.last.end, 1440);
    for (var i = 1; i < b.length; i++) {
      expect(b[i].start, b[i - 1].end);
    }
    expect(b.where((x) => x.mode == Mode.focus).length, 7);
  });

  test('timer finds Focus 02 and counts down', () {
    final n = currentBlock(cfg, DateTime(2026, 12, 18, 11, 45, 25));
    expect(n.block.name, 'Focus 02');
    expect(n.secondsLeft, 35 * 60 - 25);
    expect(n.next.name, 'Break 02');
  });

  test('transitions at the exact boundary', () {
    expect(currentBlock(cfg, DateTime(2026, 12, 18, 10, 29, 59)).block.name, 'Focus 01');
    expect(currentBlock(cfg, DateTime(2026, 12, 18, 10, 30)).block.name, 'Break 01');
  });

  test('last block of the day points to tomorrow', () {
    final n = currentBlock(cfg, DateTime(2026, 12, 18, 23, 0));
    expect(n.block.name, 'Focus 07');
    expect(n.nextIsTomorrow, true);
    expect(n.next.name, 'Sleep');
  });

  test('saturday and sunday use their own templates', () {
    expect(cfg.blocksFor('2026-12-19').any((b) => b.name == 'Lunch'), true);
    expect(cfg.blocksFor('2026-12-20').any((b) => b.name == 'Personal project'), true);
  });

  test('gaps become unscheduled time and overlaps are trimmed', () {
    final b = normalize([Block(60, 120, 'A', Mode.focus), Block(100, 200, 'B', Mode.rest), Block(300, 360, 'C', Mode.focus)]);
    expect(b.map((x) => '${x.name}:${x.start}-${x.end}').toList(),
        ['Unscheduled:0-60', 'A:60-120', 'B:120-200', 'Unscheduled:200-300', 'C:300-360', 'Unscheduled:360-1440']);
  });

  test('a one-day override wins over the template', () {
    final c = ScheduleConfig.defaults();
    c.overrides['2026-12-18'] = [Block(0, 1440, 'Holiday', Mode.rest)];
    expect(c.blocksFor('2026-12-18').single.name, 'Holiday');
    expect(c.blocksFor('2026-12-17').length, greaterThan(1));
  });

  test('config round-trips through JSON (shared with the web app format)', () {
    final j = cfg.toJson();
    final back = ScheduleConfig.fromJson(j);
    expect(back.blocksFor('2026-12-18').length, cfg.blocksFor('2026-12-18').length);
    expect(back.week, cfg.week);
  });

  test('focus left today', () {
    // At 14:00: 10 min of Focus 03 + Focus 04..07 (90*4) = 370 min
    expect(focusLeft(cfg, DateTime(2026, 12, 18, 14, 0)), 370 * 60);
  });
}
