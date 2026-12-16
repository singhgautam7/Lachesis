import 'dart:convert';

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/data/drafts.dart';
import 'package:lachesis/core/data/providers.dart';
import 'package:lachesis/core/data/queries.dart';
import 'package:lachesis/core/data/summary.dart';
import 'package:lachesis/core/model/config.dart';
import 'package:lachesis/core/model/entry.dart';
import 'package:lachesis/core/model/enums.dart';
import 'package:lachesis/core/model/reminder.dart';
import 'package:lachesis/core/services/settings.dart';
import 'package:lachesis/core/services/snapshot_service.dart';
import 'package:lachesis/core/utils/day.dart';

import 'svc_support.dart';

void main() {
  late Env env;
  late int lockedId, lockedCountdownId, openId;
  final now = DateTime.now();
  final today = dayOf(now);
  final at = DateTime(now.year, now.month, now.day, 7);
  const secrets = ['secretnote', '777.7', 'SecretMsg'];

  setUp(() async {
    env = await Env.open();
    final l = await env.trackers.create(logDraft(name: 'SecretName', locked: true));
    final o = await env.trackers.create(logDraft(name: 'Open'));
    final lc = await env.trackers.create(TrackerDraft(
        name: 'SecretCount', kind: TrackerKind.countdown, isLocked: true, config: TrackerConfig(targetDay: addDays(today, 10))));
    await env.trackers.create(TrackerDraft(name: 'OpenCount', kind: TrackerKind.countdown, config: TrackerConfig(targetDay: addDays(today, 5))));
    lockedId = l.id;
    openId = o.id;
    lockedCountdownId = lc.id;
    final lw = (await env.trackers.fields(l.id)).first.fieldNo;
    final ow = (await env.trackers.fields(o.id)).first.fieldNo;
    await env.entries.save(trackerId: l.id, timestamp: at, values: [EntryValue(fieldNo: lw, num: 777.7)], note: 'secretnote');
    await env.entries.save(trackerId: o.id, timestamp: at, values: [EntryValue(fieldNo: ow, num: 70)], note: 'public note');
    await env.read(reminderRepositoryProvider).save(Reminder()
      ..trackerId = l.id
      ..message = 'SecretMsg');
  });
  tearDown(() => env.close());

  void clean(Object? out, String what) {
    final s = out is String ? out : jsonEncode(out);
    for (final x in secrets) {
      expect(s.contains(x), isFalse, reason: '$what leaked $x');
    }
  }

  test('cross-tracker queries and providers show nothing of a locked tracker', () async {
    final repo = env.read(entryRepositoryProvider);
    final ym = now.year * 100 + now.month;
    for (final unlocked in [false, true]) {
      if (unlocked) env.read(lockGateProvider.notifier).unlock(lockedId); // open in this session, still never in cross queries
      final recent = await repo.recent(50);
      expect(recent.map((e) => e.trackerId), [openId]);
      expect((await repo.onDay(today)).map((e) => e.trackerId), [openId]);
      expect(await repo.searchNotes('secret'), isEmpty);
      expect((await repo.searchNotes('note')).map((e) => e.trackerId), [openId]);
      expect(await repo.openTrackerIds(), isNot(contains(lockedId)));
      expect(await repo.openTrackerIds(), isNot(contains(lockedCountdownId)));

      expect((await env.read(recentEntriesProvider(50).future)).map((e) => e.trackerId), [openId]);
      expect((await env.read(dayEntriesProvider(today).future)).map((e) => e.trackerId), [openId]);
      expect(await env.read(searchNotesProvider('secret').future), isEmpty);

      final due = await env.read(dueSoonProvider.future);
      expect(due.map((d) => d.trackerName), ['OpenCount']);
      expect((await loadDue(env.isar, today)).map((d) => d.trackerId), isNot(anyOf(contains(lockedId), contains(lockedCountdownId))));

      final month = await env.read(monthProvider(ym).future);
      for (final m in month.marks.values) {
        expect(m.trackerIds, isNot(contains(lockedId)));
      }
      expect(month.marks[today]?.count, 1);
      expect(month.lockedDays, contains(today), reason: 'a locked day shows only that something happened');

      for (final r in InsightsRange.values) {
        final ins = await env.read(insightsProvider(r).future);
        expect(ins.entryCount, 1);
        expect(ins.streaks.map((s) => s.trackerId), isNot(contains(lockedId)));
        expect(ins.biggestChanges.map((c) => c.trackerId), isNot(contains(lockedId)));
        expect(ins.upcoming.map((d) => d.trackerId), isNot(contains(lockedCountdownId)));
        expect(ins.streaks.map((s) => s.trackerName), isNot(contains('SecretName')));
      }
    }
  });

  test('a locked tracker\'s own reads are empty until it is opened, and it relocks', () async {
    final repo = env.read(entryRepositoryProvider);
    expect(await repo.page(lockedId, 0), isEmpty);
    expect(await repo.all(lockedId), isEmpty);
    expect(await repo.count(lockedId), 0);
    expect(await repo.latest(lockedId), isNull);
    expect(await repo.inRange(lockedId, 0, 99999999), isEmpty);
    expect(await env.read(latestEntryProvider(lockedId).future), isNull);
    expect(await env.read(entriesPageProvider((lockedId, 0)).future), isEmpty);
    expect(await env.read(photosForTrackerProvider(lockedId).future), isEmpty);
    final sum = await env.read(trackerSummaryProvider(lockedId).future);
    expect(sum.locked, isTrue);
    clean([sum.bigValue, sum.lastText, sum.label, sum.subText, sum.spark], 'summary');
    expect(sum.entryCount, 0);
    expect(sum.bigValue, isNull);

    final gate = env.read(lockGateProvider.notifier);
    gate.unlock(lockedId);
    expect((await repo.page(lockedId, 0)).single.note, 'secretnote');
    gate.relockAll();
    expect(await repo.page(lockedId, 0), isEmpty);
  });

  test('native snapshot and reminders carry no value, note or message of a locked tracker', () async {
    String? snap, rem;
    final svc = SnapshotService(
      isar: env.isar,
      sendSnapshot: (j) async => snap = j,
      sendReminders: (j) async => rem = j,
      settings: () => const SettingsState(themeMode: ThemeMode.light),
    );
    await svc.flush(force: true);
    expect(snap, isNotNull);
    expect(rem, isNotNull);
    clean(snap, 'snapshot');
    clean(rem, 'reminders');
    final rows = (jsonDecode(snap!)['trackers'] as List).cast<Map<String, dynamic>>();
    final lockedRows = rows.where((r) => r['locked'] == true).toList();
    expect(lockedRows, hasLength(2));
    for (final r in lockedRows) {
      // contracts.md section 3: locked rows carry only these keys
      expect(r.keys.toSet(), {'id', 'name', 'icon', 'color', 'locked'});
    }
    expect((jsonDecode(snap!)['due'] as List).map((d) => d['trackerId']), isNot(contains(lockedCountdownId)));
    final r = (jsonDecode(rem!) as List).single as Map<String, dynamic>;
    expect(r['trackerId'], lockedId);
    expect(r['locked'], isTrue);
    expect(r['name'], '');
    expect(r['message'], '');
    expect(rem, isNot(anyOf(contains('SecretName'), contains('SecretCount'))), reason: 'notifications never show the name');
  });
}
