import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart' show ThemeMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';

import '../data/queries.dart';
import '../database/isar_service.dart';
import '../model/enums.dart';
import '../model/field.dart';
import '../model/reminder.dart';
import '../model/tracker.dart';
import '../utils/day.dart';
import '../utils/icon_mapper.dart';
import 'native_bridge.dart';
import 'settings.dart';

/// Keeps the native side (widgets, reminder alarms) in step with the data.
/// Repositories call [schedule] after every write. The work is debounced by
/// 500 ms and nothing is sent when the JSON has not changed (contracts §3).
///
/// Nothing here creates a reminder: it only forwards rows the user made.
class SnapshotService {
  SnapshotService({
    required this.isar,
    required this.sendSnapshot,
    required this.sendReminders,
    required this.settings,
    this.debounce = const Duration(milliseconds: 500),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final Isar isar;
  final Future<void> Function(String json) sendSnapshot;
  final Future<void> Function(String json) sendReminders;
  final SettingsState Function() settings;
  final Duration debounce;
  final DateTime Function() _now;

  Timer? _timer;
  String? _lastSnapshot, _lastReminders;
  Future<void> _running = Future.value();

  void schedule() {
    _timer?.cancel();
    _timer = Timer(debounce, () => flush());
  }

  /// Builds both payloads now and sends the ones that changed. After a restore
  /// pass [force] so alarms are re-armed even when the JSON is the same.
  Future<void> flush({bool force = false}) {
    _timer?.cancel();
    return _running = _running.then((_) async {
      try {
        final snap = await buildSnapshotJson();
        if (force || snap != _lastSnapshot) {
          await sendSnapshot(snap);
          _lastSnapshot = snap;
        }
        final rem = await buildRemindersJson();
        if (force || rem != _lastReminders) {
          await sendReminders(rem);
          _lastReminders = rem;
        }
      } catch (_) {
        // The bridge fails soft. A failed build is retried by the next write.
      }
    });
  }

  void dispose() => _timer?.cancel();

  int _icon(String name) => (kTrackerIcons[name] ?? iconFor(name)).codePoint;

  bool get _dark {
    final s = settings();
    return s.themeMode == ThemeMode.dark ||
        (s.themeMode == ThemeMode.system && ui.PlatformDispatcher.instance.platformBrightness == ui.Brightness.dark);
  }

  Future<String> buildSnapshotJson() async {
    final s = settings();
    final today = dayOf(_now());
    final trackers = await isar.trackers.filter().archivedAtIsNull().sortBySortOrder().findAll();
    final rows = <Map<String, dynamic>>[];
    for (final t in trackers) {
      final base = {'id': t.id, 'name': t.name, 'icon': _icon(t.icon), 'color': t.color};
      if (t.isLocked) {
        rows.add({...base, 'locked': true});
        continue;
      }
      final fields = await isar.fields.filter().trackerIdEqualTo(t.id).findAll();
      final sum = await loadSummary(isar, t, fields, s.unitSystem, today);
      final c = t.config;
      rows.add({
        ...base,
        'kind': t.kind.name,
        'locked': false,
        'lastDay': sum.lastDay,
        'startDay': c.startDay,
        'targetDay': c.targetDay,
        if (t.kind == TrackerKind.counter) ...{
          'count': sum.count,
          'countDay': today,
          'target': c.target,
          'targetIs': c.targetIs.name,
          'step': c.step,
          'unit': c.unit,
        },
        'gap': sum.gap,
        'value': sum.bigValue,
        'valueUnit': sum.unit,
        'valueLabel': sum.label,
        'change': sum.change,
        'lastText': sum.lastText,
        'spark': sum.spark,
      });
    }
    final byId = {for (final t in trackers) t.id: t};
    final due = [
      for (final d in (await loadDue(isar, today)).take(20))
        if (byId[d.trackerId] != null)
          {
            'trackerId': d.trackerId,
            'name': byId[d.trackerId]!.name,
            'icon': _icon(byId[d.trackerId]!.icon),
            'color': byId[d.trackerId]!.color,
            'day': d.day,
          },
    ];
    return jsonEncode({'v': 1, 'dark': _dark, 'pureBlack': s.pureBlack, 'trackers': rows, 'due': due});
  }

  /// Enabled reminders of active trackers. A locked tracker's name and message are blanked.
  Future<String> buildRemindersJson() async {
    final trackers = {for (final t in await isar.trackers.filter().archivedAtIsNull().findAll()) t.id: t};
    final rows = <Map<String, dynamic>>[];
    for (final r in await isar.reminders.filter().isEnabledEqualTo(true).findAll()) {
      final t = trackers[r.trackerId];
      if (t == null) continue;
      rows.add(reminderRow(r, t));
    }
    return jsonEncode(rows);
  }
}

Map<String, dynamic> reminderRow(Reminder r, Tracker t) => {
      'id': r.id,
      'trackerId': r.trackerId,
      'entryId': r.entryId,
      'minute': r.minuteOfDay,
      'repeat': r.repeat.name,
      'mask': r.weekdayMask,
      'interval': r.interval,
      'dom': r.dayOfMonth,
      'date': r.date,
      'before': r.daysBefore,
      'message': t.isLocked ? '' : r.message,
      'locked': t.isLocked,
      'name': t.isLocked ? '' : t.name,
      'kind': t.kind.name,
    };

final snapshotServiceProvider = Provider<SnapshotService>((ref) {
  final s = SnapshotService(
    isar: ref.watch(isarProvider),
    sendSnapshot: NativeBridge.saveSnapshot,
    sendReminders: NativeBridge.saveReminders,
    settings: () => ref.read(settingsProvider),
  );
  ref.onDispose(s.dispose);
  return s;
});
