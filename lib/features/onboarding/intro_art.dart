import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/widgets.dart';

/// Plays 0 to 1 once each time [active] turns true, then rests. With reduced motion it is
/// simply finished. Decoration: the words under it say the same.
class _Scene extends StatefulWidget {
  const _Scene({required this.active, required this.duration, required this.builder});

  final bool active;
  final Duration duration;
  final Widget Function(BuildContext context, double t) builder;

  @override
  State<_Scene> createState() => _SceneState();
}

class _SceneState extends State<_Scene> with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: widget.duration);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _play();
  }

  @override
  void didUpdateWidget(_Scene old) {
    super.didUpdateWidget(old);
    if (widget.active != old.active) {
      if (widget.active) _c.value = 0;
      _play();
    }
  }

  void _play() {
    if (LachesisMotion.levelOf(context) != MotionLevel.expressive) {
      _c.value = 1;
    } else if (widget.active && _c.value == 0) {
      _c.forward();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: AnimatedBuilder(animation: _c, builder: (context, _) => widget.builder(context, _c.value)),
    ),
  );
}

/// The part of [t] between [a] and [b], as 0 to 1.
double _part(double t, double a, double b, [Curve curve = Curves.easeOutCubic]) => curve.transform(((t - a) / (b - a)).clamp(0.0, 1.0));

/// Page 1: a weight chart draws itself and lands on today's mark.
class ChartArt extends StatelessWidget {
  const ChartArt({required this.active, super.key});

  final bool active;

