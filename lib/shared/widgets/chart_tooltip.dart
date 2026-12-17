import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';

const double kTooltipGap = 12;
const double kTooltipEdge = 8;
const double kTooltipPointerInset = 18;
const double kTooltipPointer = 12;
const _tabular = <FontFeature>[FontFeature.tabularFigures()];

/// Where the tooltip goes, in chart-local coordinates. Pure, so it is tested without a widget tree.
@immutable
class TooltipPlacement {
  const TooltipPlacement({required this.left, required this.top, required this.flipped, required this.pointerX});
  final double left, top, pointerX;

  /// Below the chart with the pointer on top.
  final bool flipped;
}

/// The card sits [kTooltipGap] above [anchor] (the bar top or the point), centred on it, clamped [kTooltipEdge]
/// from both screen edges, the pointer staying on the anchor. Flipped below the chart ([chartHeight] + 8)
/// when its top would pass [viewportTop]. [chartGlobal] is the chart's top-left on screen.
TooltipPlacement placeTooltip({
  required Offset anchor,
  required Size tip,
  required Offset chartGlobal,
  required double chartHeight,
  required double screenWidth,
  required double viewportTop,
}) {
  final aboveTop = anchor.dy - kTooltipGap - tip.height;
  final flipped = chartGlobal.dy + aboveTop < viewportTop;
  final minLeft = kTooltipEdge - chartGlobal.dx;
  final maxLeft = screenWidth - kTooltipEdge - chartGlobal.dx - tip.width;
  final left = maxLeft < minLeft ? minLeft : (anchor.dx - tip.width / 2).clamp(minLeft, maxLeft).toDouble();
  final px = (anchor.dx - left).clamp(math.min(kTooltipPointerInset, tip.width / 2), math.max(tip.width - kTooltipPointerInset, tip.width / 2)).toDouble();
  return TooltipPlacement(left: left, top: flipped ? chartHeight + 8 : aboveTop, flipped: flipped, pointerX: px);
}

/// The one tooltip card for every chart: inverseSurface, 16 dp corners, a 12 dp pointer. [title] is the x value, [value] the y value.
class ChartTooltipCard extends StatelessWidget {
  const ChartTooltipCard({required this.title, required this.value, this.pointerX = 0, this.flipped = false, super.key});
  final String title, value;
  final double pointerX;
  final bool flipped;

  static const _pad = EdgeInsets.fromLTRB(14, 12, 14, 10);

  static TextStyle titleStyle(ColorScheme c) => LachesisType.small.copyWith(color: c.onInverseSurface.withValues(alpha: .8), fontFeatures: _tabular);
  static TextStyle valueStyle(ColorScheme c) => LachesisType.titleSmall.copyWith(color: c.onInverseSurface, fontFeatures: _tabular);

  /// The card's size, from the same styles and the text scale in [context].
  static Size measure(BuildContext context, String title, String value, {double maxWidth = 320}) {
    final c = Theme.of(context).colorScheme;
    final ts = MediaQuery.textScalerOf(context);
    Size of(String t, TextStyle s) => (TextPainter(text: TextSpan(text: t, style: s), textDirection: TextDirection.ltr, textScaler: ts, maxLines: 1)..layout()).size;
    final a = of(title, titleStyle(c)), b = of(value, valueStyle(c));
    return Size(math.min(maxWidth, math.max(a.width, b.width).ceilToDouble() + _pad.horizontal), a.height + b.height + 4 + _pad.vertical);
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Semantics(
      container: true,
      label: '$title: $value',
      excludeSemantics: true,
      child: Stack(clipBehavior: Clip.none, children: [
        DecoratedBox(
          decoration: BoxDecoration(color: c.inverseSurface, borderRadius: BorderRadius.circular(LachesisShape.large)),
          child: Padding(
            padding: _pad,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: titleStyle(c)),
              const SizedBox(height: 4),
              Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: valueStyle(c)),
            ]),
          ),
        ),
        Positioned(
          left: pointerX - kTooltipPointer / 2,
          top: flipped ? -5 : null,
          bottom: flipped ? null : -5,
          child: Transform.rotate(
            angle: math.pi / 4,
            child: Container(width: kTooltipPointer, height: kTooltipPointer, decoration: BoxDecoration(color: c.inverseSurface, borderRadius: BorderRadius.circular(2))),
          ),
        ),
      ]),
    );
  }
}

/// Touch for a chart. Tap an item to select it (tap again, or tap outside, to clear); long press and drag to scrub
/// with a tick on each new item. [builder] draws the chart and gets the selected index so it can dim the rest.
/// [rectOf] is an item's cell in the chart's own box; the tooltip points at its top centre.
class ChartTouch extends StatefulWidget {
  const ChartTouch({required this.count, required this.rectOf, required this.titleOf, required this.valueOf, required this.builder, this.hitTest, super.key});
  final int count;
  final Rect Function(int i, Size size) rectOf;
  final String Function(int i) titleOf, valueOf;
  final Widget Function(BuildContext context, int? selected) builder;

