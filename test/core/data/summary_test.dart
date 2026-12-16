import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/data/drafts.dart';
import 'package:lachesis/core/data/queries.dart';
import 'package:lachesis/core/model/config.dart';
import 'package:lachesis/core/model/entry.dart';
import 'package:lachesis/core/model/enums.dart';
import 'package:lachesis/core/units/units.dart';
import 'package:lachesis/core/utils/day.dart';

import 'support.dart';

void main() {
  late Env env;
  setUp(() async => env = await Env.open());
  tearDown(() => env.close());
  final today = dayOf(DateTime.now());

  test('a log card finds its value behind 150 entries without one', () async {
    final t = await env.trackers.create(logDraft());
    final f = await env.trackers.fields(t.id);
    final now = DateTime.now();
    await env.entries.save(trackerId: t.id, timestamp: now.subtract(const Duration(days: 200)), values: [EntryValue(fieldNo: f[0].fieldNo, num: 72)]);
    for (var i = 1; i <= 150; i++) {
      await env.entries.save(trackerId: t.id, timestamp: now.subtract(Duration(days: i)), note: 'x');
    }
    expect((await loadSummary(env.isar, t, f, UnitSystem.metric, today)).bigValue, '72.0');
  });

  test('one day reads as day, not days', () async {
    for (final (k, c, unit) in [
      (TrackerKind.countdown, TrackerConfig(targetDay: addDays(today, 1)), 'day to go'),
      (TrackerKind.countdown, TrackerConfig(targetDay: addDays(today, -2)), 'days since'),
      (TrackerKind.abstinence, TrackerConfig(startDay: addDays(today, -1)), 'day'),
      (TrackerKind.milestone, TrackerConfig(startDay: addDays(today, -1)), 'day'),
    ]) {
      final t = await env.trackers.create(TrackerDraft(name: k.name, kind: k, config: c));
      expect((await loadSummary(env.isar, t, const [], UnitSystem.metric, today)).unit, unit);
    }
  });

  test('a due bar runs from the last visit, as on the tracker page', () async {
    final t = await env.trackers.create(const TrackerDraft(name: 'Haircut', kind: TrackerKind.momentLog, config: TrackerConfig(predict: true)));
    for (final ago in [104, 76, 48, 20]) {
      await env.entries.save(trackerId: t.id, timestamp: DateTime.now().subtract(Duration(days: ago)));
    }
    final due = (await loadDue(env.isar, today)).single;
    expect(daysBetweenDays(today, due.day), 8);
    expect(due.percent(today), closeTo(20 / 28 * 100, 0.1));
    expect(due.percent(addDays(due.day, 3)), 100);
  });
}
