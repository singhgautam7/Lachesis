import 'package:isar_community/isar.dart';

import '../model/entry.dart';
import '../model/enums.dart';
import '../model/field.dart';
import '../model/photo.dart';
import '../model/reminder.dart';
import '../model/tracker.dart';
import '../utils/day.dart';
import 'photo_repository.dart';
import 'queries.dart';
import 'revisions.dart';

/// One entry per day is on and [existingEntryId] already has this day.
class DayTakenException implements Exception {
  DayTakenException(this.day, this.existingEntryId);
  final int day, existingEntryId;
  @override
  String toString() => 'This day already has an entry. Edit it instead.';
}

/// A deleted entry, kept so Undo can put it back. Files go in [EntryRepository.purge].
class DeletedEntry {
  DeletedEntry(this.entry, this.photos, this.reminders);
  final Entry entry;
  final List<Photo> photos;
  final List<Reminder> reminders;
}

/// A tap from the native inbox.
class InboxTap {
  const InboxTap({required this.id, required this.trackerId, required this.amount, required this.timeMs, required this.day});
  final String id;
  final int trackerId, amount, timeMs, day;
}

class EntryRepository {
  EntryRepository(this.isar, this.revisions, this.gate, this.onWrite);
  final Isar isar;
  final Revisions revisions;
  final LockGate gate;
  final void Function() onWrite;

  /// One transaction. The revision goes up inside it, before the commit.
  Future<T> _write<T>(Iterable<int> ids, Future<T> Function() body) async {
    final r = await isar.writeTxn(() async {
      final v = await body();
      for (final id in ids) {
        revisions.bump(id);
      }
      return v;
    });
    onWrite();
    return r;
  }

  // ---- reads (a locked tracker gives nothing unless open) ---------------

  Future<Entry?> get(int id) async {
    final e = await isar.entrys.get(id);
    return e != null && gate.canRead(e.trackerId) ? e : null;
  }

  Future<Entry?> latest(int trackerId) async {
    if (!gate.canRead(trackerId)) return null;
    return isar.entrys.filter().trackerIdEqualTo(trackerId).sortByTimestampDesc().findFirst();
  }

  /// Fires when entries of the tracker change.
  Stream<void> changes(int trackerId) =>
      isar.entrys.filter().trackerIdEqualTo(trackerId).watchLazy(fireImmediately: true);

  Stream<Entry?> watchLatest(int trackerId) => changes(trackerId).asyncMap((_) => latest(trackerId));

  static const pageSize = 50;

  /// Newest first, 50 a page. [page] starts at 0.
  Future<List<Entry>> page(int trackerId, int page) async {
    if (!gate.canRead(trackerId)) return const [];
    return isar.entrys
        .filter()
        .trackerIdEqualTo(trackerId)
        .sortByTimestampDesc()
        .offset(page * pageSize)
        .limit(pageSize)
        .findAll();
  }

  /// Oldest first, by local day.
  Future<List<Entry>> inRange(int trackerId, int fromDay, int toDay) async {
    if (!gate.canRead(trackerId)) return const [];
    return isar.entrys
        .filter()
        .trackerIdEqualTo(trackerId)
        .dayBetween(fromDay, toDay)
        .sortByTimestamp()
        .findAll();
  }

  /// Every entry, oldest first (charts, formulas, export).
  Future<List<Entry>> all(int trackerId) async {
    if (!gate.canRead(trackerId)) return const [];
    // Over 2,000 entries, building the objects goes to a worker isolate.
    return await count(trackerId) > 2000 ? Heavy.run(isar, _loader(trackerId)) : _loader(trackerId)(isar);
  }

  /// Static, so the closure carries only the id to the worker. The index is already in timestamp order.
  static Future<List<Entry>> Function(Isar) _loader(int trackerId) =>
      (i) => i.entrys.where().trackerIdEqualToAnyTimestamp(trackerId).findAll();

  /// Every entry on the phone, locked trackers included: a number, never a value.
  Future<int> total() => isar.entrys.count();

