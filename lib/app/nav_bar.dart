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

/// The full-width pill: 56 high, 8 dp padding, full radius, `surface`, 1 dp
/// `outlineVariant`. The selected destination is a 40 dp pill in
/// `secondaryContainer` with its label; the others are 48 dp icon targets.
/// Places itself with the shell: 16 dp from the sides, 22 dp from the bottom
/// (lifted on a 3-button bar, see `navBarBottom`).
class LachesisNavBar extends StatelessWidget {
  const LachesisNavBar({required this.index, required this.onSelect, super.key});

  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    // Under a large text scale the labels drop and the glyphs stay.
    final bool labels = MediaQuery.textScalerOf(context).scale(14) <= 21;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      child: Container(
        height: 56,
        padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.sm, vertical: 3),
        decoration: BoxDecoration(
          color: c.surface,
          borderRadius: LachesisShape.fullR,
          border: Border.all(color: c.outlineVariant),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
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
      ),
    );
  }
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
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: LachesisSpace.tapTarget, minHeight: LachesisSpace.tapTarget),
          child: Center(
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
                child: Container(
                  height: 40,
                  decoration: BoxDecoration(
                    color: c.secondaryContainer.withValues(alpha: selected ? 1 : 0),
                    borderRadius: LachesisShape.fullR,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      SizedBox(width: 12 - t),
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
                                  style: LachesisType.titleSmall.copyWith(color: fg),
                                ),
                              ),
                            ),
                          ),
                        ),
                      SizedBox(width: 12 + 2 * t),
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