  /// Replaces the default hit test (the item whose column or cell holds the touch).
  final int? Function(Offset p, Size size)? hitTest;

  @override
  State<ChartTouch> createState() => _ChartTouchState();
}

class _ChartTouchState extends State<ChartTouch> {
  final _link = LayerLink();
  final _portal = OverlayPortalController();
  final _box = GlobalKey();
  int? _sel;
  TooltipPlacement? _place;
  Size _tip = Size.zero;

  Size get _size => (_box.currentContext!.findRenderObject()! as RenderBox).size;

  int? _hit(Offset p) {
    final s = _size;
    if (widget.hitTest != null) return widget.hitTest!(p, s);
    for (var i = 0; i < widget.count; i++) {
      final r = widget.rectOf(i, s);
      // Columns count the whole height, so a short bar is still easy to hit.
      if (p.dx >= r.left && p.dx < r.right && p.dy >= 0 && p.dy <= s.height) return i;
    }
    return null;
  }

  bool _again = false; // the touch went down on the bar already shown

  void _select(int? i, {bool tick = false}) {
    if (i == _sel) return;
    if (i == null) {
      setState(() => _sel = null);
      _portal.hide();
      return;
    }
    final box = _box.currentContext!.findRenderObject()! as RenderBox, s = box.size;
    _tip = ChartTooltipCard.measure(context, widget.titleOf(i), widget.valueOf(i), maxWidth: MediaQuery.sizeOf(context).width - 2 * kTooltipEdge);
    final vp = Scrollable.maybeOf(context)?.context.findRenderObject();
    final top = vp is RenderBox && vp.attached ? vp.localToGlobal(Offset.zero).dy : MediaQuery.paddingOf(context).top;
    _place = placeTooltip(anchor: widget.rectOf(i, s).topCenter, tip: _tip, chartGlobal: box.localToGlobal(Offset.zero), chartHeight: s.height, screenWidth: MediaQuery.sizeOf(context).width, viewportTop: top);
    if (tick) LachesisHaptics.tick();
    setState(() => _sel = i);
    _portal.show();
  }

  @override
  void didUpdateWidget(ChartTouch old) {
    super.didUpdateWidget(old);
    if (_sel != null && (old.count != widget.count || _sel! >= widget.count)) {
      _sel = null;
      WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? _portal.hide() : null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sel = _sel;
    final off = LachesisMotion.levelOf(context) == MotionLevel.off;
    final nav = MediaQuery.accessibleNavigationOf(context);
    return OverlayPortal(
      controller: _portal,
      overlayChildBuilder: (_) {
        final p = _place;
        if (sel == null || p == null) return const SizedBox.shrink();
        return Align(
          alignment: Alignment.topLeft,
          child: CompositedTransformFollower(
            link: _link,
            showWhenUnlinked: false,
            offset: Offset(p.left, p.top),
            child: IgnorePointer(
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: off ? Duration.zero : LachesisMotion.fxFast,
                curve: Curves.easeOut,
                builder: (_, t, child) => Opacity(opacity: t, child: Transform.scale(scale: .92 + .08 * t, alignment: p.flipped ? Alignment.topCenter : Alignment.bottomCenter, child: child)),
                child: SizedBox(width: _tip.width, child: ChartTooltipCard(title: widget.titleOf(sel), value: widget.valueOf(sel), pointerX: p.pointerX, flipped: p.flipped)),
              ),
            ),
          ),
        );
      },
      child: TapRegion(
        onTapOutside: (_) => _select(null),
        child: CompositedTransformTarget(
          link: _link,
          child: GestureDetector(
            key: _box,
            behavior: HitTestBehavior.opaque,
            // The tooltip shows on touch and follows the finger along the chart without lifting it
            // (a sideways slide; up and down still scroll the page). A tap on the shown one hides it.
            onTapDown: (d) {
              final i = _hit(d.localPosition);
              _again = i != null && i == _sel;
              _select(i ?? _sel);
            },
            onTapUp: (_) {
              if (_again) _select(null);
            },
            onHorizontalDragStart: (d) => _select(_hit(d.localPosition) ?? _sel, tick: true),
            onHorizontalDragUpdate: (d) => _select(_hit(d.localPosition) ?? _sel, tick: true),
            onLongPressStart: (d) => _select(_hit(d.localPosition) ?? _sel, tick: true),
            onLongPressMoveUpdate: (d) => _select(_hit(d.localPosition) ?? _sel, tick: true),
            child: Stack(children: [
              widget.builder(context, sel),
              if (nav)
                LayoutBuilder(builder: (_, c) => Stack(children: [
                  for (var i = 0; i < widget.count && i < 60; i++)
                    Positioned.fromRect(rect: widget.rectOf(i, c.biggest), child: Semantics(label: '${widget.titleOf(i)}: ${widget.valueOf(i)}', onTap: () => _select(i))),
                ])),
            ]),
          ),
        ),
      ),
    );
  }
}