  Future<int> count(int trackerId) async =>
      gate.canRead(trackerId) ? isar.entrys.where().trackerIdEqualToAnyTimestamp(trackerId).count() : 0;

  Future<bool> dayTaken(int trackerId, int day, {int? exceptEntryId}) async {
    final list = await isar.entrys.filter().trackerIdEqualTo(trackerId).dayEqualTo(day).findAll();
    return list.any((e) => e.id != exceptEntryId);
  }

  /// Entry of the tracker on [day] (one-entry-per-day trackers), if readable.
  Future<Entry?> onDayOf(int trackerId, int day) async {
    if (!gate.canRead(trackerId)) return null;
    return isar.entrys.filter().trackerIdEqualTo(trackerId).dayEqualTo(day).findFirst();
  }

  /// Nearest earlier value of [fieldNo], for the soft warning and "fill from last".
  Future<EntryValue?> previousValue(int trackerId, int fieldNo, {required DateTime before, int? exceptEntryId}) async {
    if (!gate.canRead(trackerId)) return null;
    var offset = 0;
    while (true) {
      final chunk = await isar.entrys
          .filter()
          .trackerIdEqualTo(trackerId)
          .timestampLessThan(before)
          .sortByTimestampDesc()
          .offset(offset)
          .limit(50)
          .findAll();
      for (final e in chunk) {
        if (e.id == exceptEntryId) continue;
        final v = e.value(fieldNo);
        if (v != null && !v.isEmpty) return v;
      }
      if (chunk.length < 50) return null;
      offset += 50;
    }
  }

  /// Ids of trackers cross-tracker queries may read: active and not locked.
  Future<List<int>> openTrackerIds() async {
    final ts = await isar.trackers.filter().archivedAtIsNull().isLockedEqualTo(false).findAll();
    return [for (final t in ts) t.id];
  }

  /// Newest first across active, unlocked trackers. Counter taps are left out.
  Future<List<Entry>> recent(int limit) async {
    final ids = await openTrackerIds();
    if (ids.isEmpty) return const [];
    return isar.entrys
        .filter()
        .anyOf(ids, (q, id) => q.trackerIdEqualTo(id))
        .and()
        .amountIsNull()
        .sortByTimestampDesc()
        .limit(limit)
        .findAll();
  }

  /// Entries of one local day across active, unlocked trackers.
  Future<List<Entry>> onDay(int day) async {
    final ids = await openTrackerIds();
    if (ids.isEmpty) return const [];
    return isar.entrys
        .where()
        .dayEqualTo(day)
        .filter()
        .anyOf(ids, (q, id) => q.trackerIdEqualTo(id))
        .sortByTimestamp()
        .findAll();
  }

  /// Notes that contain [query], 50 at most, from active unlocked trackers.
  Future<List<Entry>> searchNotes(String query) async {
    final q = query.trim();
    if (q.isEmpty) return const [];
    final ids = await openTrackerIds();
    if (ids.isEmpty) return const [];
    return isar.entrys
        .filter()
        .noteContains(q, caseSensitive: false)
        .and()
        .anyOf(ids, (q, id) => q.trackerIdEqualTo(id))
        .sortByTimestampDesc()
        .limit(50)
        .findAll();
  }

  /// Sum of counter amounts per day.
  Future<Map<int, int>> counterTotals(int trackerId, int fromDay, int toDay) async {
    final out = <int, int>{};
    for (final e in await inRange(trackerId, fromDay, toDay)) {
      if (e.amount != null && !e.isNote) out[e.day] = (out[e.day] ?? 0) + e.amount!;
    }
    return out;
  }

  Future<int> counterToday(int trackerId, {int? today}) async =>
      (await counterTotals(trackerId, today ?? dayOf(DateTime.now()), today ?? dayOf(DateTime.now())))
          .values
          .fold<int>(0, (a, b) => a + b);

  // ---- writes ----------------------------------------------------------

