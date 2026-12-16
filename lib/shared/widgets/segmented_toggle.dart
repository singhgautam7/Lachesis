import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/app_theme.dart';
import 'lachesis_chip.dart' show kSelectedRadius, pressedLayer, selectDuration;

/// Single-choice button group (Kuber's `KuberButtonGroup`): Cards/Table,
/// Words/Idioms, Light/Dark/System. Pills with 8dp gaps; the selected one is a
/// 12dp squircle in `primary` / `onPrimary`, the others `surfaceContainerHigh`.
/// Counts sit inside the label in `monoLabel`. Heights: 40, 34 [compact].
///
/// Expressive: the shape springs between pill and squircle; the pressed item
/// widens by [LachesisMotion.buttonGroupWiden] and squeezes its neighbours, corners go
/// to 8; the label weight eases 600 to 700. Subtle: the fill fades, the shape
/// and widths do not move. Off: instant. A changed selection plays the tick.
/// [showCheck] draws a check in on the selected item (default off; use it
/// only for fewer than 4 options).
class SegmentedToggle<T> extends StatefulWidget {
  const SegmentedToggle({
    required this.options,
    required this.selected,
    required this.onChanged,
    this.counts = const <Object?, int>{},
    this.compact = false,
    this.showCheck = false,
    super.key,
  });

  final List<(T, String)> options;
  final T selected;
  final ValueChanged<T> onChanged;
  final Map<Object?, int> counts;
  final bool compact;
  final bool showCheck;

  @override
  State<SegmentedToggle<T>> createState() => _SegmentedToggleState<T>();
}

class _SegmentedToggleState<T> extends State<SegmentedToggle<T>> with SingleTickerProviderStateMixin {
  static const double _gap = 4;
  final ValueNotifier<double> _v = ValueNotifier<double>(0);
  AnimationController? _c;
  int _pressed = -1; // stays set during the release so widths ease back
  bool _down = false;
  Offset? _downAt;

  AnimationController get _ctrl => _c ??= (AnimationController.unbounded(vsync: this)..addListener(() => _v.value = _c!.value));

  @override
  void dispose() {
    _c?.dispose();
    _v.dispose();
    super.dispose();
  }

  void _press(int i, PointerDownEvent e) {
    setState(() {
      _pressed = i;
      _down = true;
    });
    _downAt = e.position;
    final MotionLevel l = LachesisMotion.levelOf(context);
    if (l == MotionLevel.expressive) _ctrl.springTo(1, LachesisMotion.springFast);
  }

  void _release([PointerEvent? e]) {
    if (!_down) return;
    setState(() => _down = false);
    _downAt = null;
    if (LachesisMotion.levelOf(context) == MotionLevel.expressive) _ctrl.springTo(0, LachesisMotion.springDefault);
  }

  void _select(T v) {
    if (v == widget.selected) return;
    LachesisHaptics.tick();
    widget.onChanged(v);
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final MotionLevel level = LachesisMotion.levelOf(context);
    final bool expressive = level == MotionLevel.expressive;
    final int n = widget.options.length;
    final double height = widget.compact ? 34 : 40;
    final Curve checkCurve = LachesisMotion.spatialCurve(level, LachesisMotion.standardCurve).clamped;
    final Duration checkTime = level == MotionLevel.off
        ? Duration.zero
        : LachesisMotion.spatialCurve(level, LachesisMotion.standardCurve).settle;

    Widget item(int i, double flex) {
      final (T value, String label) = widget.options[i];
      final bool sel = value == widget.selected;
      final bool pressed = _down && _pressed == i;
      final Color fg = sel ? c.onPrimary : c.onSurface;
      final int? count = widget.counts[value];
      return Flexible(
        flex: (flex * 1000).round().clamp(1, 1 << 30),
        fit: FlexFit.tight,
        child: Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: (PointerDownEvent e) => _press(i, e),
          onPointerMove: (PointerMoveEvent e) {
            final Offset? d = _downAt;
            if (d != null && (e.position - d).distance > kTouchSlop) _release();
          },
          onPointerUp: _release,
          onPointerCancel: _release,
          child: Semantics(
            button: true,
            selected: sel,
            inMutuallyExclusiveGroup: true,
            child: TweenAnimationBuilder<double>(
              tween: Tween<double>(end: sel ? 1 : 0),
              duration: selectDuration(level),
              curve: LachesisMotion.curveEffects,
              builder: (BuildContext context, double t, Widget? _) => AnimatedBuilder(
                animation: _v,
                builder: (BuildContext context, Widget? _) {
                  final double rest = expressive ? height / 2 + (kSelectedRadius - height / 2) * t : (sel ? kSelectedRadius : height / 2);
                  final double pr = expressive && _pressed == i ? _v.value : 0;
                  final double r = (rest + (8 - rest) * pr).clamp(0.0, 999.0);
                  final BorderRadius br = BorderRadius.circular(r);
                  return Material(
                    color: Color.lerp(c.surfaceContainer, c.primary, t),
                    animationDuration: Duration.zero,
                    shape: RoundedRectangleBorder(borderRadius: br),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      splashFactory: NoSplash.splashFactory,
                      overlayColor: pressedLayer(c),
                      onTap: () => _select(value),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: height),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: FittedBox(fit: BoxFit.scaleDown, child: Row(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              if (widget.showCheck && n < 4)
                                TweenAnimationBuilder<double>(
                                  tween: Tween<double>(end: sel ? 1 : 0),
                                  duration: checkTime,
                                  curve: checkCurve,
                                  builder: (BuildContext context, double k, Widget? child) => ClipRect(
                                    child: Align(
                                      alignment: Alignment.centerLeft,
                                      widthFactor: k,
                                      child: Opacity(opacity: k, child: child),
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: Icon(Icons.check_rounded, size: 18, color: fg),
                                  ),
                                ),
                              Flexible(
                                child: AnimatedWeight(
                                  label,
                                  isActive: sel || pressed,
                                  rest: 600,
                                  active: 700,
                                  textAlign: TextAlign.center,
                                  style: LachesisType.titleSmall.copyWith(color: fg),
                                ),
                              ),
                              if (count != null) ...<Widget>[
                                const SizedBox(width: 6),
                                Text(
                                  '$count',
                                  style: LachesisType.small.copyWith(color: sel ? c.onPrimary.withValues(alpha: 0.8) : c.onSurfaceVariant),
                                ),
                              ],
                            ],
                          )),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
    }

    // The pressed item takes 1 + .15v of its share; the rest split what is left.
    return IntrinsicHeight(
      child: AnimatedBuilder(
        animation: _v,
        builder: (BuildContext context, Widget? _) {
          final double grow = expressive && _pressed >= 0 && n > 1 ? 1 + LachesisMotion.buttonGroupWiden * _v.value : 1.0;
          final double other = n > 1 ? (n - grow) / (n - 1) : 1.0;
          return Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (int i = 0; i < n; i++) ...<Widget>[if (i > 0) const SizedBox(width: _gap), item(i, i == _pressed ? grow : other)],
            ],
          );
        },
      ),
    );
  }
}
