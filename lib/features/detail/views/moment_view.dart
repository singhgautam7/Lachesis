import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../home/home_providers.dart';
import '../../../core/domain/prediction.dart';
import '../../../core/theme/colors.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/theme/typography.dart';
import '../../../core/utils/day.dart';
import '../../../core/utils/entry_note.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/widgets.dart';
import '../detail_common.dart';

String logLabel(String name) => name.length <= 14 ? 'Log ${name.toLowerCase()}' : 'Log entry';

/// Days since, the thread to the next one, the gaps (design 15).
String _gapText(int days) => days == 0 ? 'Same day as the last' : '${countText(days, 'day')} after the last';

class MomentView extends ConsumerWidget {
  const MomentView({required this.trackerId, super.key});
  final int trackerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = detailOf(ref, trackerId);
    if (d == null) return const SizedBox();
    final c = context.scheme;
    final today = ref.watch(todayProvider);
    final id = trackerId;
    final name = d.tracker.name;
    final days = [for (final e in d.entries) e.day];
    final distinct = distinctDays(days);
    final last = distinct.isEmpty ? null : distinct.last;
    final ps = d.tracker.config.predict ? predictNext(days) : null;
    final newest = d.entries.reversed.take(3).toList();
    final counts = photoCountsOf(d.photos);
    final lastEntry = d.entries.isEmpty ? null : d.entries.last;
    String? due;
    var pct = 0.0;
    if (ps != null) {
      final left = daysBetweenDays(today, ps.nextDay);
      due = left > 0 ? 'Due in $left ${left == 1 ? 'day' : 'days'}' : (left == 0 ? 'Due today' : '${-left} ${left == -1 ? 'day' : 'days'} over');
      pct = (daysBetweenDays(ps.lastDay, today) / (ps.nextDay - ps.lastDay == 0 ? 1 : daysBetweenDays(ps.lastDay, ps.nextDay)) * 100).clamp(0, 100).toDouble();
    }
    return DetailPage(
      bottom: AppButton(label: logLabel(name), icon: Icons.add_rounded, fullWidth: true, onPressed: () => context.push('/tracker/$id/log')),
      children: [
        if (last == null)
          const SizedBox(height: 280, child: EmptyState(title: 'Nothing logged yet', message: 'Log the first one to start the thread.'))
        else ...[
          BigNumber(
            value: '${daysBetweenDays(last, today)}',
            label: 'Days since last ${name.toLowerCase()}',
            unit: daysBetweenDays(last, today) == 1 ? 'day' : 'days',
            sub: 'Last on ${formatDay(last)}${lastEntry?.note == null || lastEntry!.note!.isEmpty ? '' : ' · ${lastEntry.note}'}',
          ),
          if (ps != null)
            LachesisCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Pair(
                  ps.median.round() == 1 ? 'Usually every day' : 'Usually every ${ps.median.round()} days',
                  due!,
                  leftStyle: LachesisType.titleSmall.copyWith(color: c.onSurface),
                  rightStyle: LachesisType.titleSmall.copyWith(color: c.tertiary, fontFeatures: tabular),
                ),
                const SizedBox(height: LachesisSpace.md),
                LachesisProgress(percent: pct),
                const SizedBox(height: 6),
                Pair(formatDay(ps.lastDay, year: false), '~ ${formatDay(ps.nextDay, year: false)}'),
              ]),
            ),
          if (ps != null)
            StatsRow([
              ('Average gap', countText(ps.mean.round(), 'day')),
              ('Shortest', countText(ps.shortest, 'day')),
              ('This year', '${distinct.where((x) => x ~/ 10000 == today ~/ 10000).length}'),
            ]),
          if (ps != null && ps.gaps.length > 1) sec('Gaps between ${name.toLowerCase()}', MiniBars(values: ps.gaps, labelOf: (i) { final o = distinct.length - 1 - ps.gaps.length + i; return '${formatDay(distinct[o], year: false)} to ${formatDay(distinct[o + 1], year: false)}'; }, valueOf: (i) => countText(ps.gaps[i], 'day'), first: '${ps.gaps.first} d', last: '${ps.gaps.last} d')),
          sec(
            'History',
            LachesisGroup(children: [
              for (final (i, e) in newest.indexed)
                LachesisRow(
                  key: ValueKey(e.id),
                  title: formatDay(e.day),
                  subtitle: [
                    if (i + 1 < d.entries.length) _gapText(daysBetweenDays(d.entries[d.entries.length - 2 - i].day, e.day)),
                    if (e.note != null && e.note!.isNotEmpty) '“${e.note}”',
                  ].join(' · '),
                  trailing: entryMarks(context, photos: counts[e.id] ?? 0, note: hasNote(d.fields, e)),
                  chevron: true,
                  onTap: () => context.push('/tracker/$id/entry/${e.id}'),
                ),
            ]),
            action: 'See all',
            onAction: () => context.push('/tracker/$id/entries'),
          ),
        ],
      ],
    );
  }
}
