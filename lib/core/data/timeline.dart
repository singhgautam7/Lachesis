import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:isar_community/isar.dart';

import '../database/isar_service.dart';
import '../model/entry.dart';
import 'providers.dart';

/// Entries of active, unlocked trackers, newest first, [timelinePageSize] a page. Counter taps included.
const timelinePageSize = 40;

final timelinePageProvider = FutureProvider.autoDispose
    .family<List<Entry>, int>((ref, page) async {
      final isar = ref.watch(isarProvider);
      final ids = await ref.read(entryRepositoryProvider).openTrackerIds();
      if (ids.isEmpty) return const <Entry>[];
      return isar.entrys
          .filter()
          .anyOf(ids, (q, id) => q.trackerIdEqualTo(id))
          .sortByTimestampDesc()
          .offset(page * timelinePageSize)
          .limit(timelinePageSize)
          .findAll();
    });
