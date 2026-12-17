import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/providers.dart';
import '../../core/data/summary.dart';
import '../../core/domain/insights_math.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/day.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/insets.dart';
import '../../shared/widgets/widgets.dart';
import '../help/guides.dart';
import '../home/home_providers.dart';

const _ranges = <(InsightsRange, String)>[
  (InsightsRange.week, 'Week'),
  (InsightsRange.month, 'Month'),
  (InsightsRange.quarter, '3 months'),
  (InsightsRange.year, 'Year'),
];

class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  InsightsRange _range = InsightsRange.month;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final data = ref.watch(insightsProvider(_range));
    final ins = data.valueOrNull;
    final map = ref.watch(trackerMapProvider);
    final today = ref.watch(todayProvider);
    // Locked trackers are dropped here as well as in the query: a lock set after the query ran must not leak.
    bool open(int id) => map[id] != null && !map[id]!.isLocked;
    final changes = [
      for (final c in ins?.biggestChanges ?? const <BiggestChange>[])
        if (open(c.trackerId)) c,
    ].take(4).toList();
    final streaks = [
      for (final c in ins?.streaks ?? const <StreakInfo>[])
        if (open(c.trackerId)) c,
    ].take(3).toList();
    final upcoming = [
      for (final c in ins?.upcoming ?? const <DueItem>[])
        if (open(c.trackerId)) c,
    ].take(5).toList();
    final hasHeat =
        ins != null && ins.entryCount > 0 && ins.consistency.isNotEmpty;

    Widget card(int i, String label, Widget child, {Widget? trailing}) =>
        StaggeredEntrance(
          index: i,
          child: Padding(
            padding: const EdgeInsets.only(
              bottom: LachesisSpace.sectionGap - LachesisSpace.sectionHeaderGap,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionHeader(label: label, trailing: trailing),
                child,
              ],
            ),
          ),
        );

    return LachesisScaffold(
      header: const LachesisHeader(title: 'Insights', actions: [OverflowButton(help: insightsGuide)]),
      body: CustomScrollView(
        slivers: [
          LachesisScaffold.sliverGap(),
          SliverPadding(
            padding: const EdgeInsets.symmetric(
              horizontal: LachesisSpace.screenMargin,
            ),
            sliver: SliverToBoxAdapter(
              child: SegmentedToggle<InsightsRange>(
                options: _ranges,
                selected: _range,
                onChanged: (r) => setState(() => _range = r),
              ),
            ),
          ),
          if (ins == null)
            const SliverPadding(
              padding: EdgeInsets.all(LachesisSpace.screenMargin),
              sliver: SliverToBoxAdapter(
                child: Skeleton(height: 168, radius: LachesisShape.card),
              ),
            )
          else if (ins.entryCount == 0)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: Icons.insights_rounded,
                title: 'Insights need a few weeks of marks',
                message:
                    'Log for 7 days and patterns start to show here: streaks, changes, what’s coming up.',
                actionLabel: 'Load sample data',
                onAction: () => context.push('/sample'),
                bottomPadding: navBarBottomPadding(context),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(
                LachesisSpace.screenMargin,
                LachesisSpace.lg,
                LachesisSpace.screenMargin,
                0,
              ),
              sliver: SliverList.list(
                children: [
                  if (hasHeat)
                    card(
                      0,
                      'Logging consistency',
                      LachesisCard(
                        child: RepaintBoundary(
                          child: _Heatmap(days: ins.consistency),
                        ),
                      ),
                      trailing: Text(
                        '${ins.activeDays} ${ins.activeDays == 1 ? 'day' : 'days'}',
                        style: LachesisType.small.copyWith(
                          color: s.onSurfaceVariant,
                        ),
                      ),
                    ),
                  if (changes.isNotEmpty)
                    card(
                      1,
                      'Biggest changes',
                      LachesisGroup(
                        children: [
                          for (final c in changes)
                            LachesisRow(
                              tile: (
                                icon: map[c.trackerId]!.icon,
                                color: map[c.trackerId]!.color,
                              ),
                              chevron: true,
                              onTap: () => context.push('/tracker/${c.trackerId}'),
                              title: c.label == c.trackerName
                                  ? c.trackerName
                                  : '${c.trackerName} · ${c.label}',
                              subtitle:
                                  c.isDuration
                                      ? '${formatDuration(c.from)} → ${formatDuration(c.to)}'
                                      : '${formatNumber(c.from)} → ${formatNumber(c.to)}${c.unit == null ? '' : ' ${c.unit}'}',
                              trailing: Text(
                                c.isDuration
                                    ? '${c.to > c.from ? '+' : ''}${formatDuration(c.to - c.from)}'
                                    : formatNumber(c.to - c.from, signed: true),
                                style: LachesisType.title.copyWith(
                                  color: s.primary,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (streaks.isNotEmpty)
                    card(
                      2,
                      'Streaks',
                      Row(
                        children: [
                          for (var i = 0; i < streaks.length; i++) ...[
                            if (i > 0) const SizedBox(width: LachesisSpace.sm),
                            Expanded(child: _StreakCard(info: streaks[i], onTap: () => context.push('/tracker/${streaks[i].trackerId}'))),
                          ],
                        ],
                      ),
                    ),
                  if (upcoming.isNotEmpty)
                    card(
                      3,
                      'Upcoming',
                      LachesisGroup(
                        children: [
                          for (final d in upcoming)
                            LachesisRow(
                              tile: (
                                icon: map[d.trackerId]!.icon,
                                color: map[d.trackerId]!.color,
                              ),
                              title: d.trackerName,
                              subtitle:
                                  '${d.label} · ${formatDaysSpan(daysBetweenDays(today, d.day))}',
                              chevron: true,
                              onTap: () =>
                                  context.push('/tracker/${d.trackerId}'),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: ins != null && ins.entryCount == 0
                  ? 0
                  : navBarBottomPadding(context),
            ),
          ),
        ],
      ),
    );
  }
}

class _StreakCard extends StatelessWidget {
  const _StreakCard({required this.info, required this.onTap});

  final StreakInfo info;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final unit = info.unit == 'weeks' ? 'wk' : 'd';
    return LachesisCard(
      padding: const EdgeInsets.all(LachesisSpace.md),
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            info.trackerName,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: LachesisType.small.copyWith(color: s.onSurfaceVariant),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              RollingNumber(
                info.current,
                style: LachesisType.headerTitle.copyWith(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: s.onSurface,
                ),
              ),
              Text(
                ' $unit',
                style: LachesisType.bodySmall.copyWith(color: s.onSurface),
              ),
            ],
          ),
          // Brass: the best streak is the current mark.
          Text(
            'best ${info.best}',
            style: LachesisType.small.copyWith(
              fontWeight: FontWeight.w500,
              color: s.tertiary,
            ),
          ),
        ],
      ),
    );
  }
}

/// Weeks as columns, Monday at the top, one painter for the whole year.
class _Heatmap extends StatelessWidget {
  const _Heatmap({required this.days});

  final List<ConsistencyDay> days;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final lead = dateOfDay(days.first.day).weekday - 1;
    final cols = ((lead + days.length) / 7).ceil();
    final levels = [
      for (final d in days) d.eligible == 0 ? 0 : heatLevel(d.value, 1),
    ];
    final fills = [
      s.surfaceContainerHigh,
      for (var i = 1; i <= 4; i++)
        Color.alphaBlend(
          s.primary.withValues(alpha: i * .22),
          s.surfaceContainer,
        ),
    ];
    final label = LachesisType.small.copyWith(color: s.onSurfaceVariant);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LayoutBuilder(
          builder: (context, c) {
            const gap = 3.0;
            final cell = math.min(28.0, (c.maxWidth - gap * (cols - 1)) / cols);
            final h = cell * 7 + gap * 6;
            return Semantics(
              label: 'Logging consistency, ${days.length} days',
              child: ChartTouch(
                count: days.length,
                titleOf: (i) => formatDay(days[i].day, weekday: true, year: false),
                valueOf: (i) => days[i].eligible == 0 ? 'No trackers yet' : (days[i].logged == 0 ? 'No entries' : '${days[i].logged} of ${days[i].eligible} ${days[i].eligible == 1 ? 'tracker' : 'trackers'}'),
                rectOf: (i, _) => Rect.fromLTWH((lead + i) ~/ 7 * (cell + gap), (lead + i) % 7 * (cell + gap), cell, cell),
                hitTest: (o, _) {
                  final i = (o.dx / (cell + gap)).floor() * 7 + (o.dy / (cell + gap)).floor() - lead;
                  return o.dx < 0 || o.dy < 0 || i < 0 || i >= days.length ? null : i;
                },
                builder: (_, sel) => ChartDrawIn(
                  kind: ChartKind.line,
                  builder: (_, p) => CustomPaint(
                    size: Size(c.maxWidth, h),
                    painter: _HeatPainter(
                      levels: levels,
                      lead: lead,
                      cols: cols,
                      cell: cell,
                      gap: gap,
                      fills: fills,
                      t: p.t,
                      sel: sel,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: LachesisSpace.sm),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(formatDay(days.first.day, year: false), style: label),
            Text(formatDay(days.last.day, year: false), style: label),
          ],
        ),
      ],
    );
  }
}

class _HeatPainter extends CustomPainter {
  _HeatPainter({
    required this.levels,
    required this.lead,
    required this.cols,
    required this.cell,
    required this.gap,
    required this.fills,
    required this.t,
    this.sel,
  });

  final int? sel;
  final List<int> levels;
  final int lead, cols;
  final double cell, gap, t;
  final List<Color> fills;

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint();
    final r = Radius.circular(math.min(4, cell / 4));
    for (var i = 0; i < levels.length; i++) {
      final col = (lead + i) ~/ 7, row = (lead + i) % 7;
      final a = (t * cols - col).clamp(0.0, 1.0);
      if (a == 0) continue;
      p.color = fills[levels[i]].withValues(alpha: fills[levels[i]].a * a * (sel == null || sel == i ? 1 : .38));
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(col * (cell + gap), row * (cell + gap), cell, cell),
          r,
        ),
        p,
      );
    }
  }

  @override
  bool shouldRepaint(_HeatPainter o) =>
      o.t != t ||
      o.sel != sel ||
      o.levels != levels ||
      o.cell != cell ||
      o.fills.first != fills.first;
}
