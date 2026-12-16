import 'package:flutter_test/flutter_test.dart';
import 'package:isar_community/isar.dart';
import 'package:lachesis/core/data/drafts.dart';
import 'package:lachesis/core/data/entry_repository.dart';
import 'package:lachesis/core/data/providers.dart';
import 'package:lachesis/core/data/photo_repository.dart';
import 'package:lachesis/core/data/queries.dart';
import 'package:lachesis/core/model/config.dart';
import 'package:lachesis/core/model/entry.dart';
import 'package:lachesis/core/model/enums.dart';
import 'package:lachesis/core/model/photo.dart';
import 'package:lachesis/core/model/reminder.dart';
import 'package:lachesis/core/model/tracker.dart';
import 'package:lachesis/core/units/units.dart';
import 'package:lachesis/core/utils/day.dart';

import 'support.dart';

void main() {
  late Env env;
  late EntryRepository repo;
  setUp(() async {
    env = await Env.open();
    repo = env.read(entryRepositoryProvider);
  });
  tearDown(() => env.close());

  test('delete and restore bring back the entry, its photos and reminders', () async {
    final t = await env.trackers.create(logDraft());
    final w = (await env.trackers.fields(t.id)).first.fieldNo;
    final e = await repo.save(
      trackerId: t.id,
      timestamp: DateTime(2026, 12, 3, 8),
      values: [EntryValue(fieldNo: w, num: 70)],
      note: 'n',
      newPhotos: [StagedPhoto(trackerId: t.id, fieldNo: w, fileName: 'a.jpg', thumbName: 'a_t.jpg')],
    );
    await env.read(reminderRepositoryProvider).save(Reminder()
      ..trackerId = t.id
      ..entryId = e.id);
    final snap = await repo.delete(e.id);
    expect(await repo.get(e.id), isNull);
    expect(await env.isar.photos.count(), 0);
    expect(await env.isar.reminders.count(), 0);
    expect(snap.photos, hasLength(1));
    await repo.restore(snap);
    final back = (await repo.get(e.id))!;
    expect(back.note, 'n');
    expect(back.day, 20261203);
    expect(back.value(w)!.num, 70);
    expect(await env.isar.photos.filter().entryIdEqualTo(e.id).count(), 1);
    expect(await env.isar.reminders.filter().entryIdEqualTo(e.id).count(), 1);
    expect(await repo.count(t.id), 1);
  });

  test('photos come newest entry first, also when a past day is logged later', () async {
    final t = await env.trackers.create(logDraft());
    final w = (await env.trackers.fields(t.id)).first.fieldNo;
    Future<void> log(DateTime d, String n) => repo.save(
          trackerId: t.id,
          timestamp: d,
          values: [EntryValue(fieldNo: w, num: 70)],
          newPhotos: [StagedPhoto(trackerId: t.id, fieldNo: w, fileName: '$n.jpg', thumbName: '${n}_t.jpg')],
        );
    await log(DateTime(2026, 12, 16), 'dec');
    await log(DateTime(2026, 9, 23), 'sep');
    await log(DateTime(2026, 11, 4), 'nov');
    final list = await env.read(photoRepositoryProvider).forTracker(t.id);
    expect([for (final ph in list) ph.fileName], ['dec.jpg', 'nov.jpg', 'sep.jpg']);
    // Moving an entry to another day reorders them and wakes the listeners.
    final fired = env.isar.photos.filter().trackerIdEqualTo(t.id).watchLazy().first;
    final sep = (await repo.all(t.id)).first;
    await repo.save(trackerId: t.id, entryId: sep.id, timestamp: DateTime(2026, 12, 20), values: sep.values);
    await fired.timeout(const Duration(seconds: 5));
    expect([for (final ph in await env.read(photoRepositoryProvider).forTracker(t.id)) ph.fileName], ['sep.jpg', 'dec.jpg', 'nov.jpg']);
  });

  test('one entry per day: clash throws, edit and other days do not', () async {
    final t = await env.trackers.create(logDraft(oneEntryPerDay: true));
    final a = await repo.save(trackerId: t.id, timestamp: DateTime(2026, 12, 3, 8));
    final clash = await repo.save(trackerId: t.id, timestamp: DateTime(2026, 12, 3, 20)).then<Object?>((_) => null, onError: (Object x) => x);
    expect(clash, isA<DayTakenException>());
    expect((clash as DayTakenException).existingEntryId, a.id);
    expect(clash.day, 20261203);
    expect(await repo.count(t.id), 1);
    await repo.save(trackerId: t.id, entryId: a.id, timestamp: DateTime(2026, 12, 3, 9), note: 'edited');
    await repo.save(trackerId: t.id, timestamp: DateTime(2026, 12, 4, 8));
    expect(await repo.count(t.id), 2);
    // moving an entry onto a taken day clashes too
    final b = (await repo.all(t.id)).last;
    await expectLater(repo.save(trackerId: t.id, entryId: b.id, timestamp: DateTime(2026, 12, 3, 10)), throwsA(isA<DayTakenException>()));
    expect(await repo.dayTaken(t.id, 20261203), isTrue);
    expect(await repo.dayTaken(t.id, 20261203, exceptEntryId: a.id), isFalse);
    // a note on a taken day is not a second entry
    await repo.save(trackerId: t.id, timestamp: DateTime(2026, 12, 3, 11), note: 'x', isNote: true);
    // a trackers without the rule takes many
    final free = await env.trackers.create(logDraft(name: 'Free'));
    await repo.save(trackerId: free.id, timestamp: DateTime(2026, 12, 3, 8));
    await repo.save(trackerId: free.id, timestamp: DateTime(2026, 12, 3, 9));
    expect(await repo.count(free.id), 2);
  });

  test('counter taps, undo, and undo never touches another day', () async {
    final t = await env.trackers.create(const TrackerDraft(name: 'Cig', kind: TrackerKind.counter, config: TrackerConfig(step: 2)));
    const today = 20261210;
    expect(await repo.undoLastTapToday(t.id, today: today), isNull, reason: 'nothing to undo, never below zero');
    final yesterday = await repo.addAmount(t.id, at: DateTime(2026, 12, 9, 23, 59));
    expect(yesterday.amount, 2, reason: 'step is the default amount');
    expect(await repo.undoLastTapToday(t.id, today: today), isNull);
    expect(await repo.count(t.id), 1, reason: 'yesterday\'s tap stays');
    await repo.addAmount(t.id, amount: 1, at: DateTime(2026, 12, 10, 0, 0, 1));
    final last = await repo.addAmount(t.id, amount: 5, at: DateTime(2026, 12, 10, 9));
    await repo.addAmount(t.id, amount: 3, at: DateTime(2026, 12, 10, 8));
    expect(await repo.counterToday(t.id, today: today), 9);
    final undone = (await repo.undoLastTapToday(t.id, today: today))!;
    expect(undone.entry.id, last.id, reason: 'the newest tap by time');
    expect(await repo.counterToday(t.id, today: today), 4);
    await repo.restore(undone);
    expect(await repo.counterToday(t.id, today: today), 9);
    await repo.undoLastTapToday(t.id, today: today);
    await repo.undoLastTapToday(t.id, today: today);
    await repo.undoLastTapToday(t.id, today: today);
    expect(await repo.counterToday(t.id, today: today), 0);
    expect(await repo.undoLastTapToday(t.id, today: today), isNull);
    expect(await repo.counterTotals(t.id, 20261209, 20261210), {20261209: 2});
    expect(await repo.count(t.id), 1);
  });

  test('paging is newest first, 50 a page, with no gaps', () async {
    final t = await env.trackers.create(logDraft());
    final es = [
      for (var i = 0; i < 120; i++)
        Entry()
          ..trackerId = t.id
          ..timestamp = DateTime(2026, 1, 1).add(Duration(hours: i * 5))
          ..day = dayOf(DateTime(2026, 1, 1).add(Duration(hours: i * 5))),
    ]..shuffle();
    await repo.importBatch(t.id, es);
    final pages = [for (var p = 0; p < 4; p++) await repo.page(t.id, p)];
    expect(pages.map((p) => p.length), [50, 50, 20, 0]);
    final flat = pages.expand((p) => p).toList();
    for (var i = 1; i < flat.length; i++) {
      expect(flat[i].timestamp.isBefore(flat[i - 1].timestamp), isTrue);
    }
    expect(flat.first.timestamp, DateTime(2026, 1, 1).add(const Duration(hours: 119 * 5)));
    expect((await repo.latest(t.id))!.id, flat.first.id);
    expect((await repo.all(t.id)).first.timestamp, flat.last.timestamp);
  });

  test('speed: 20 trackers, 50,000 entries', () async {
    final today = dayOf(DateTime.now());
    final ts = <Tracker>[];
    for (var i = 0; i < 20; i++) {
      ts.add(await env.trackers.create(logDraft(name: 'T$i')));
    }
    var n = 0;
    for (final t in ts) {
      final w = (await env.trackers.fields(t.id)).first.fieldNo;
      final es = <Entry>[];
      for (var i = 0; i < 2500; i++, n++) {
        final day = addDays(today, -(i % 500));
        final e = Entry()
          ..trackerId = t.id
          ..day = day
          ..timestamp = dateOfDay(day).add(Duration(hours: 6, minutes: i % 600))
          ..values = [EntryValue(fieldNo: w, num: 60 + (i % 40).toDouble())];
        if (i % 10 == 0) e.note = 'note $i';
        es.add(e);
      }
      await repo.importBatch(t.id, es);
    }
    expect(await env.isar.entrys.count(), 50000);
    final ym = today ~/ 100;
    final t0 = ts[7];
    final fields = await env.trackers.fields(t0.id);

    Future<int> time(String label, Future<Object?> Function() f) async {
      await f(); // warm up
      final sw = Stopwatch()..start();
      await f();
      sw.stop();
      // ignore: avoid_print
      print('SPEED $label: ${sw.elapsedMilliseconds} ms');
      return sw.elapsedMilliseconds;
    }

    final ms = {
      'month calendar': await time('month calendar', () => loadMonth(env.isar, ym)),
      'recent(30)': await time('recent(30)', () => repo.recent(30)),
      'latest summary': await time('latest summary', () => loadSummary(env.isar, t0, fields, UnitSystem.metric, today)),
      'first entries page': await time('first entries page', () => repo.page(t0.id, 0)),
    };
    ms.forEach((k, v) => expect(v, lessThan(150), reason: k));
  }, timeout: const Timeout(Duration(minutes: 5)));
}
