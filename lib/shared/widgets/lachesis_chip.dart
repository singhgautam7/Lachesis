import 'package:flutter/material.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/app_theme.dart';

/// Selected squircle radius of a single-choice group (Kuber button group).
const double kSelectedRadius = 12;

/// Kuber's `kuberPressedLayer`: a 10% state layer while pressed, nothing else.
WidgetStateProperty<Color?> pressedLayer(ColorScheme c) =>
    WidgetStateProperty.resolveWith((Set<WidgetState> s) => s.contains(WidgetState.pressed) ? c.onSurface.withValues(alpha: 0.1) : null);

/// Duration of the fill and shape of a selection change at [level].
Duration selectDuration(MotionLevel level) => level == MotionLevel.off ? Duration.zero : LachesisMotion.fxFast;

/// A synonym chip on the card, or a filter chip (Kuber's `KuberChip`).
///
/// Unselected: a stadium with a 1dp outline and no fill. Selected: a 12dp
/// squircle with the selected-container fill and a transparent border. The
/// shape follows the selection (not the press) on the fast spring at
/// Expressive, the subtle spring at Subtle, at once at Off; fill and border
/// fade on `fxFast`. Press is a scale only. [selected] null is a tap-only
/// chip: it looks unselected. 32dp tall, with a 48dp tall hit region when
/// it has an [onTap]. A changed selection plays the tick.
class LachesisChip extends StatelessWidget {
  const LachesisChip({
    required this.label,
    this.onTap,
    this.selected,
    this.count,
    this.showCountWhenSelectedOnly = false,
    this.trailing,
    this.showCheck = true,
    super.key,
  });

  final String label;
  final VoidCallback? onTap;
  final bool? selected;
  final int? count;
  final bool showCountWhenSelectedOnly;
  final Widget? trailing;

  /// `runSpacing` for a wrap of tappable chips. Each is 32dp drawn in a 48dp
  /// tall hit region, so this is what leaves `LachesisSpace.sm` between the pills, the
  /// same as beside them.
  static const double runSpacing = LachesisSpace.sm - (LachesisSpace.tapTarget - 32);

  /// A check that grows 0 to 18dp on the selected chip (springStandard).
  final bool showCheck;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final MotionLevel level = LachesisMotion.levelOf(context);
    final bool sel = selected ?? false;
    final bool off = level == MotionLevel.off;
    final bool showCount = count != null && (!showCountWhenSelectedOnly || sel);
    final SpringCurve shapeC = LachesisMotion.spatialCurve(level, LachesisMotion.fastCurve);
    final SpringCurve checkC = LachesisMotion.spatialCurve(level, LachesisMotion.standardCurve);
    final Duration fade = off ? LachesisMotion.fxInstant : LachesisMotion.fxFast;
    final bool tappable = onTap != null;

    Widget body(double k) => Container(
      constraints: const BoxConstraints(minHeight: 32),
      padding: EdgeInsets.symmetric(horizontal: LachesisSpace.lg - (showCheck ? 4 * k : 0)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (showCheck)
            ClipRect(
              child: Align(
                alignment: Alignment.centerLeft,
                widthFactor: k,
                child: Opacity(
                  opacity: k.clamp(0.0, 1.0),
                  child: Padding(
                    padding: const EdgeInsets.only(right: LachesisSpace.sm),
                    child: Icon(Icons.check_rounded, size: 18, color: c.onSecondaryContainer),
                  ),
                ),
              ),
            ),
          AnimatedWeight(
            label,
            isActive: sel,
            rest: 500,
            active: 650,
            restColor: c.onSurfaceVariant,
            style: LachesisType.titleSmall.copyWith(color: c.onSecondaryContainer),
          ),
          if (count != null)
            // Grows and shrinks with the selection: popping it in and out
            // moved every chip after this one in a single frame.
            TweenAnimationBuilder<double>(
              tween: Tween<double>(end: showCount ? 1 : 0),
              duration: off ? Duration.zero : LachesisMotion.standardCurve.settle,
              curve: LachesisMotion.standardCurve.clamped,
              builder: (BuildContext context, double k, Widget? child) => k == 0
                  ? const SizedBox.shrink()
                  : ClipRect(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        widthFactor: k,
                        child: Opacity(opacity: k, child: child),
                      ),
                    ),
              child: Padding(
                padding: const EdgeInsets.only(left: 6),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
                  decoration: BoxDecoration(color: sel ? c.surface : c.surfaceContainerHigh, borderRadius: LachesisShape.fullR),
                  child: Text(
                    '$count',
                    style: LachesisType.small.copyWith(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: sel ? c.onSecondaryContainer : c.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          if (trailing != null) ...<Widget>[const SizedBox(width: 6), trailing!],
        ],
      ),
    );

    Widget chip = Pressable(
      kind: PressKind.chip,
      enabled: tappable,
      morphCorners: false,
      haptic: false,
      builder: (BuildContext context, double _, double _) => TweenAnimationBuilder<double>(
        tween: Tween<double>(end: sel ? 1 : 0),
        duration: off ? Duration.zero : shapeC.settle,
        curve: shapeC.clamped,
        builder: (BuildContext context, double sq, Widget? child) => TweenAnimationBuilder<Color?>(
          // Not Colors.transparent: that is black at alpha 0, and the fade from it
          // went through dark grey.
          tween: ColorTween(end: c.secondaryContainer.withValues(alpha: sel ? 1 : 0)),
          duration: fade,
          curve: LachesisMotion.curveEffects,
          builder: (BuildContext context, Color? fill, Widget? child) => Material(
            color: fill,
            animationDuration: Duration.zero,
            shape: _chipShape(sq, c.outlineVariant, sel),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              // The scale and the fill fade are the feedback. The theme's ink
              // sparkle stayed over the new fill for about a second and read
              // as a flicker.
              splashFactory: NoSplash.splashFactory,
              overlayColor: pressedLayer(c),
              onTap: tappable
                  ? () {
                      if (!sel) LachesisHaptics.tick();
                      onTap!();
                    }
                  : null,
              child: child,
            ),
          ),
          child: child,
        ),
        child: showCheck
            ? TweenAnimationBuilder<double>(
                tween: Tween<double>(end: sel ? 1 : 0),
                duration: off ? Duration.zero : checkC.settle,
                curve: checkC.clamped,
                builder: (BuildContext context, double k, Widget? _) => body(k),
              )
            : body(0),
      ),
    );
    if (tappable) {
      // The chip is 32dp; the hit region is 48dp tall.
      chip = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (!sel) LachesisHaptics.tick();
          onTap!();
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: LachesisSpace.tapTarget),
          child: Center(widthFactor: 1, child: chip),
        ),
      );
    }
    return Semantics(button: tappable, selected: sel, child: chip);
  }
}

/// Unselected: a stadium with a 1dp outline; selected: a 12dp squircle with a
/// transparent border; in between the two morph.
OutlinedBorder _chipShape(double t, Color outline, bool selected) {
  final StadiumBorder pill = StadiumBorder(side: BorderSide(color: outline));
  final RoundedRectangleBorder squircle = RoundedRectangleBorder(
    borderRadius: LachesisShape.mediumR,
    side: BorderSide(color: selected ? outline.withValues(alpha: 0) : outline),
  );
  if (t <= 0) return pill;
  if (t >= 1) return squircle;
  return ShapeBorder.lerp(pill, squircle, t)! as OutlinedBorder;
}
