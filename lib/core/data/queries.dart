import 'dart:isolate';

import 'package:isar_community/isar.dart';

import '../database/isar_service.dart';
import '../domain/anniversaries.dart';
import '../domain/insights_math.dart';
import '../domain/prediction.dart';
import '../domain/streaks.dart';
import '../model/entry.dart';
import '../model/enums.dart';
import '../model/field.dart';
import '../model/tracker.dart';
import '../units/units.dart';
import '../utils/day.dart';
import '../utils/formatters.dart';
import 'summary.dart';

/// Runs [job] on a helper isolate with its own Isar on the same directory.
/// Tests turn it off; so does any database that is not the app's default one.
abstract final class Heavy {
  static bool enabled = true;

  /// Runs a pure computation on a worker isolate. [f] must capture only sendable values.
  static Future<T> compute<T>(T Function() f) async {
    if (!enabled) return f();
    try {
      return await Isolate.run(f);
    } catch (_) {
      return f();
    }
  }

  /// [job] must capture only values that can cross isolates.
  static Future<T> run<T>(Isar isar, Future<T> Function(Isar isar) job) async {
    final dir = isar.directory;
    if (!enabled || dir == null || isar.name != Isar.defaultName) return job(isar);
    try {
      return await Isolate.run(() async {
        final h = await Isar.open(kIsarSchemas, directory: dir, inspector: false);
        try {
          return await job(h);
        } finally {
          await h.close();
        }
      });
    } catch (_) {
      return job(isar);
    }
  }
}

/// Limit streaks count from the day the tracker existed, or its first back-filled tap.
int counterFirstDay(Tracker t, Map<int, int> totals) {
  final c = dayOf(t.createdAt);
  if (totals.isEmpty) return c;
  final e = totals.keys.reduce((a, b) => a < b ? a : b);
  return e < c ? e : c;
}

const _numericTypes = {FieldType.number, FieldType.duration, FieldType.slider, FieldType.rating, FieldType.counter};

Field? primaryFieldOf(Tracker t, List<Field> fields) {
  final active = fields.where((f) => f.archivedAt == null).toList();
  final p = t.config.primary;
  for (final f in active) {
    if (f.fieldNo == p) return f;
  }
  for (final f in active) {
    if (_numericTypes.contains(f.type)) return f;
  }
  return null;
}

int? epochToDay(double? ms) =>
    ms == null || !ms.isFinite ? null : dayOf(DateTime.fromMillisecondsSinceEpoch(ms.round()));

/// Value and unit shown apart on a card.
(String, String?) valueParts(Field f, EntryValue v, UnitSystem sys) {
  final x = v.num;
  switch (f.type) {
    case FieldType.number || FieldType.slider || FieldType.counter:
      if (x == null) return ('–', null);
      return (formatNumber(toShown(f, x, sys), decimals: f.config.decimals), shownUnit(f, sys));
    case FieldType.calculated:
      return x == null ? ('–', null) : (formatNumber(x, decimals: f.config.decimals), f.unit);
    default:
      return (formatFieldValue(f, v, sys), null);
  }
}

String _itemTitle(Entry e, List<Field> fields) {
  for (final role in [FieldRole.title]) {
    for (final f in fields) {
      if (f.role == role) {
        final t = e.value(f.fieldNo)?.text;
        if (t != null && t.isNotEmpty) return t;
      }
    }
  }
  for (final f in fields) {
    if (f.type == FieldType.text) {
      final t = e.value(f.fieldNo)?.text;
      if (t != null && t.isNotEmpty) return t;
    }
  }
  return e.note == null || e.note!.isEmpty ? 'Untitled' : e.note!;
}

Field? _roleField(List<Field> fields, FieldRole r) {
  for (final f in fields) {
    if (f.role == r && f.archivedAt == null) return f;
  }
  return null;
}