  /// New entry, or an edit when [entryId] is set. The day is the local day of
  /// [timestamp]. Values of calculated fields are never stored, and values of
  /// archived fields stay as they were. [newPhotos] were staged by the photo
  /// service and get their rows here, in the same transaction.
  Future<Entry> save({
    required int trackerId,
    int? entryId,
    required DateTime timestamp,
    List<EntryValue> values = const [],
    String? note,
    int? amount,
    bool isNote = false,
    List<StagedPhoto> newPhotos = const [],
    List<int> removePhotoIds = const [],
    bool isSample = false,
  }) async {
    late Entry saved;
    List<Photo> removed = const [];
    await _write([trackerId], () async {
      final t = (await isar.trackers.get(trackerId))!;
      final local = timestamp.toLocal();
      final day = dayOf(local);
      if (t.kind != TrackerKind.counter && !isNote && t.config.oneEntryPerDay) {
        final clash = (await isar.entrys.filter().trackerIdEqualTo(trackerId).dayEqualTo(day).findAll())
            .where((e) => e.id != entryId && !e.isNote)
            .firstOrNull;
        if (clash != null) throw DayTakenException(day, clash.id);
      }
      final fields = await isar.fields.filter().trackerIdEqualTo(trackerId).findAll();
      final byNo = {for (final f in fields) f.fieldNo: f};
      final kept = [
        for (final v in values)
          if (!v.isEmpty && byNo[v.fieldNo]?.type != FieldType.calculated && byNo[v.fieldNo]?.type != FieldType.photo)
            v,
      ];
      final old = entryId == null ? null : await isar.entrys.get(entryId);
      if (old != null) {
        // Values of archived fields stay as they were.
        for (final v in old.values) {
          if (byNo[v.fieldNo]?.archivedAt != null && !kept.any((k) => k.fieldNo == v.fieldNo)) kept.add(v);
        }
      }
      final moved = old != null && old.timestamp != local;
      final e = old ?? Entry()
        ..trackerId = trackerId
        ..createdAt = DateTime.now()
        ..isSample = isSample;
      e
        ..timestamp = local
        ..day = day
        ..values = kept
        ..amount = amount
        ..isNote = isNote
        ..note = (note == null || note.trim().isEmpty) ? null : note.trim()
        ..schemaVersion = t.schemaVersion
        ..updatedAt = DateTime.now();
      await isar.entrys.put(e);
      if (removePhotoIds.isNotEmpty) {
        removed = [for (final p in await isar.photos.getAll(removePhotoIds)) ?p];
        await isar.photos.deleteAll([for (final p in removed) p.id]);
      }
      if (moved) {
        // Photos are ordered by their entry's date. Writing them again wakes their listeners.
        await isar.photos.putAll(await isar.photos.filter().entryIdEqualTo(e.id).findAll());
      }
      if (newPhotos.isNotEmpty) {
        await isar.photos.putAll([for (final s in newPhotos) s.toPhoto(e.id)..isSample = s.isSample || e.isSample]);
      }
      saved = e;
    });
    if (removed.isNotEmpty) await PhotoRepository.deleteFiles(removed);
    return saved;
  }

  /// Counter: one tap of [amount] (the tracker's step when null) now, or at [at].
  Future<Entry> addAmount(int trackerId, {int? amount, DateTime? at, bool isSample = false}) async {
    final t = await isar.trackers.get(trackerId);
    final n = amount ?? t?.config.step ?? 1;
    assert(n > 0, 'A counter tap is positive; undo removes a tap');
    return save(trackerId: trackerId, timestamp: at ?? DateTime.now(), amount: n, isSample: isSample);
  }

  /// "-1": removes today's newest tap and hands it back for Undo. Null when
  /// there is none, so the day can never go below zero.
  Future<DeletedEntry?> undoLastTapToday(int trackerId, {int? today}) async {
    final d = today ?? dayOf(DateTime.now());
    final e = await isar.entrys
        .filter()
        .trackerIdEqualTo(trackerId)
        .dayEqualTo(d)
        .and()
        .amountIsNotNull()
        .sortByTimestampDesc()
        .findFirst();
    return e == null ? null : delete(e.id);
  }

