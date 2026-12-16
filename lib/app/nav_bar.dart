import 'package:flutter/material.dart';

import '../core/motion/motion.dart';
import '../core/theme/app_theme.dart';
import '../shared/widgets/nav_glyphs.dart';

class NavDestination {
  const NavDestination(this.kind, this.label);

  final NavGlyphKind kind;
  final String label;
}

/// Home, Trackers, Calendar, Insights, More. No FAB, no centre button.
const List<NavDestination> kDestinations = <NavDestination>[
  NavDestination(NavGlyphKind.home, 'Home'),
  NavDestination(NavGlyphKind.trackers, 'Trackers'),
  NavDestination(NavGlyphKind.calendar, 'Calendar'),
  NavDestination(NavGlyphKind.insights, 'Insights'),
  NavDestination(NavGlyphKind.more, 'More'),
];

/// Kuber's pill: 56 high, 8 dp padding, as wide as its items. Items are 40 wide
/// with 2 between them; the selected one adds its label. One indicator slides
/// between them. The shell centres it, 22 dp from the bottom (lifted on a
/// 3-button bar, see `navBarBottom`).
class LachesisNavBar extends StatelessWidget {
  const LachesisNavBar({required this.index, required this.onSelect, super.key});

  final int index;
  final ValueChanged<int> onSelect;

  static final TextStyle _label = LachesisType.titleSmall;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    // Under a large text scale the labels drop and the glyphs stay.
    final TextScaler scaler = MediaQuery.textScalerOf(context);
    final bool labels = scaler.scale(14) <= 21;
    double extra = 0;
    if (labels) {
      final TextPainter tp = TextPainter(
        text: TextSpan(text: kDestinations[index].label, style: _label),
        maxLines: 1,
        textScaler: scaler,
        textDirection: Directionality.of(context),
      )..layout();
      extra = tp.width + 17; // 3 before, 8 to the label, 6 after
      tp.dispose();
    }
    final double left = index * 42.0;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.sm),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: LachesisShape.fullR,
          border: Border.all(color: c.outlineVariant),
        ),
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: _Indicator(left: left, right: left + 40 + extra, color: c.secondaryContainer, destination: index),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 2,
              children: <Widget>[
                for (int i = 0; i < kDestinations.length; i++)
                  _NavItem(
                    destination: kDestinations[i],
                    selected: i == index,
                    showLabel: labels,
                    onTap: () {
                      if (i != index) LachesisHaptics.tick();
                      onSelect(i);
                    },
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// The pill behind the selected item. The edge on the side it moves toward is
/// on springFast, the other on springDefault, so it stretches on the way. Off:
/// it cross-fades.
class _Indicator extends StatefulWidget {
  const _Indicator({required this.left, required this.right, required this.color, required this.destination});

  final double left, right;
  final Color color;
  final int destination;

  @override
  State<_Indicator> createState() => _IndicatorState();
}

class _IndicatorState extends State<_Indicator> with TickerProviderStateMixin {
  late final AnimationController _l = AnimationController.unbounded(vsync: this, value: widget.left);
  late final AnimationController _r = AnimationController.unbounded(vsync: this, value: widget.right);

  @override
  void didUpdateWidget(_Indicator old) {
    super.didUpdateWidget(old);
    if (old.left == widget.left && old.right == widget.right) return;
    final MotionLevel level = LachesisMotion.levelOf(context);
    if (level == MotionLevel.off) {
      _l.value = widget.left;
      _r.value = widget.right;
      return;
    }
    final bool toRight = widget.left > old.left;
    final fast = LachesisMotion.spatial(level, LachesisMotion.springFast);
    final slow = LachesisMotion.spatial(level, LachesisMotion.springDefault);
    _l.springTo(widget.left, toRight ? slow : fast);
    _r.springTo(widget.right, toRight ? fast : slow);
  }

  @override
  void dispose() {
    _l.dispose();
    _r.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (LachesisMotion.levelOf(context) == MotionLevel.off) {
      return AnimatedSwitcher(
        duration: LachesisMotion.fxInstant,
        child: CustomPaint(
          key: ValueKey<int>(widget.destination),
          size: Size.infinite,
          painter: _IndicatorPainter(AlwaysStoppedAnimation<double>(widget.left), AlwaysStoppedAnimation<double>(widget.right), widget.color),
        ),
      );
    }
    return RepaintBoundary(child: CustomPaint(painter: _IndicatorPainter(_l, _r, widget.color)));
  }
}

class _IndicatorPainter extends CustomPainter {
  _IndicatorPainter(this.l, this.r, this.color) : super(repaint: Listenable.merge(<Listenable>[l, r]));
  final Animation<double> l, r;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (r.value <= l.value) return;
    final double top = (size.height - 40) / 2;
    canvas.drawRRect(RRect.fromLTRBR(l.value, top, r.value, top + 40, const Radius.circular(20)), Paint()..color = color);
  }

  @override
  bool shouldRepaint(_IndicatorPainter o) => o.color != color || o.l != l || o.r != r;
}

class _NavItem extends StatefulWidget {
  const _NavItem({required this.destination, required this.selected, required this.showLabel, required this.onTap});

  final NavDestination destination;
  final bool selected;
  final bool showLabel;
  final VoidCallback onTap;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final MotionLevel level = LachesisMotion.levelOf(context);
    final bool off = level == MotionLevel.off;
    final bool selected = widget.selected;
    final Color fg = selected ? c.onSecondaryContainer : c.onSurfaceVariant;
    final SpringCurve curve = LachesisMotion.spatialCurve(level, LachesisMotion.defaultCurve);

    return Semantics(
      button: true,
      selected: selected,
      label: widget.destination.label,
      excludeSemantics: true,
      onTap: widget.onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        child: SizedBox(
          height: 54,
          child: Center(
            widthFactor: 1,
            // Label width 0 to auto on springDefault (clamped); the paddings
            // and the fill follow it.
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: selected && widget.showLabel ? 1.0 : 0.0),
              duration: off ? Duration.zero : curve.clamped.settle,
              curve: curve.clamped,
              builder: (BuildContext context, double t, Widget? _) => AnimatedScale(
                scale: _pressed && !off ? 0.92 : 1,
                duration: LachesisMotion.fastCurve.settle,
                curve: LachesisMotion.fastCurve,
                child: SizedBox(
                  height: 40,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      SizedBox(width: 8 + 3 * t),
                      SizedBox(
                        width: 24,
                        height: 24,
                        child: Center(
                          child: NavGlyph(
                            widget.destination.kind,
                            color: fg,
                            background: selected ? c.secondaryContainer : c.surface,
                            selected: selected,
                          ),
                        ),
                      ),
                      if (t > 0.001)
                        ClipRect(
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            widthFactor: t,
                            child: Opacity(
                              opacity: t,
                              child: Padding(
                                padding: const EdgeInsets.only(left: LachesisSpace.sm),
                                child: Text(
                                  widget.destination.label,
                                  maxLines: 1,
                                  softWrap: false,
                                  style: LachesisNavBar._label.copyWith(color: fg),
                                ),
                              ),
                            ),
                          ),
                        ),
                      SizedBox(width: 8 + 6 * t),
                    ],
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
