import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../home/home_providers.dart';
import '../../../core/data/providers.dart';
import '../../../core/domain/anniversaries.dart';
import '../../../core/motion/motion.dart';
import '../../../core/theme/colors.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/theme/typography.dart';
import '../../../core/utils/day.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/widgets.dart';
import '../../../core/utils/entry_note.dart';
import '../detail_common.dart';
import '../entry_filter.dart';

/// The count since the start, the next anniversaries, the thread of moments (design 16).
class MilestoneView extends ConsumerStatefulWidget {
  const MilestoneView({required this.trackerId, super.key});
  final int trackerId;

  @override
  ConsumerState<MilestoneView> createState() => _MilestoneViewState();
}

class _MilestoneViewState extends ConsumerState<MilestoneView> {
  AnniversaryItem? _big; // the big day, shown once
  bool _checked = false;

  Future<void> _filter(int id) async {
    final f = await context.push<EntryFilter>('/tracker/$id/entries/filter');
    if (f != null && !f.isEmpty && mounted) context.push('/tracker/$id/entries', extra: f);
  }

  @override
  Widget build(BuildContext context) {
    final id = widget.trackerId;
    final d = detailOf(ref, id);
    if (d == null) return const SizedBox();
    final c = context.scheme;
    final today = ref.watch(todayProvider);
    final cfg = d.tracker.config;
    final start = cfg.startDay;
    final items = d.entries.reversed.take(12).toList();
    if (start != null && !_checked) {
      _checked = true;
      final seen = d.tracker.anniversarySeenAt;
      final hit = latestReached(start, cfg.anniversaries, today);
      if (hit != null && hit.day == today && (seen == null || dayOf(seen) != today)) {
        _big = hit;
        WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(trackerRepositoryProvider).setAnniversarySeen(id));
      }
    }
    final photoCount = <int, int>{};
    for (final p in d.photos) {
      photoCount[p.entryId] = (photoCount[p.entryId] ?? 0) + 1;
    }
    final next = start == null ? const <AnniversaryItem>[] : nextAnniversaries(start, cfg.anniversaries, today, count: 3);
    return DetailPage(
      bottom: Row(children: [
        Expanded(child: AppButton(label: 'Share', icon: Icons.ios_share_rounded, type: AppButtonType.tonal, fullWidth: true, onPressed: () => context.push('/tracker/$id/share'))),
        const SizedBox(width: LachesisSpace.sm),
        Expanded(child: AppButton(label: 'Add moment', icon: Icons.add_rounded, fullWidth: true, onPressed: () => context.push('/tracker/$id/log'))),
      ]),
      children: [
        if (_big != null)
          StaggeredEntrance(
            index: 0,
            child: LachesisCard(
              color: c.tertiaryContainer,
              child: Row(children: [
                Icon(Icons.celebration_rounded, color: c.onTertiaryContainer),
                const SizedBox(width: LachesisSpace.md),
                Expanded(child: Text('Today is ${_big!.label}', style: LachesisType.title.copyWith(color: c.onTertiaryContainer, fontFeatures: tabular))),
              ]),
            ),
          ),
        if (start != null)
          BigNumber(
            value: groupThousands(daysBetweenDays(start, today)),
            label: d.tracker.name,
            unit: daysBetweenDays(start, today) == 1 ? 'day' : 'days',
            sub: 'since ${formatDay(start)}',
          ),
        if (next.isNotEmpty)
          sec(
            'Coming up',
            IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, a) in next.indexed) ...[
                if (i > 0) const SizedBox(width: LachesisSpace.sm),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(LachesisSpace.md),
                    decoration: BoxDecoration(
                      color: i == 0 ? c.tertiaryContainer : c.surfaceContainer,
                      borderRadius: LachesisShape.largeR,
                      border: i == 0 ? null : Border.all(color: c.outlineVariant),
                    ),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(a.label, style: LachesisType.titleSmall.copyWith(color: i == 0 ? c.onTertiaryContainer : c.onSurface, fontFeatures: tabular)),
                      Text(formatDay(a.day, weekday: true, year: false), style: LachesisType.small.copyWith(color: i == 0 ? c.onTertiaryContainer : c.onSurfaceVariant)),
                      Text(formatDaysSpan(daysBetweenDays(today, a.day)), style: LachesisType.small.copyWith(color: i == 0 ? c.onTertiaryContainer : c.primary, fontWeight: FontWeight.w600)),
                    ]),
                  ),
                ),
              ],
            ])),
          ),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SectionHeader(
            label: 'Our thread',
            actionLabel: d.entries.isEmpty ? null : 'See all',
            onAction: () => context.push('/tracker/$id/entries'),
            trailing: d.entries.length < 2 ? null : AppIconButton(icon: Icons.tune_rounded, semanticLabel: 'Filter', size: 32, glyphSize: 18, kind: AppIconButtonKind.plain, onPressed: () => _filter(id)),
          ),
          const SizedBox(height: LachesisSpace.sectionHeaderGap),
          if (items.isEmpty)
            Text('Moments you add appear here.', style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant))
          else
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, e) in items.indexed)
                ThreadTimelineItem(
                  key: ValueKey(e.id),
                  first: i == 0,
                  last: i == items.length - 1,
                  current: i == 0,
                  child: InkWell(
                    borderRadius: LachesisShape.mediumR,
                    onTap: () => context.push('/tracker/$id/entry/${e.id}'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: LachesisSpace.sm),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(formatDay(e.day), style: LachesisType.small.copyWith(color: c.onSurfaceVariant, fontFeatures: tabular)),
                        Row(children: [
                          Flexible(child: Text(titleOf(d.fields, e).isEmpty ? 'Moment' : titleOf(d.fields, e), style: LachesisType.title.copyWith(color: c.onSurface))),
                          if (entryMarks(context, photos: photoCount[e.id] ?? 0, note: hasNote(d.fields, e)) case final marks?) ...[const SizedBox(width: LachesisSpace.sm), marks],
                        ]),
                        if (e.note != null && e.note!.isNotEmpty && e.note != titleOf(d.fields, e)) Text(e.note!, maxLines: 2, overflow: TextOverflow.ellipsis, style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant)),
                      ]),
                    ),
                  ),
                ),
            ]),
        ]),
      ],
    );
  }
}
