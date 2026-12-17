import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';

import '../database/isar_service.dart';
import '../model/entry.dart';
import '../model/field.dart';
import '../model/photo.dart';
import '../model/reminder.dart';
import '../model/tracker.dart';
import '../services/settings.dart';
import '../services/snapshot_service.dart';
import '../utils/day.dart';
import 'calculated.dart';
import 'entry_repository.dart';
import 'photo_repository.dart';
import 'queries.dart';
import 'reminder_repository.dart';
import 'revisions.dart';
import 'summary.dart';
import 'tracker_repository.dart';

// ---- plumbing ----------------------------------------------------------------

final revisionsProvider = Provider<Revisions>((ref) => Revisions());

/// Locked trackers that are open in this session. `ref.read(lockGateProvider.notifier).relockAll()`
/// when the app has been in the background for 30 seconds.
final lockGateProvider = StateNotifierProvider<LockGate, Set<int>>((ref) => LockGate(ref.watch(isarProvider)));

/// True when the tracker is not locked, or is open in this session.
final trackerUnlockedProvider = Provider.family<bool, int>((ref, id) {
  ref.watch(lockGateProvider);
  ref.watch(trackerProvider(id)); // a lock switch re-evaluates
  return ref.read(lockGateProvider.notifier).canRead(id);
});

final trackerRepositoryProvider = Provider<TrackerRepository>((ref) => TrackerRepository(
      ref.watch(isarProvider),
      ref.watch(revisionsProvider),
      ref.read(lockGateProvider.notifier),
      () => ref.read(snapshotServiceProvider).schedule(),
    ));

final entryRepositoryProvider = Provider<EntryRepository>((ref) => EntryRepository(
      ref.watch(isarProvider),
      ref.watch(revisionsProvider),
      ref.read(lockGateProvider.notifier),
      () => ref.read(snapshotServiceProvider).schedule(),
    ));

final photoRepositoryProvider =
    Provider<PhotoRepository>((ref) => PhotoRepository(ref.watch(isarProvider), ref.read(lockGateProvider.notifier)));

final reminderRepositoryProvider = Provider<ReminderRepository>((ref) => ReminderRepository(
      ref.watch(isarProvider),
      ref.watch(revisionsProvider),
      () => ref.read(snapshotServiceProvider).schedule(),
    ));

Stream<void> _merge(List<Stream<void>> sources) {
  late StreamController<void> c;
  final subs = <StreamSubscription<void>>[];
  c = StreamController<void>(
    onListen: () {
      for (final s in sources) {
        subs.add(s.listen((_) => c.add(null), onError: c.addError));
      }
    },
    onCancel: () async {
      for (final s in subs) {
        await s.cancel();
      }
    },
  );
  return c.stream;
}

/// Runs [load] now and again on every trigger. Overlapping triggers are
/// handled one after another.
Stream<T> _live<T>(Stream<void> trigger, Future<T> Function() load) => trigger.asyncMap((_) => load());

Stream<void> _trackerRows(Isar i) => i.trackers.watchLazy(fireImmediately: true);
Stream<void> _entriesOf(Isar i, int id) => i.entrys.filter().trackerIdEqualTo(id).watchLazy(fireImmediately: true);
Stream<void> _fieldsOf(Isar i, int id) => i.fields.filter().trackerIdEqualTo(id).watchLazy(fireImmediately: true);

// ---- trackers and fields -------------------------------------------------------

/// Active trackers in Trackers-tab order.
final trackersProvider = StreamProvider<List<Tracker>>((ref) {
  final i = ref.watch(isarProvider);
  return _live(_trackerRows(i), ref.read(trackerRepositoryProvider).active);
});

final archivedTrackersProvider = StreamProvider<List<Tracker>>((ref) {
  final i = ref.watch(isarProvider);
  return _live(_trackerRows(i), ref.read(trackerRepositoryProvider).archived);
});