  static const _values = [75.5, 75.1, 75.3, 74.6, 74.2, 74.4, 73.9, 73.1, 72.9, 72.4];

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    return _Scene(
      active: active,
      duration: const Duration(milliseconds: 1700),
      builder: (context, t) {
        final line = _part(t, 0.08, 0.8, Curves.easeInOutCubic);
        final value = _values.first + (_values.last - _values.first) * line;
        return LachesisCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const TrackerTile(icon: 'monitor_weight', color: 'green', size: 32),
                const SizedBox(width: LachesisSpace.md),
                Expanded(child: Text('Weight', style: LachesisType.title.copyWith(color: c.onSurface))),
                Text.rich(TextSpan(children: [
                  TextSpan(text: value.toStringAsFixed(1), style: LachesisType.hero(28).copyWith(color: c.onSurface)),
                  TextSpan(text: ' kg', style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant)),
                ])),
              ]),
              const SizedBox(height: LachesisSpace.lg),
              SizedBox(
                height: 132,
                width: double.infinity,
                child: CustomPaint(
                  painter: _ChartPainter(
                    values: _values,
                    line: line,
                    mark: _part(t, 0.78, 1, Curves.easeOutBack),
                    color: c.primary,
                    area: context.colors.chartArea,
                    markColor: c.tertiary,
                    grid: c.outlineVariant,
                    ring: c.surfaceContainer,
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ChartPainter extends CustomPainter {
  _ChartPainter({
    required this.values,
    required this.line,
    required this.mark,
    required this.color,
    required this.area,
    required this.markColor,
    required this.grid,
    required this.ring,
  });

  final List<double> values;
  final double line, mark;
  final Color color, area, markColor, grid, ring;

  @override
  void paint(Canvas canvas, Size size) {
    final lo = values.reduce(math.min), hi = values.reduce(math.max);
    const pad = 12.0;
    Offset at(int i) => Offset(
      pad + (size.width - pad * 2) * i / (values.length - 1),
      pad + (size.height - pad * 2) * (hi - values[i]) / (hi - lo),
    );
    final rule = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i < 4; i++) {
      final y = pad + (size.height - pad * 2) * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), rule);
    }
    final path = Path()..moveTo(at(0).dx, at(0).dy);
    for (var i = 1; i < values.length; i++) {
      final a = at(i - 1), b = at(i), mid = (a.dx + b.dx) / 2;
      path.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }
    final metric = path.computeMetrics().first;
    final drawn = metric.extractPath(0, metric.length * line);
    final tip = metric.getTangentForOffset(metric.length * line)?.position ?? at(0);
    canvas.drawPath(
      Path.from(drawn)
        ..lineTo(tip.dx, size.height)
        ..lineTo(at(0).dx, size.height)
        ..close(),
      Paint()..color = area,
    );
    canvas.drawPath(
      drawn,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    if (mark > 0) {
      canvas.drawCircle(tip, 11 * mark, Paint()..color = ring);
      canvas.drawCircle(tip, 8 * mark, Paint()..color = markColor);
    }
  }

  @override
  bool shouldRepaint(_ChartPainter old) => old.line != line || old.mark != mark || old.color != color || old.ring != ring;
}

/// Page 2: visits light up on a calendar one by one, then the next one is marked.
class CalendarArt extends StatelessWidget {
  const CalendarArt({required this.active, super.key});

  final bool active;

  static const _columns = 12, _rows = 7;
  static const _visits = [9, 33, 59], _next = 82;

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    return _Scene(
      active: active,
      duration: const Duration(milliseconds: 2000),
      builder: (context, t) {
        // Days fill in order, so each visit waits for its turn.
        final today = _part(t, 0.1, 0.75, Curves.easeInOut) * 74;
        Widget cell(int i) {
          final visit = _visits.indexOf(i);
          final hit = visit >= 0 && today >= i ? _part(today, i.toDouble(), i + 9.0, Curves.easeOutBack) : 0.0;
          final next = i == _next ? _part(t, 0.8, 1, Curves.easeOutBack) : 0.0;
          final past = today >= i;
          return Center(
            child: Transform.scale(
              scale: 1 + 0.5 * math.max(hit, next),
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: Color.lerp(
                    past ? c.secondaryContainer : c.surfaceContainerHighest,
                    visit >= 0 ? c.primary : c.tertiary,
                    math.max(hit, next).clamp(0.0, 1.0),
                  ),
                  borderRadius: BorderRadius.circular(5),
                ),
              ),
            ),
          );
        }

        return LachesisCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                const TrackerTile(icon: 'content_cut', color: 'purple', size: 32),
                const SizedBox(width: LachesisSpace.md),
                Expanded(child: Text('Haircut', style: LachesisType.title.copyWith(color: c.onSurface))),
                Opacity(
                  opacity: _part(t, 0.8, 0.95),
                  child: Text('in 8 days', style: LachesisType.titleSmall.copyWith(color: c.tertiary)),
                ),
              ]),
              const SizedBox(height: LachesisSpace.lg),
              for (var r = 0; r < _rows; r++)
                SizedBox(
                  height: 22,
                  child: Row(children: [for (var k = 0; k < _columns; k++) Expanded(child: cell(r * _columns + k))]),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Page 3: glasses are tapped up to five while the days to a trip run down to twelve.
class CountArt extends StatelessWidget {
  const CountArt({required this.active, super.key});

  final bool active;

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    final big = LachesisType.hero(44).copyWith(color: c.onSurface);
    final small = LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant);
    return _Scene(
      active: active,
      duration: const Duration(milliseconds: 2200),
      builder: (context, t) {
        // Five taps: the button dips, then the glass count goes up.
        final taps = _part(t, 0.08, 0.85, Curves.linear) * 5;
        final glasses = taps.floor().clamp(0, 5);
        final beat = taps >= 5 ? 1.0 : taps - taps.floor();
        final dip = taps <= 0 || taps >= 5 ? 0.0 : math.sin((beat < 0.3 ? beat / 0.3 : 1.0) * math.pi);
        final run = _part(t, 0.1, 0.85, Curves.easeInOut);
        final days = (20 - 8 * run).round();
        Widget card(String icon, String color, String label, Widget number, Widget foot) => Expanded(
          child: LachesisCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  TrackerTile(icon: icon, color: color, size: 32),
                  const SizedBox(width: LachesisSpace.sm),
                  Expanded(
                    child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: LachesisType.titleSmall.copyWith(color: c.onSurface)),
                  ),
                ]),
                const SizedBox(height: LachesisSpace.md),
                number,
                const SizedBox(height: LachesisSpace.sm),
                SizedBox(height: 56, child: foot),
              ],
            ),
          ),
        );
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            card(
              'water_drop',
              'blue',
              'Water',
              Text.rich(TextSpan(children: [TextSpan(text: '$glasses', style: big), TextSpan(text: ' of 8', style: small)])),
              Align(
                alignment: Alignment.bottomRight,
                child: Transform.scale(
                  scale: 1 - 0.14 * dip,
                  child: Container(
                    width: 52,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: c.primary, borderRadius: BorderRadius.circular(26 - 12 * dip)),
                    child: Text('+1', style: LachesisType.title.copyWith(color: c.onPrimary)),
                  ),
                ),
              ),
            ),
            const SizedBox(width: LachesisSpace.md),
            card(
              'flight_takeoff',
              'teal',
              'Goa trip',
              Text.rich(TextSpan(children: [TextSpan(text: '$days', style: big), TextSpan(text: ' days', style: small)])),
              Align(
                alignment: Alignment.bottomLeft,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: LachesisSpace.lg),
                  child: LachesisProgress(percent: 20 + 40 * run, animate: false),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