/// Expiry items with a date, soonest first.
Future<List<ExpiryItem>> loadExpiryItems(Isar isar, Tracker t, List<Field> fields, int today) async {
  final ef = _roleField(fields, FieldRole.expiry);
  if (ef == null) return const [];
  final es = await isar.entrys.filter().trackerIdEqualTo(t.id).findAll();
  final out = <ExpiryItem>[];
  for (final e in es) {
    final day = epochToDay(e.value(ef.fieldNo)?.num);
    if (day == null) continue;
    out.add(ExpiryItem(entryId: e.id, title: _itemTitle(e, fields), day: day, daysLeft: daysBetweenDays(today, day)));
  }
  out.sort((a, b) => a.day.compareTo(b.day));
  return out;
}

Future<TrackerSummary> loadSummary(Isar isar, Tracker t, List<Field> fields, UnitSystem sys, int today) async {
  final id = t.id;
  final base = isar.entrys.filter().trackerIdEqualTo(id);
  final total = await base.count();
  final cfg = t.config;
  final newest = await isar.entrys.filter().trackerIdEqualTo(id).isNoteEqualTo(false).sortByTimestampDesc().findFirst();
  final lastDay = newest?.day;

  switch (t.kind) {
    case TrackerKind.log:
      final pf = primaryFieldOf(t, fields);
      if (pf == null) return TrackerSummary(trackerId: id, kind: t.kind, entryCount: total, lastDay: lastDay);
      final numeric = _numericTypes.contains(pf.type);
      final withValue = <Entry>[];
      // The field can be empty for a long stretch: keep going back until there is a value and one to compare with.
      for (var offset = 0; withValue.length < 2; offset += 60) {
        final chunk = await isar.entrys.filter().trackerIdEqualTo(id).sortByTimestampDesc().offset(offset).limit(60).findAll();
        withValue.addAll([for (final e in chunk) if (e.value(pf.fieldNo)?.isEmpty == false) e]);
        if (chunk.length < 60) break;
      }
      if (withValue.isEmpty) {
        return TrackerSummary(trackerId: id, kind: t.kind, label: pf.label, entryCount: total, lastDay: lastDay);
      }
      final (big, unit) = valueParts(pf, withValue.first.value(pf.fieldNo)!, sys);
      // For the reminder notification: the newest value, as you are about to add the next one.
      final lastOn = formatDay(withValue.first.day, year: false);
      final lastText = 'last $big${unit == null ? '' : ' $unit'} on $lastOn';
      String? change;
      if (withValue.length > 1 && numeric && pf.type != FieldType.rating) {
        final cur = withValue[0], prev = withValue[1];
        final d = toShown(pf, cur.value(pf.fieldNo)!.num!, sys) - toShown(pf, prev.value(pf.fieldNo)!.num!, sys);
        change = '${formatDelta(pf, d)} since ${formatDay(prev.day, year: false)}';
      }
      final spark = numeric
          ? [for (final e in withValue.take(30).toList().reversed) toShown(pf, e.value(pf.fieldNo)!.num!, sys)]
          : const <double>[];
      return TrackerSummary(
        trackerId: id,
        kind: t.kind,
        bigValue: big,
        unit: unit,
        label: pf.label,
        subText: change ?? 'Last on $lastOn',
        change: change,
        lastText: lastText,
        lastDay: withValue.first.day,
        spark: spark,
        entryCount: total,
      );
    case TrackerKind.momentLog:
      final days = [for (final e in await isar.entrys.filter().trackerIdEqualTo(id).sortByTimestampDesc().limit(120).findAll()) e.day];
      final stats = cfg.predict ? predictNext(days) : null;
      final last = days.isEmpty ? null : days.reduce((a, b) => a > b ? a : b);
      return TrackerSummary(
        trackerId: id,
        kind: t.kind,
        bigValue: last == null ? null : '${daysBetweenDays(last, today)}',
        unit: last != null && daysBetweenDays(last, today) == 1 ? 'day' : 'days',
        subText: last == null ? null : 'Last on ${formatDay(last, year: false)}',
        lastDay: last,
        predictedNextDay: stats?.nextDay,
        gap: stats?.median.round(),
        entryCount: total,
      );
    case TrackerKind.milestone:
      final start = cfg.startDay;
      final next = start == null ? const <AnniversaryItem>[] : nextAnniversaries(start, cfg.anniversaries, today, count: 1);
      return TrackerSummary(
        trackerId: id,
        kind: t.kind,
        bigValue: start == null ? null : formatNumber(daysBetweenDays(start, today).toDouble(), decimals: 0),
        unit: start != null && daysBetweenDays(start, today) == 1 ? 'day' : 'days',
        subText: next.isEmpty ? null : 'Next: ${next.first.label}, ${formatDay(next.first.day)}',
        lastDay: lastDay,
        entryCount: total,
      );
    case TrackerKind.counter:
      final from = addDays(today, -6);
      final es = await isar.entrys.filter().trackerIdEqualTo(id).dayBetween(from, today).findAll();
      final totals = <int, int>{};
      for (final e in es) {
        if (e.amount != null) totals[e.day] = (totals[e.day] ?? 0) + e.amount!;
      }
      final count = totals[today] ?? 0;
      return TrackerSummary(
        trackerId: id,
        kind: t.kind,
        bigValue: '$count',
        unit: cfg.unit,
        count: count,
        target: cfg.target,
        targetIs: cfg.target == null ? null : cfg.targetIs,
        subText: cfg.target == null ? null : '${cfg.targetIs == TargetIs.goal ? 'Goal' : 'Limit'} ${cfg.target}',
        lastDay: lastDay,
        spark: [for (var i = 6; i >= 0; i--) (totals[addDays(today, -i)] ?? 0).toDouble()],
        entryCount: total,
      );
    case TrackerKind.abstinence:
      final start = cfg.startDay ?? dayOf(t.createdAt);
      final slips = [for (final e in await isar.entrys.filter().trackerIdEqualTo(id).isNoteEqualTo(false).findAll()) e.day];
      final s = abstinence(startDay: start, slipDays: slips, today: today);
      return TrackerSummary(
        trackerId: id,
        kind: t.kind,
        bigValue: '${s.current}',
        unit: s.current == 1 ? 'day' : 'days',
        subText: 'Best ${countText(s.best, 'day')}',
        lastDay: s.lastSlipDay,
        entryCount: total,
      );
    case TrackerKind.countdown:
      final target = cfg.targetDay;
      final left = target == null ? null : daysBetweenDays(today, target);
      return TrackerSummary(
        trackerId: id,
        kind: t.kind,
        bigValue: left == null ? null : '${left.abs()}',
        unit: left == null ? null : '${left.abs() == 1 ? 'day' : 'days'} ${left >= 0 ? 'to go' : 'since'}',
        subText: target == null ? null : formatDay(target),
        entryCount: total,
      );
    case TrackerKind.collection:
      return TrackerSummary(trackerId: id, kind: t.kind, bigValue: '$total', unit: total == 1 ? 'item' : 'items', lastDay: lastDay, entryCount: total);
    case TrackerKind.expiry:
      final items = await loadExpiryItems(isar, t, fields, today);
      final upcoming = items.where((i) => i.daysLeft >= 0).toList();
      final next = upcoming.isNotEmpty ? upcoming.first : (items.isEmpty ? null : items.last);
      final soon = items.where((i) => i.daysLeft >= 0 && i.daysLeft <= cfg.soonDays).length;
      return TrackerSummary(
        trackerId: id,
        kind: t.kind,
        bigValue: '$total',
        unit: total == 1 ? 'item' : 'items',
        subText: next == null ? null : '${next.title} ${formatDaysSpan(next.daysLeft)}',
        count: soon,
        nextExpiry: next,
        lastDay: lastDay,
        entryCount: total,
      );
  }
}

