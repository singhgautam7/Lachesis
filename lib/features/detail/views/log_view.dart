import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../home/home_providers.dart';
import '../../../core/domain/downsample.dart';
import '../../../core/model/enums.dart';
import '../../../core/motion/motion.dart';
import '../../../core/services/settings.dart';
import '../../../core/theme/colors.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/theme/typography.dart';
import '../../../core/units/units.dart';
import '../../../core/utils/day.dart';
import '../../../core/utils/entry_note.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/widgets.dart';
import '../detail_common.dart';
import '../photo_viewer.dart';

const _ranges = <(int, String, int)>[(0, '1M', 30), (1, '3M', 90), (2, '6M', 180), (3, '1Y', 365), (4, 'All', 0)];
const _chartable = {FieldType.number, FieldType.slider, FieldType.rating, FieldType.duration, FieldType.counter, FieldType.calculated};

/// One field over one range, at most 200 points. Built here, never in a build method.
class ChartData {
  const ChartData(this.spots, this.days, this.vals, this.minY, this.maxY, this.low, this.high, this.unit, this.decimals, this.total, this.sum, this.isDuration);
  final List<FlSpot> spots;
  final List<int> days;
  final List<double> vals;

  /// [low], [high] and [sum] cover every value, not only the drawn points.
  final double minY, maxY, low, high, sum;
  final String? unit;
  final int? decimals;
  final int total;
  final bool isDuration;
}

/// A round distance between grid lines, so that 2 to 4 of them fit in [range]: 0.5, 1, 2, 5, or for a duration 30 m, 1 h, 2 h.
double niceStep(double range, {bool isDuration = false}) {
  final raw = range / 3;
  if (isDuration) {
    for (final s in const [1, 5, 15, 30, 60, 300, 900, 1800, 3600, 7200, 14400, 21600, 43200]) {
      if (s >= raw) return s.toDouble();
    }
  }
  final p = math.pow(10, (math.log(raw) / math.ln10).floor()).toDouble();
  for (final m in const [1, 2, 5]) {
    if (m * p >= raw) return m * p;
  }
  return 10 * p;
}

final logChartProvider = Provider.autoDispose.family<ChartData?, (int, int, int)>((ref, k) {
  final (id, fieldNo, range) = k;
  final d = ref.watch(detailDataProvider(id)).valueOrNull;
  final sys = ref.watch(unitSystemProvider);
  if (d == null) return null;
  final f = d.field(fieldNo);
  if (f == null) return null;
  final today = dayOf(DateTime.now());
  final span = _ranges[range].$3;
  final from = span == 0 ? 0 : addDays(today, -span);
  final days = <int>[];
  final vals = <double>[];
  for (final e in d.entries) {
    if (e.day < from) continue;
    final x = f.type == FieldType.calculated ? d.calc.at(fieldNo, e.id) : e.value(fieldNo)?.num;
    if (x == null) continue;
    days.add(e.day);
    vals.add(f.type == FieldType.calculated ? x : toShown(f, x, sys));
  }
  if (vals.isEmpty) return null;
  final x0 = days.first;
  final xs = [for (final dd in days) daysBetweenDays(x0, dd).toDouble()];
  final keep = lttbIndexes(xs, vals, 200);
  var lo = vals.first, hi = vals.first, sum = 0.0;
  for (final v in vals) {
    if (v < lo) lo = v;
    if (v > hi) hi = v;
    sum += v;
  }
  final low = lo, high = hi;
  if (lo == hi) {
    lo -= 1;
    hi += 1;
  }
  final pad = (hi - lo) * 0.1;
  return ChartData([for (final i in keep) FlSpot(xs[i], vals[i])], [for (final i in keep) days[i]], [for (final i in keep) vals[i]], lo - pad, hi + pad, low, high, f.type == FieldType.calculated ? f.unit : shownUnit(f, sys), f.config.decimals, vals.length, sum, f.type == FieldType.duration);
});

class LogView extends ConsumerStatefulWidget {
  const LogView({required this.trackerId, super.key});
  final int trackerId;

  @override
  ConsumerState<LogView> createState() => _LogViewState();
}

class _LogViewState extends ConsumerState<LogView> {
  int? _field;
  int _range = 1;

