import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../home/home_providers.dart';
import '../../../core/data/providers.dart';
import '../../../core/data/queries.dart';
import '../../../core/domain/streaks.dart';
import '../../../core/model/enums.dart';
import '../../../core/motion/motion.dart';
import '../../../core/theme/colors.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/theme/typography.dart';
import '../../../core/utils/day.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/widgets.dart';
import '../detail_common.dart';

typedef CounterStats = ({Map<int, int> totals, List<int> hours, List<int> trend, StreakResult? streak, double average, DateTime? lastToday});

/// Key: (tracker, today).
final counterStatsProvider = Provider.autoDispose.family<CounterStats?, (int, int)>((ref, k) {
  final (id, today) = k;
  final d = ref.watch(detailDataProvider(id)).valueOrNull;
  if (d == null) return null;
  final totals = <int, int>{};
  final hours = List<int>.filled(24, 0);
  DateTime? lastToday;
  for (final e in d.entries) {
    final a = e.amount;
    if (a == null) continue;
    totals[e.day] = (totals[e.day] ?? 0) + a;
    hours[e.timestamp.hour] += a;
    if (e.day == today) lastToday = e.timestamp;
  }
  final cfg = d.tracker.config;
  final first = counterFirstDay(d.tracker, totals);
  final trend = [for (var i = 29; i >= 0; i--) totals[addDays(today, -i)] ?? 0];
  // A tracker younger than 30 days is averaged over its own days.
  final days = (daysBetweenDays(first, today) + 1).clamp(1, 30);
  return (
    totals: totals,
    hours: hours,
    trend: trend,
    streak: cfg.target == null ? null : counterStreak(totals: totals, target: cfg.target!, targetIs: cfg.targetIs, today: today, firstDay: first),
    average: trend.fold<int>(0, (a, b) => a + b) / days,
    lastToday: lastToday,
  );
});

/// Today's count, +1 and -1, the thread to the limit or goal, the last 30 days (design 17).
class CounterView extends ConsumerWidget {
  const CounterView({required this.trackerId, super.key});
  final int trackerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = detailOf(ref, trackerId);
    if (d == null) return const SizedBox();
    final c = context.scheme;
    final today = ref.watch(todayProvider);
    final id = trackerId;
    final cfg = d.tracker.config;
    final repo = ref.read(entryRepositoryProvider);
    final st = ref.watch(counterStatsProvider((id, today)));
    if (st == null) return const SizedBox();
    // The summary is the fast query, so the number moves first and the charts follow.
    final count = int.tryParse(ref.watch(trackerSummaryProvider(id).select((s) => s.valueOrNull?.bigValue ?? ''))) ?? st.totals[today] ?? 0;
    final lastToday = st.lastToday;
    final target = cfg.target;
    final isLimit = cfg.targetIs == TargetIs.limit;
    final over = target != null && isLimit && count >= target;
    final pct = target == null || target == 0 ? 0.0 : (count / target * 100).clamp(0, 100).toDouble();
    final step = cfg.step;
    final unitText = cfg.unit == null || cfg.unit!.isEmpty ? '' : ' ${cfg.unit}';
    String hourText(int h) => '${h % 24 % 12 == 0 ? 12 : h % 24 % 12} ${h % 24 < 12 ? 'am' : 'pm'}';
    final streak = st.streak;
    final avg = st.average;

    Future<void> plus() async {
      LachesisHaptics.confirm();
      await repo.addAmount(id);
      if (!context.mounted) return;
      showLachesisSnackBar(context, '${d.tracker.name} +$step', actionLabel: 'Undo', onAction: () => repo.undoLastTapToday(id));
    }

    Future<void> minus() async {
      final gone = await repo.undoLastTapToday(id);
      if (gone == null || !context.mounted) return;
      LachesisHaptics.tick();
      undoBar(context, 'Removed one', restore: () => repo.restore(gone), purge: () => repo.purge(gone));
    }

    return DetailPage(
      children: [
        Column(children: [
          BigNumber(value: '$count', label: 'Today', unit: target == null ? null : 'of $target', size: 72, color: over ? c.error : null),
          const SizedBox(height: LachesisSpace.sm),
          if (target != null) LachesisProgress(percent: pct, color: over ? c.error : null),
          const SizedBox(height: LachesisSpace.md),
          if (over)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(color: c.errorContainer, borderRadius: LachesisShape.fullR),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.block_rounded, size: 18, color: c.onErrorContainer),
                const SizedBox(width: LachesisSpace.sm),
                Flexible(child: Text('Daily limit reached', style: LachesisType.caption.copyWith(color: c.onErrorContainer, fontWeight: FontWeight.w600))),
              ]),
            )
          else
            Text(lastToday == null ? 'Nothing yet today' : 'Last at ${formatTime(lastToday)}', style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant, fontFeatures: tabular)),
          const SizedBox(height: LachesisSpace.xl),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            AppIconButton(icon: Icons.remove_rounded, glyphSize: 28, size: 64, semanticLabel: 'Take one off', onPressed: count == 0 ? null : minus),
            const SizedBox(width: LachesisSpace.lg),
            AppIconButton(
              size: 112,
              kind: AppIconButtonKind.filled,
              semanticLabel: 'Add $step',
              onPressed: plus,
              child: (fg) => Text('+$step', style: LachesisType.hero(36).copyWith(fontSize: 36, color: fg)),
            ),
            const SizedBox(width: LachesisSpace.lg),
            AppIconButton(icon: Icons.edit_note_rounded, glyphSize: 26, size: 64, semanticLabel: 'Log with a note', onPressed: () => context.push('/tracker/$id/log')),
          ]),
        ]),
        if (streak != null) StatsRow([('Streak', countText(streak.current, 'day')), ('Best', countText(streak.best, 'day')), ('Average', avg.toStringAsFixed(1))]),
        sec('Last 30 days', MiniBars(values: st.trend, labelOf: (i) => formatDay(addDays(today, i - 29), weekday: true, year: false), valueOf: (i) => '${st.trend[i]}$unitText${target == null ? '' : ' of $target'}', limit: target, isGoal: !isLimit, current: 29, first: '30 days ago', last: 'Today'), action: 'Avg ${avg.toStringAsFixed(1)}'),
        if (st.totals.isNotEmpty) sec('By hour', MiniBars(values: st.hours, labelOf: (h) => '${hourText(h)} to ${hourText(h + 1)}', valueOf: (h) => '${st.hours[h]}$unitText in total', first: '12 am', last: '11 pm')),
      ],
    );
  }
}