// ---- cross-tracker, open trackers only -------------------------------------

Future<List<Tracker>> openTrackers(Isar isar) =>
    isar.trackers.filter().archivedAtIsNull().isLockedEqualTo(false).sortBySortOrder().findAll();

/// Predictions, expiry dates, countdowns and anniversaries, sorted by day.
/// Archived and locked trackers are left out.
Future<List<DueItem>> loadDue(Isar isar, int today, {int horizonDays = 120}) async {
  final out = <DueItem>[];
  final limit = addDays(today, horizonDays);
  for (final t in await openTrackers(isar)) {
    final cfg = t.config;
    switch (t.kind) {
      case TrackerKind.momentLog:
        if (!cfg.predict) break;
        final days = [for (final e in await isar.entrys.filter().trackerIdEqualTo(t.id).sortByTimestampDesc().limit(120).findAll()) e.day];
        final s = predictNext(days);
        if (s != null) {
          out.add(DueItem(trackerId: t.id, trackerName: t.name, kind: DueKind.prediction, from: s.lastDay, day: s.nextDay, label: 'Next ${t.name.toLowerCase()}'));
        }
      case TrackerKind.expiry:
        final fields = await isar.fields.filter().trackerIdEqualTo(t.id).findAll();
        final soon = addDays(today, cfg.soonDays);
        for (final i in await loadExpiryItems(isar, t, fields, today)) {
          if (i.day <= soon) {
            out.add(DueItem(trackerId: t.id, trackerName: t.name, kind: DueKind.expiry, from: addDays(i.day, -cfg.soonDays), day: i.day, label: '${i.title} ${i.day < today ? 'expired' : 'expires'}', entryId: i.entryId));
          }
        }
      case TrackerKind.countdown:
        final d = cfg.targetDay;
        if (d != null && d >= today) {
          out.add(DueItem(trackerId: t.id, trackerName: t.name, kind: DueKind.countdown, from: dayOf(t.createdAt), day: d, label: t.name));
        }
        if (d != null && d < today && cfg.keepAsMilestone) {
          _addAnniversary(out, t, d, today, limit);
        }
      case TrackerKind.milestone:
        final s = cfg.startDay;
        if (s != null) _addAnniversary(out, t, s, today, limit);
      default:
        break;
    }
  }
  out.sort((a, b) => a.day.compareTo(b.day));
  return out;
}