final trackerProvider = StreamProvider.family<Tracker?, int>((ref, id) {
  final i = ref.watch(isarProvider);
  return i.trackers.watchObject(id, fireImmediately: true);
});

/// Active fields in form order.
final fieldsProvider = StreamProvider.family<List<Field>, int>((ref, id) {
  final i = ref.watch(isarProvider);
  return _live(_fieldsOf(i, id), () => ref.read(trackerRepositoryProvider).fields(id));
});

/// Active and archived fields (Edit form shows archived ones to restore).
final allFieldsProvider = StreamProvider.family<List<Field>, int>((ref, id) {
  final i = ref.watch(isarProvider);
  return _live(_fieldsOf(i, id), () => ref.read(trackerRepositoryProvider).fields(id, includeArchived: true));
});

// ---- one tracker -----------------------------------------------------------------

final trackerSummaryProvider = StreamProvider.family<TrackerSummary, int>((ref, id) {
  final i = ref.watch(isarProvider);
  final sys = ref.watch(unitSystemProvider);
  final unlocked = ref.watch(trackerUnlockedProvider(id));
  return _live(_merge([_entriesOf(i, id), _fieldsOf(i, id), _trackerRows(i)]), () async {
    final t = await i.trackers.get(id);
    if (t == null) throw StateError('No tracker $id');
    if (!unlocked) return TrackerSummary.locked(id, t.kind);
    final fields = await ref.read(trackerRepositoryProvider).fields(id);
    return loadSummary(i, t, fields, sys, dayOf(DateTime.now()));
  });
});

final latestEntryProvider = StreamProvider.family<Entry?, int>((ref, id) {
  ref.watch(trackerUnlockedProvider(id));
  return ref.read(entryRepositoryProvider).watchLatest(id);
});

/// Newest first, 50 a page. Key: (trackerId, page from 0).
final entriesPageProvider = StreamProvider.family<List<Entry>, (int, int)>((ref, key) {
  ref.watch(trackerUnlockedProvider(key.$1));
  final repo = ref.read(entryRepositoryProvider);
  return _live(repo.changes(key.$1), () => repo.page(key.$1, key.$2));
});

/// Oldest first. Key: (trackerId, fromDay, toDay).
final entriesInRangeProvider = StreamProvider.family<List<Entry>, (int, int, int)>((ref, key) {
  ref.watch(trackerUnlockedProvider(key.$1));
  final repo = ref.read(entryRepositoryProvider);
  return _live(repo.changes(key.$1), () => repo.inRange(key.$1, key.$2, key.$3));
});

final photosForEntryProvider = StreamProvider.family<List<Photo>, int>((ref, entryId) {
  final repo = ref.read(photoRepositoryProvider);
  ref.watch(lockGateProvider);
  return _live(repo.watchEntry(entryId), () => repo.forEntry(entryId));
});

/// entryId -> photo count over every readable tracker, for list rows (calendar, search).
final photoCountsProvider = StreamProvider<Map<int, int>>((ref) {
  ref.watch(lockGateProvider);
  final repo = ref.read(photoRepositoryProvider);
  return _live(ref.read(isarProvider).photos.watchLazy(fireImmediately: true), repo.countsByEntry);
});

final photosForTrackerProvider = StreamProvider.family<List<Photo>, int>((ref, id) {
  ref.watch(trackerUnlockedProvider(id));
  final repo = ref.read(photoRepositoryProvider);
  // Fires on photo writes, and when an entry with photos changes date.
  return _live(ref.read(isarProvider).photos.filter().trackerIdEqualTo(id).watchLazy(fireImmediately: true), () => repo.forTracker(id));
});

final remindersProvider = StreamProvider.family<List<Reminder>, int>((ref, id) {
  final repo = ref.read(reminderRepositoryProvider);
  return _live(repo.watchTracker(id), () => repo.forTracker(id));
});

// ---- calculated fields ---------------------------------------------------------------

/// One cache per Revisions instance (tests open many databases).
final _calcCache = Expando<Map<int, ({int rev, int day, CalculatedColumns value})>>();

