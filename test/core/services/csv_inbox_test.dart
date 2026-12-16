import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/data/entry_repository.dart';
import 'package:lachesis/core/data/providers.dart';
import 'package:lachesis/core/model/entry.dart';
import 'package:lachesis/core/model/enums.dart';
import 'package:lachesis/core/model/tracker.dart';
import 'package:lachesis/core/services/csv_service.dart';
import 'package:lachesis/core/services/inbox_service.dart';
import 'package:lachesis/core/services/service_providers.dart';
import 'package:lachesis/core/units/units.dart';
import 'package:lachesis/core/utils/day.dart';
import 'package:lachesis/core/data/drafts.dart';
import 'package:lachesis/core/model/config.dart';

import 'svc_support.dart';

void main() {
  group('csvCell', () {
    // text cell, expected
    const rows = <(String, String)>[
      ('plain', 'plain'),
      ('a,b', '"a,b"'),
      ('say "hi"', '"say ""hi"""'),
      ('two\nlines', '"two\nlines"'),
      ('cr\rx', '"cr\rx"'),
      ('=SUM(A1)', "'=SUM(A1)"),
      ('+1', "'+1"),
      ('-1', "'-1"),
      ('@x', "'@x"),
      ('=a,b', '"\'=a,b"'),
      ('a=b', 'a=b'),
      ('', ''),
    ];
    for (final r in rows) {
      test('text ${r.$1.replaceAll('\n', r'\n').replaceAll('\r', r'\r')}', () => expect(csvCell(r.$1, text: true), r.$2));
    }
    test('numeric cells are never prefixed', () {
      expect(csvCell('-12.5'), '-12.5');
      expect(csvCell('+3'), '+3');
    });
  });

  group('CsvService', () {
    late Env env;
    setUp(() async => env = await Env.open());
    tearDown(() => env.close());

    test('columns, units, quoting, archived and calculated fields', () async {
      final t = await env.trackers.create(logDraft());
      final fs = await env.trackers.fields(t.id);
      final w = fs[0].fieldNo, h = fs[1].fieldNo;
      await env.entries.save(
        trackerId: t.id,
        timestamp: DateTime(2026, 12, 1, 8, 5),
        values: [EntryValue(fieldNo: w, num: 80), EntryValue(fieldNo: h, num: 200)],
        note: '=cmd,"x"',
      );
      await env.entries.save(trackerId: t.id, timestamp: DateTime(2026, 12, 2, 9), values: [EntryValue(fieldNo: w, num: 81.25)], note: '-5 left');
      await env.trackers.archiveField(t.id, h);
      final csv = await env.read(csvServiceProvider).build(t.id, UnitSystem.metric);
      final lines = csv.split('\r\n');
      expect(lines.last, '');
      expect(lines.first, 'Date,Time,Weight (kg),Mood,BMI (kg/m²),Note');
      expect(lines[1], startsWith('2026-12-01,08:05,80.0,,'));
      expect(lines[1], endsWith(',"\'=cmd,""x"""'));
      expect(lines[2], '2026-12-02,09:00,81.3,,,\'-5 left');
      expect(csv.contains('Height'), isFalse, reason: 'archived field leaves the CSV');
      // BMI column: the height is archived, so its operand is still read (old results stay)
      expect(lines[1].split(',')[4], '20.0');
      final imperial = await env.read(csvServiceProvider).build(t.id, UnitSystem.imperial);
      expect(imperial.split('\r\n').first, contains('Weight (lb)'));
    });

    test('a locked tracker needs to be open', () async {
      final t = await env.trackers.create(logDraft(locked: true));
      await expectLater(env.read(csvServiceProvider).build(t.id, UnitSystem.metric), throwsA(isA<StateError>()));
      env.read(lockGateProvider.notifier).unlock(t.id);
      expect(await env.read(csvServiceProvider).build(t.id, UnitSystem.metric), startsWith('Date,Time'));
    });
  });

  group('Inbox', () {
    late Env env;
    late EntryRepository repo;
    late Tracker counter;
    setUp(() async {
      env = await Env.open();
      repo = env.read(entryRepositoryProvider);
      counter = await env.trackers.create(const TrackerDraft(name: 'Cig', kind: TrackerKind.counter, config: TrackerConfig(step: 1)));
    });
    tearDown(() => env.close());

    Map<String, Object?> tap(String id, int tid, DateTime at, {int amount = 1}) =>
        {'id': id, 'trackerId': tid, 'amount': amount, 'timeMs': at.millisecondsSinceEpoch, 'day': dayOf(at)};

    test('draining the same ids twice logs once, and ids are acked after the write', () async {
      final at = DateTime(2026, 12, 10, 12);
      final acked = <List<String>>[];
      var countAtAck = -1;
      final svc = InboxService(
        readInbox: () async => [tap('a', counter.id, at), tap('b', counter.id, at.add(const Duration(minutes: 1)), amount: 2)],
        ackInbox: (ids) async {
          countAtAck = await env.isar.entrys.count();
          acked.add(ids);
        },
        entries: repo,
      );
      expect(await svc.drain(), 2);
      expect(countAtAck, 2, reason: 'ack comes after the write');
      expect(await svc.drain(), 0);
      expect(await env.isar.entrys.count(), 2);
      expect(acked, [['a', 'b'], ['a', 'b']]);
      expect(await repo.counterToday(counter.id, today: 20261210), 3);
    });

    test('unknown or deleted trackers are dropped, bad rows are left unconfirmed', () async {
      final at = DateTime(2026, 12, 10, 12);
      final gone = await env.trackers.create(const TrackerDraft(name: 'Gone', kind: TrackerKind.counter));
      await env.trackers.delete(gone.id);
      List<String>? acked;
      final svc = InboxService(
        readInbox: () async => [
          tap('ok', counter.id, at),
          tap('ghost', 9999, at),
          tap('del', gone.id, at),
          tap('zero', counter.id, at.add(const Duration(minutes: 5)), amount: 0),
          {'id': 'bad', 'trackerId': 'x'},
        ],
        ackInbox: (ids) async => acked = ids,
        entries: repo,
      );
      expect(await svc.drain(), 1);
      expect(acked, containsAll(['ok', 'ghost', 'del', 'zero']));
      expect(acked, isNot(contains('bad')) , reason: 'a row we cannot read is left for a newer app');
    });

    test('day follows the time of the tap, not the time of the drain', () async {
      final before = DateTime(2026, 12, 10, 23, 59, 59);
      final after = DateTime(2026, 12, 11, 0, 0, 1);
      final svc = InboxService(
        readInbox: () async => [tap('a', counter.id, before), tap('b', counter.id, after)],
        ackInbox: (_) async {},
        entries: repo,
      );
      await svc.drain(); // drained "later", on another day
      final es = await repo.all(counter.id);
      expect([for (final e in es) e.day], [20261210, 20261211]);
      for (final e in es) {
        expect(e.day, dayOf(e.timestamp));
      }
      expect(await repo.counterToday(counter.id, today: 20261210), 1);
      expect(await repo.counterToday(counter.id, today: 20261211), 1);
    });
  });
}