void _addAnniversary(List<DueItem> out, Tracker t, int start, int today, int limit) {
  final n = nextAnniversaries(start, t.config.anniversaries, today, count: 1);
  if (n.isNotEmpty && n.first.day <= limit) {
    final yearBefore = addDays(n.first.day, -365);
    out.add(DueItem(trackerId: t.id, trackerName: t.name, kind: DueKind.anniversary, from: start > yearBefore ? start : yearBefore, day: n.first.day, label: n.first.label));
  }
}

/// [month] is yyyymm. Archived trackers are left out. A locked tracker adds its
/// day to [MonthData.lockedDays] and nothing else.
Future<MonthData> loadMonth(Isar isar, int month) async {
  final from = month * 100 + 1, to = month * 100 + 31;
  final trackers = await isar.trackers.filter().archivedAtIsNull().findAll();
  final lockedIds = {for (final t in trackers) if (t.isLocked) t.id};
  final openIds = [for (final t in trackers) if (!t.isLocked) t.id];
  final marks = <int, List<int>>{};
  if (openIds.isNotEmpty) {
    final es = await isar.entrys.filter().dayBetween(from, to).and().anyOf(openIds, (q, id) => q.trackerIdEqualTo(id)).findAll();
    for (final e in es) {
      (marks[e.day] ??= []).add(e.trackerId);
    }
  }
  final locked = <int>{};
  if (lockedIds.isNotEmpty) {
    final es = await isar.entrys.filter().dayBetween(from, to).and().anyOf(lockedIds.toList(), (q, id) => q.trackerIdEqualTo(id)).findAll();
    for (final e in es) {
      locked.add(e.day);
    }
  }
  return MonthData({
    for (final e in marks.entries) e.key: DayMark(e.value.length, e.value.toSet().toList()),
  }, locked);
}