  @override
  Widget build(BuildContext context) {
    final id = widget.trackerId;
    final d = detailOf(ref, id);
    if (d == null) return const SizedBox();
    final c = context.scheme;
    final sys = ref.watch(unitSystemProvider);
    final today = ref.watch(todayProvider);
    final charts = [for (final f in d.fields) if (_chartable.contains(f.type) && f.config.chart) f];
    final primary = d.field(d.tracker.config.primary ?? -1) ?? (charts.isEmpty ? null : charts.first);
    final fno = _field ?? primary?.fieldNo;
    final f = fno == null ? null : d.field(fno);
    final chart = f == null ? null : ref.watch(logChartProvider((id, f.fieldNo, _range)));
    final newest = d.entries.reversed.take(3).toList();
    final counts = photoCountsOf(d.photos);
    final photoField = d.ofType(FieldType.photo);
    final withPhotos = d.photos;
    final pair = [for (final p in withPhotos) if (p.fieldNo == photoField?.fieldNo) p];
    String? hero, heroUnit, change;
    if (f != null) {
      for (final e in d.entries.reversed) {
        final x = f.type == FieldType.calculated ? d.calc.at(f.fieldNo, e.id) : e.value(f.fieldNo)?.num;
        if (x == null) continue;
        final shown = f.type == FieldType.calculated ? x : toShown(f, x, sys);
        hero = f.type == FieldType.duration ? formatDuration(shown) : formatNumber(shown, decimals: f.config.decimals);
        heroUnit = f.type == FieldType.calculated ? f.unit : shownUnit(f, sys);
        break;
      }
      if (chart != null && chart.vals.length > 1) {
        change = '${formatDelta(f, chart.vals.last - chart.vals.first)}${chart.unit == null ? '' : ' ${chart.unit}'} since ${formatDay(chart.days.first, year: false)}';
      }
    }
    void openEntry(int eid) => context.push('/tracker/$id/entry/$eid');
    return DetailPage(
      gap: 28,
      bottom: AppButton(label: 'Log entry', icon: Icons.add_rounded, fullWidth: true, onPressed: () => context.push('/tracker/$id/log')),
      children: [
        if (d.entries.isEmpty)
          const SizedBox(height: 280, child: EmptyState(title: 'Nothing logged yet', message: 'Your first entry starts the chart.'))
        else if (f != null) ...[
          BigNumber(value: hero ?? '–', label: '${f.label} · latest', unit: heroUnit, sub: change, size: 48),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (charts.length > 1)
              Padding(
                padding: const EdgeInsets.only(bottom: LachesisSpace.md),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  clipBehavior: Clip.none,
                  child: Row(children: [
                    for (final cf in charts)
                      Padding(padding: const EdgeInsets.only(right: LachesisSpace.sm), child: LachesisChip(label: cf.label, selected: cf.fieldNo == f.fieldNo, onTap: () => setState(() => _field = cf.fieldNo))),
                  ]),
                ),
              ),
            SegmentedToggle<int>(options: [for (final r in _ranges) (r.$1, r.$2)], selected: _range, onChanged: (v) => setState(() => _range = v)),
            const SizedBox(height: LachesisSpace.md),
            LachesisCard(
              padding: const EdgeInsets.fromLTRB(8, 16, 8, 12),
              child: chart == null
                  ? SizedBox(height: 150, child: Center(child: Text('No values in this range', style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant))))
                  : SizedBox(height: 150, child: _LineChart(key: ValueKey((f.fieldNo, _range)), data: chart)),
            ),
            if (chart != null) ...[
              const SizedBox(height: LachesisSpace.md),
              LachesisCard(
                padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.lg, vertical: 4),
                child: Column(children: [
                  StatRow(label: 'Average', value: _fmt(chart, chart.sum / chart.total)),
                  StatRow(label: 'Lowest', value: _fmt(chart, chart.low)),
                  StatRow(label: 'Highest', value: _fmt(chart, chart.high)),
                  StatRow(label: 'Entries', value: '${chart.total}'),
                ]),
              ),
            ],
          ]),
        ],
        if (photoField != null && pair.length > 1)
          sec(
            'Photo compare',
            LachesisCard(
              onTap: () => context.push('/tracker/$id/compare?field=${photoField.fieldNo}'),
              child: Row(children: [
                for (final (i, p) in [pair.last, pair.first].indexed) ...[
                  if (i == 1) const SizedBox(width: LachesisSpace.sm),
                  Expanded(child: ClipRRect(borderRadius: LachesisShape.mediumR, child: SizedBox(height: 120, child: PhotoImage(p, size: 160)))),
                ],
              ]),
            ),
            action: 'Open',
            onAction: () => context.push('/tracker/$id/compare?field=${photoField.fieldNo}'),
          ),
        if (withPhotos.isNotEmpty) sec('Photos', PhotoStrip(withPhotos.take(12).toList(), onTap: (p) => openPhotos(context, withPhotos, p))),
        if (newest.isNotEmpty)
          sec(
            'Entries',
            LachesisGroup(children: [
              for (final e in newest)
                LachesisRow(key: ValueKey(e.id), title: entryTitle(e, today), subtitle: entryLine(d.fields, e, d.calc, sys), trailing: entryMarks(context, photos: counts[e.id] ?? 0, note: hasNote(d.fields, e)), chevron: true, onTap: () => openEntry(e.id)),
            ]),
            action: 'See all',
            onAction: () => context.push('/tracker/$id/entries'),
          ),
      ],
    );
  }

}

String _fmt(ChartData c, double v) => c.isDuration ? formatDuration(v) : '${formatNumber(v, decimals: c.decimals)}${c.unit == null ? '' : ' ${c.unit}'}';

class _LineChart extends StatelessWidget {
  const _LineChart({required this.data, super.key});
  final ChartData data;

