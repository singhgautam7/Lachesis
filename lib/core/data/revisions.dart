import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';

import '../model/tracker.dart';

/// Per-tracker data revision, in memory. Goes up on every write to a tracker's
/// entries or fields. The formula cache is keyed by it.
class Revisions {
  final Map<int, int> _rev = {};
  int _all = 0;

  int of(int trackerId) => (_rev[trackerId] ?? 0) + _all;
  void bump(int trackerId) => _rev[trackerId] = (_rev[trackerId] ?? 0) + 1;

  /// After a restore or sample removal: everything changed.
  void bumpAll() => _all++;
}

/// Which locked trackers are open in this session (data-model.md §7). The
/// repositories ask it, so a screen never receives what it may not see.
class LockGate extends StateNotifier<Set<int>> {
  LockGate(this._isar) : super(const {});
  final Isar _isar;

  bool isLocked(int trackerId) => _isar.trackers.getSync(trackerId)?.isLocked ?? false;

  /// True when entries, notes, photos and values of [trackerId] may be read.
  bool canRead(int trackerId) => !isLocked(trackerId) || state.contains(trackerId);

  void unlock(int id) => state = {...state, id};
  void lock(int id) => state = {...state}..remove(id);

  /// Called when the app has been in the background for 30 seconds.
  void relockAll() => state = const {};

  /// Cross-tracker queries: never a locked tracker, even an open one.
  bool inCrossQueries(Tracker t) => !t.isLocked && t.archivedAt == null;

  @visibleForTesting
  Set<int> get unlockedIds => state;
}