/// Everything Insights shows. Pure Isar reads, so it can run on a helper isolate.
Future<Insights> computeInsights(Isar isar, int rangeDays, int today, int systemIndex) async {
  final sys = UnitSystem.values[systemIndex];
  final from = addDays(today, -(rangeDays - 1));
  final trackers = await openTrackers(isar);
  final perDay = <int, Set<int>>{};
  final changes = <BiggestChange>[];
  final streaks = <StreakInfo>[];
  var entryCount = 0;
  for (final t in trackers) {
    final es = await isar.entrys.filter().trackerIdEqualTo(t.id).dayBetween(from, today).sortByTimestamp().findAll();
    entryCount += es.length;
    for (final e in es) {
      if (!e.isNote) (perDay[e.day] ??= {}).add(t.id);
    }
    final fields = await isar.fields.filter().trackerIdEqualTo(t.id).findAll();
    final cfg = t.config;
    if (t.kind == TrackerKind.log) {
      final pf = primaryFieldOf(t, fields);
      if (pf != null && pf.type != FieldType.calculated) {
        final vs = [for (final e in es) if (e.value(pf.fieldNo)?.num != null) toShown(pf, e.value(pf.fieldNo)!.num!, sys)];
        if (vs.length >= 2) {
          final p = pctChange(vs.first, vs.last);
          if (p != null) {
            changes.add(BiggestChange(trackerId: t.id, trackerName: t.name, label: pf.label, from: vs.first, to: vs.last, pct: p, unit: shownUnit(pf, sys), isDuration: pf.type == FieldType.duration));
          }
        }
      }
    }
    if (t.kind == TrackerKind.counter && cfg.target != null) {
      final all = await isar.entrys.filter().trackerIdEqualTo(t.id).findAll();
      final totals = <int, int>{};
      for (final e in all) {
        if (e.amount != null) totals[e.day] = (totals[e.day] ?? 0) + e.amount!;
      }
      final r = counterStreak(totals: totals, target: cfg.target!, targetIs: cfg.targetIs, today: today, firstDay: counterFirstDay(t, totals));
      streaks.add(StreakInfo(trackerId: t.id, trackerName: t.name, kind: t.kind, current: r.current, best: r.best, unit: 'days'));
    } else if (t.kind == TrackerKind.abstinence) {
      final slips = [for (final e in await isar.entrys.filter().trackerIdEqualTo(t.id).isNoteEqualTo(false).findAll()) e.day];
      final s = abstinence(startDay: cfg.startDay ?? dayOf(t.createdAt), slipDays: slips, today: today);
      streaks.add(StreakInfo(trackerId: t.id, trackerName: t.name, kind: t.kind, current: s.current, best: s.best, unit: 'days'));
    } else if (t.kind == TrackerKind.log || t.kind == TrackerKind.momentLog) {
      final days = [for (final e in await isar.entrys.filter().trackerIdEqualTo(t.id).findAll()) e.day];
      final r = weeklyLoggingStreak(days, today);
      if (r.best > 1) streaks.add(StreakInfo(trackerId: t.id, trackerName: t.name, kind: t.kind, current: r.current, best: r.best, unit: 'weeks'));
    }
  }
  changes.sort((a, b) => b.pct.abs().compareTo(a.pct.abs()));
  final created = {for (final t in trackers) t.id: dayOf(t.createdAt)};
  final consistency = <ConsistencyDay>[];
  for (var d = from; d <= today; d = addDays(d, 1)) {
    final logged = perDay[d] ?? const <int>{};
    // A tracker counts from its creation, or from the day it was back-filled.
    final eligible = created.entries.where((c) => c.value <= d || logged.contains(c.key)).length;
    consistency.add(ConsistencyDay(d, logged.length, eligible));
  }
  return Insights(
    consistency: consistency,
    biggestChanges: changes.take(5).toList(),
    streaks: streaks,
    upcoming: (await loadDue(isar, today)).take(10).toList(),
    entryCount: entryCount,
    activeDays: perDay.length,
  );
}