  @override
  Widget build(BuildContext context) {
    final ts = MediaQuery.textScalerOf(context);
    final left = ts.scale(28) + 12, bottom = ts.scale(16) + 6;
    final maxX = data.spots.last.x == 0 ? 1.0 : data.spots.last.x, span = data.maxY - data.minY;
    // The plot box fl_chart draws into: the axis titles on the left and bottom, 8 dp for the last dot on the right.
    Offset at(int i, Size s) => Offset(left + data.spots[i].x / maxX * (s.width - 8 - left), span <= 0 ? 0 : (data.maxY - data.vals[i]) / span * (s.height - bottom));
    return ChartTouch(
      count: data.spots.length,
      titleOf: (i) => formatDay(data.days[i], weekday: true, year: false),
      valueOf: (i) => _fmt(data, data.vals[i]),
      rectOf: (i, s) => Rect.fromLTWH(at(i, s).dx - 12, at(i, s).dy, 24, 24),
      hitTest: (p, s) {
        int? best;
        var bd = double.infinity;
        for (var i = 0; i < data.spots.length; i++) {
          final d = (at(i, s).dx - p.dx).abs();
          if (d < bd) (bd = d, best = i);
        }
        return bd <= 28 ? best : null;
      },
      builder: _chart,
    );
  }

  Widget _chart(BuildContext context, int? sel) {
    final c = context.scheme;
    final colors = context.colors;
    final label = LachesisType.small.copyWith(color: c.onSurfaceVariant, fontFeatures: tabular);
    final maxX = data.spots.last.x;
    final iv = niceStep(data.maxY - data.minY, isDuration: data.isDuration);
    return RepaintBoundary(
      child: ChartDrawIn(
        kind: ChartKind.line,
        builder: (context, p) => LayoutBuilder(
          builder: (context, box) => ClipRect(
            child: Align(
              alignment: Alignment.centerLeft,
              widthFactor: p.t.clamp(0.001, 1.0),
              child: SizedBox(
                width: box.maxWidth,
                // Room for the last dot.
                child: Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: LineChart(
                  duration: Duration.zero,
                  LineChartData(
                    minY: data.minY,
                    maxY: data.maxY,
                    minX: 0,
                    maxX: maxX == 0 ? 1 : maxX,
                    gridData: FlGridData(
                      drawVerticalLine: false,
                      horizontalInterval: iv,
                      getDrawingHorizontalLine: (_) => FlLine(color: c.outlineVariant, strokeWidth: 1, dashArray: [4, 4]),
                    ),
                    borderData: FlBorderData(show: false),
                    titlesData: FlTitlesData(
                      topTitles: const AxisTitles(),
                      rightTitles: const AxisTitles(),
                      leftTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: MediaQuery.textScalerOf(context).scale(28) + 12,
                          interval: iv,
                          minIncluded: false,
                          maxIncluded: false,
                          getTitlesWidget: (v, m) => SideTitleWidget(
                            meta: m,
                            child: Text(data.isDuration ? formatDuration(v) : formatNumber(v, decimals: iv >= 1 ? 0 : (iv >= 0.1 ? 1 : 2)), style: label, maxLines: 1),
                          ),
                        ),
                      ),
                      bottomTitles: AxisTitles(
                        sideTitles: SideTitles(
                          showTitles: true,
                          reservedSize: MediaQuery.textScalerOf(context).scale(16) + 6,
                          interval: maxX == 0 ? 1 : maxX / 2,
                          getTitlesWidget: (v, m) {
                            if (maxX == 0 && v > 0) return const SizedBox.shrink(); // one day, one label
                            final i = data.spots.indexWhere((s) => s.x >= v - 0.01);
                            final day = data.days[i < 0 ? data.days.length - 1 : i];
                            return SideTitleWidget(meta: m, fitInside: SideTitleFitInsideData.fromTitleMeta(m, distanceFromEdge: 0), child: Text(formatDay(day, year: false), style: label));
                          },
                        ),
                      ),
                    ),
                    lineTouchData: const LineTouchData(enabled: false),
                    extraLinesData: ExtraLinesData(verticalLines: [if (sel != null) VerticalLine(x: data.spots[sel].x, color: c.outline, strokeWidth: 1)]),
                    lineBarsData: [
                      LineChartBarData(
                        spots: data.spots,
                        isCurved: false,
                        barWidth: 2,
                        color: c.primary,
                        isStrokeJoinRound: true,
                        isStrokeCapRound: true,
                        belowBarData: BarAreaData(show: true, color: colors.chartArea),
                        dotData: FlDotData(
                          checkToShowDot: (s, b) => s == b.spots.last || (sel != null && s == b.spots[sel]),
                          getDotPainter: (s, pct, b, i) => FlDotCirclePainter(radius: 5, color: s == b.spots.last ? c.tertiary : c.primary, strokeWidth: 2, strokeColor: c.surfaceContainer),
                        ),
                      ),
                    ],
                  ),
                ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