/// fieldNo -> one cell per entry, aligned with `entryIds` (timestamp order).
/// Cached by the tracker's revision, and by day when a formula uses today.
/// Empty for a locked tracker that is not open.
final calculatedProvider = StreamProvider.family<CalculatedColumns, int>((ref, id) {
  final i = ref.watch(isarProvider);
  final unlocked = ref.watch(trackerUnlockedProvider(id));
  final revisions = ref.watch(revisionsProvider);
  return _live(_merge([_entriesOf(i, id), _fieldsOf(i, id)]), () async {
    if (!unlocked) return CalculatedColumns.empty;
    final today = dayOf(DateTime.now());
    final cache = _calcCache[revisions] ??= {};
    final rev = revisions.of(id);
    final hit = cache[id];
    if (hit != null && hit.rev == rev && (!hit.value.usesToday || hit.day == today)) {
      return hit.value;
    }
    final t = await i.trackers.get(id);
    final fields = await ref.read(trackerRepositoryProvider).fields(id, includeArchived: true);
    final entries = await ref.read(entryRepositoryProvider).all(id);
    final value = await calculateColumns(fields, entries, t?.dateAlias);
    cache[id] = (rev: rev, day: today, value: value);
    return value;
  });
});

/// Over 2,000 entries the evaluation goes to a worker isolate.
Future<CalculatedColumns> calculateColumns(List<Field> fields, List<Entry> entries, String? dateAlias) {
  final now = DateTime.now();
  if (Heavy.enabled && entries.length > 2000) {
    return Future.sync(() => _evalOnIsolate(fields, entries, now, dateAlias));
  }
  return Future.value(evaluateCalculated(fields, entries, now, dateAlias: dateAlias));
}

Future<CalculatedColumns> _evalOnIsolate(List<Field> f, List<Entry> e, DateTime now, String? da) =>
    Heavy.compute(() => evaluateCalculated(f, e, now, dateAlias: da));

// ---- across trackers (never archived, never locked) -------------------------------------

Stream<void> _everything(Isar i) =>
    _merge([i.entrys.watchLazy(fireImmediately: true), i.trackers.watchLazy(), i.fields.watchLazy()]);

final recentEntriesProvider = StreamProvider.family<List<Entry>, int>((ref, limit) {
  final i = ref.watch(isarProvider);
  final repo = ref.read(entryRepositoryProvider);
  return _live(_everything(i), () => repo.recent(limit));
});

/// Predictions, expiry dates, countdowns and anniversaries, soonest first.
final dueSoonProvider = StreamProvider<List<DueItem>>((ref) {
  final i = ref.watch(isarProvider);
  return _live(_everything(i), () => loadDue(i, dayOf(DateTime.now())));
});

/// Key: yyyymm.
final monthProvider = StreamProvider.family<MonthData, int>((ref, yyyymm) {
  final i = ref.watch(isarProvider);
  return _live(_everything(i), () => loadMonth(i, yyyymm));
});

/// Key: yyyymmdd.
final dayEntriesProvider = StreamProvider.family<List<Entry>, int>((ref, day) {
  final i = ref.watch(isarProvider);
  final repo = ref.read(entryRepositoryProvider);
  return _live(_everything(i), () => repo.onDay(day));
});

final insightsProvider = StreamProvider.family<Insights, InsightsRange>((ref, range) {
  final i = ref.watch(isarProvider);
  final sys = ref.watch(unitSystemProvider).index;
  return _live(_everything(i), () => insightsOnWorker(i, range.days, dayOf(DateTime.now()), sys));
});

/// Entry notes that contain the text. 50 at most, active unlocked trackers.
final searchNotesProvider = FutureProvider.autoDispose.family<List<Entry>, String>((ref, q) {
  return ref.read(entryRepositoryProvider).searchNotes(q);
});

Future<Insights> insightsOnWorker(Isar isar, int days, int today, int sys) =>
    Heavy.run(isar, (h) => computeInsights(h, days, today, sys));
