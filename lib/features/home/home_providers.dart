import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/providers.dart';
import '../../core/model/tracker.dart';
import '../../core/utils/day.dart';

/// Today as `yyyymmdd`. The app bumps it when it comes back on a new day, so Home, Coming up
/// and the dates on cards move on without a restart.
final todayProvider = StateProvider<int>((ref) => dayOf(DateTime.now()));

/// Every active tracker by id, for rows that only know a tracker id.
final trackerMapProvider = Provider<Map<int, Tracker>>((ref) {
  final list = ref.watch(trackersProvider).valueOrNull ?? const <Tracker>[];
  return {for (final t in list) t.id: t};
});