  /// A countdown has one entry that holds the checklist and photos. Created on first use.
  Future<Entry> countdownEntry(int trackerId) async {
    final e = await isar.entrys.filter().trackerIdEqualTo(trackerId).sortByTimestamp().findFirst();
    return e ?? save(trackerId: trackerId, timestamp: DateTime.now());
  }

  /// Abstinence: a slip resets the streak.
  Future<Entry> addSlip(int trackerId, {DateTime? at, String? note}) =>
      save(trackerId: trackerId, timestamp: at ?? DateTime.now(), note: note);

  /// Abstinence: a note that is not a mark.
  Future<Entry> addNote(int trackerId, String note, {DateTime? at}) =>
      save(trackerId: trackerId, timestamp: at ?? DateTime.now(), note: note, isNote: true);

  /// Days with a slip (abstinence), ascending.
  Future<List<int>> slipDays(int trackerId) async {
    if (!gate.canRead(trackerId)) return const [];
    final es = await isar.entrys.filter().trackerIdEqualTo(trackerId).isNoteEqualTo(false).findAll();
    return ({for (final e in es) e.day}.toList()..sort());
  }

  /// Writes native inbox taps in one transaction. A tap whose tracker and
  /// timestamp (ms) already exist is skipped, so reading the inbox twice is safe.
  /// Returns how many were written.
  Future<int> addInboxTaps(List<InboxTap> taps) async {
    if (taps.isEmpty) return 0;
    var added = 0;
    final touched = <int>{};
    await _write(touched, () async {
      for (final tap in taps) {
        final t = await isar.trackers.get(tap.trackerId);
        if (t == null || tap.amount <= 0) continue;
        final ts = DateTime.fromMillisecondsSinceEpoch(tap.timeMs);
        final dup = await isar.entrys.filter().trackerIdEqualTo(tap.trackerId).timestampEqualTo(ts).count();
        if (dup > 0) continue;
        await isar.entrys.put(Entry()
          ..trackerId = tap.trackerId
          ..timestamp = ts
          ..day = tap.day
          ..amount = tap.amount
          ..schemaVersion = t.schemaVersion);
        touched.add(tap.trackerId);
        added++;
      }
    });
    return added;
  }

  /// Many ready-made entries in one transaction (sample data). [photos] is keyed
  /// by the index in [entries]. No day or one-per-day checks: the caller built them.
  Future<void> importBatch(int trackerId, List<Entry> entries, {Map<int, List<StagedPhoto>> photos = const {}}) =>
      _write([trackerId], () async {
        await isar.entrys.putAll(entries);
        final rows = <Photo>[];
        for (final e in photos.entries) {
          for (final s in e.value) {
            rows.add(s.toPhoto(entries[e.key].id)..isSample = s.isSample);
          }
        }
        await isar.photos.putAll(rows);
      });

  // ---- delete with undo -----------------------------------------------

  Future<DeletedEntry> delete(int entryId) async {
    late DeletedEntry snap;
    final ids = <int>{};
    await _write(ids, () async {
      final e = (await isar.entrys.get(entryId))!;
      ids.add(e.trackerId);
      final photos = await isar.photos.filter().entryIdEqualTo(entryId).findAll();
      final reminders = await isar.reminders.filter().entryIdEqualTo(entryId).findAll();
      snap = DeletedEntry(e, photos, reminders);
      await isar.reminders.deleteAll([for (final r in reminders) r.id]);
      await isar.photos.deleteAll([for (final p in photos) p.id]);
      await isar.entrys.delete(entryId);
    });
    return snap;
  }

  Future<void> restore(DeletedEntry s) => _write([s.entry.trackerId], () async {
        await isar.entrys.put(s.entry);
        await isar.photos.putAll(s.photos);
        await isar.reminders.putAll(s.reminders);
      });

  /// After the undo window: remove the photo files.
  Future<void> purge(DeletedEntry s) async {
    if (await isar.entrys.get(s.entry.id) != null) return;
    await PhotoRepository.deleteFiles(s.photos);
  }
}
