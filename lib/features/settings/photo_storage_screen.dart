import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/providers.dart';
import '../../core/model/tracker.dart';
import '../../core/services/settings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../shared/widgets/widgets.dart';
import '../help/guides.dart';

/// "14.2 MB", "380 KB".
String formatBytes(int b) {
  if (b < 1024) return '$b B';
  if (b < 1024 * 1024) return '${(b / 1024).round()} KB';
  if (b < 1024 * 1024 * 1024) return '${(b / (1024 * 1024)).toStringAsFixed(1)} MB';
  return '${(b / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

class TrackerPhotos {
  const TrackerPhotos(this.tracker, this.count, this.bytes);
  final Tracker tracker;
  final int count, bytes;
}

class PhotoStats {
  const PhotoStats(this.count, this.bytes, this.saved, this.originals, this.perTracker);
  final int count, bytes, saved, originals;
  final List<TrackerPhotos> perTracker;
}

/// Real sizes from the photo rows. Photos of a locked tracker are counted only while it is open.
final photoStatsProvider = FutureProvider.autoDispose<PhotoStats>((ref) async {
  final trackers = ref.read(trackerRepositoryProvider);
  final photos = ref.read(photoRepositoryProvider);
  final all = [...await trackers.active(), ...await trackers.archived()];
  var count = 0, bytes = 0, saved = 0, originals = 0;
  final per = <TrackerPhotos>[];
  for (final t in all) {
    final list = await photos.forTracker(t.id);
    if (list.isEmpty) continue;
    var b = 0;
    for (final p in list) {
      b += p.bytes;
      if (p.isCompressed && p.originalBytes > p.bytes) saved += p.originalBytes - p.bytes;
      if (!p.isCompressed) originals++;
    }
    count += list.length;
    bytes += b;
    per.add(TrackerPhotos(t, list.length, b));
  }
  per.sort((a, b) => b.bytes.compareTo(a.bytes));
  return PhotoStats(count, bytes, saved, originals, per);
});

/// How much room photos take, and the keep-originals switch.
class PhotoStorageScreen extends ConsumerWidget {
  const PhotoStorageScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.scheme;
    final st = ref.watch(photoStatsProvider).valueOrNull;
    final s = ref.watch(settingsProvider);
    return LachesisScaffold(
      header: LachesisHeader(title: 'Photo storage', actions: const [OverflowButton(help: photoStorageGuide)], onBack: () => context.pop()),
      body: ListView(
        padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, LachesisSpace.xl + MediaQuery.viewPaddingOf(context).bottom),
        children: [
          LachesisScaffold.gap(),
          if (st == null)
            const Skeleton(height: 120, radius: LachesisShape.card)
          else
            LachesisCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  BigNumber(value: formatBytes(st.bytes), label: '${st.count} ${st.count == 1 ? 'photo' : 'photos'}', size: 48),
                  if (st.count > 0) ...[
                    const SizedBox(height: LachesisSpace.md),
                    StatRow(label: 'Kept as taken', value: '${st.originals}'),
                    if (st.saved > 0) StatRow(label: 'Saved by compressing', value: formatBytes(st.saved)),
                  ],
                ],
              ),
            ),
          const SizedBox(height: LachesisSpace.xl),
          LachesisGroup(children: [
            SwitchRow(
              title: 'Keep original photos',
              subtitle: s.keepOriginals ? 'On: photos are kept as taken' : 'Off: compressed to about 400 KB each',
              value: s.keepOriginals,
              onChanged: ref.read(settingsProvider.notifier).setKeepOriginals,
            ),
          ]),
          Padding(
            padding: const EdgeInsets.only(top: LachesisSpace.sm),
            child: Text('Applies to photos you add from now on.', style: LachesisType.caption.copyWith(color: c.onSurfaceVariant)),
          ),
          if (st != null && st.perTracker.isNotEmpty) ...[
            const SizedBox(height: LachesisSpace.xl),
            const SectionHeader(label: 'By tracker'),
            LachesisGroup(children: [
              for (final p in st.perTracker)
                LachesisRow(
                  tile: (icon: p.tracker.icon, color: p.tracker.color),
                  title: p.tracker.name,
                  subtitle: '${p.count} ${p.count == 1 ? 'photo' : 'photos'}',
                  trailing: Text(formatBytes(p.bytes), style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant)),
                ),
            ]),
          ],
        ],
      ),
    );
  }
}
