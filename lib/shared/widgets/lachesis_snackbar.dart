import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/app_theme.dart';
import 'app_button.dart';
import 'app_icon_button.dart';

/// Kuber's snackbar (`timed_snackbar.dart`): an overlay at the top, so back never closes it.
const Duration _kDuration = Duration(seconds: 7);

OverlayEntry? _entry;
Timer? _timer;
Completer<bool>? _result;
_SnackState? _state;

/// Hides the current snackbar, if any. Completes its future with false.
void dismissLachesisSnackBar({bool replacing = false}) {
  _timer?.cancel();
  _timer = null;
  final OverlayEntry? entry = _entry;
  final _SnackState? state = _state;
  final Completer<bool>? result = _result;
  _entry = null;
  _state = null;
  _result = null;
  if (result != null && !result.isCompleted) result.complete(false);
  if (state != null && entry != null) {
    // Bounded: in the background no frames run and the exit would never end.
    state.out(replacing: replacing).timeout(LachesisMotion.snackExit * 3, onTimeout: () {}).then((_) {
      if (entry.mounted) entry.remove();
    });
  } else {
    entry?.remove();
  }
}

/// A snackbar at the top of the screen, one at a time: a check or error mark, the text, an
/// optional action (Undo), a close button and a bar that runs down with the time left. Swipe it
/// up or sideways to dismiss. [onAction] runs when the action is tapped; the future completes
/// true then, and false when it timed out, was closed or was replaced.
Future<bool> showLachesisSnackBar(
  BuildContext context,
  String text, {
  String? actionLabel,
  VoidCallback? onAction,
  bool isError = false,
  IconData? icon,
  Duration? duration,
}) {
  dismissLachesisSnackBar(replacing: true);
  final OverlayState? overlay = Overlay.maybeOf(context, rootOverlay: true) ?? Navigator.maybeOf(context, rootNavigator: true)?.overlay;
  if (overlay == null) return Future<bool>.value(false);
  final Completer<bool> result = Completer<bool>();
  final Duration d = duration ?? _kDuration;
  final OverlayEntry entry = OverlayEntry(
    builder: (BuildContext _) => _Snack(
      text: text,
      actionLabel: actionLabel,
      isError: isError,
      icon: icon,
      duration: d,
      onAction: () {
        onAction?.call();
        if (!result.isCompleted) result.complete(true);
        _result = null;
        dismissLachesisSnackBar();
      },
      onClose: dismissLachesisSnackBar,
      onHold: (bool hold) {
        _timer?.cancel();
        if (!hold) _timer = Timer(_state?.left ?? d, dismissLachesisSnackBar);
      },
    ),
  );
  _entry = entry;
  _result = result;
  overlay.insert(entry);
  _timer = Timer(d, dismissLachesisSnackBar);
  return result.future;
}

class _Snack extends StatefulWidget {
  const _Snack({
    required this.text,
    required this.actionLabel,
    required this.isError,
    this.icon,
    required this.duration,
    required this.onAction,
    required this.onClose,
    required this.onHold,
  });

  final String text;
  final String? actionLabel;
  final bool isError;

  /// Replaces the check or error mark, e.g. an info mark for a hint.
  final IconData? icon;
  final Duration duration;
  final VoidCallback onAction;
  final VoidCallback onClose;

  /// True while a finger drags it: the time stops.
  final ValueChanged<bool> onHold;

  @override
  State<_Snack> createState() => _SnackState();
}

class _SnackState extends State<_Snack> with TickerProviderStateMixin {
  /// 0 hidden, 1 shown (unbounded: the spring may pass 1).
  late final AnimationController _pos = AnimationController.unbounded(vsync: this);
  late final AnimationController _fade = AnimationController(vsync: this);
  late final AnimationController _dx = AnimationController.unbounded(vsync: this);
  late final AnimationController _dy = AnimationController.unbounded(vsync: this);
  late final AnimationController _time = AnimationController(vsync: this, duration: widget.duration)..forward();
  MotionLevel _level = MotionLevel.expressive;
  bool _started = false;
  bool _crossed = false;
  bool _acted = false;
  Offset _fling = Offset.zero;

  /// Past this share of its own size a release dismisses; so does a fling over 800 dp/s.
  static const double _swipeShare = 0.4;
  static const double _flingSpeed = 800;

  Duration get left => widget.duration * (1 - _time.value);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _level = LachesisMotion.levelOf(context);
    if (_started) return;
    _started = true;
    _state = this;
    final bool off = _level == MotionLevel.off;
    _fade.animateTo(1, duration: off ? LachesisMotion.fxInstant : LachesisMotion.fxFast);
    if (off) {
      _pos.value = 1;
    } else {
      _pos.springTo(1, LachesisMotion.spatial(_level, LachesisMotion.springDefault));
    }
  }

  /// Up and out over snackExit; a swipe leaves the way it was thrown; a replaced one only fades.
  Future<void> out({bool replacing = false}) async {
    if (!mounted) return;
    _time.stop();
    final bool off = _level == MotionLevel.off;
    final Future<void> fade = _fade.animateTo(0, duration: off ? LachesisMotion.fxInstant : LachesisMotion.snackExit, curve: Curves.easeIn);
    if (off || replacing) return fade;
    if (_fling != Offset.zero && _dx.value.abs() >= -_dy.value) {
      final double w = context.size?.width ?? 320;
      await Future.wait(<Future<void>>[
        _dx.animateTo(_fling.dx.sign * (w + 40), duration: LachesisMotion.snackExit, curve: Curves.easeIn),
        fade,
      ]);
    } else {
      await Future.wait(<Future<void>>[_pos.animateTo(0, duration: LachesisMotion.snackExit, curve: Curves.easeIn), fade]);
    }
  }

  @override
  void dispose() {
    for (final AnimationController a in <AnimationController>[_pos, _fade, _dx, _dy, _time]) {
      a.dispose();
    }
    super.dispose();
  }

  void _act(VoidCallback cb) {
    if (_acted) return;
    _acted = true;
    cb();
  }

  double _share() {
    final Size? s = context.size;
    if (s == null) return 0;
    return math.max(_dx.value.abs() / s.width, -_dy.value / s.height);
  }

  void _dragStart(DragStartDetails _) {
    widget.onHold(true);
    _time.stop();
    _dx.stop();
    _dy.stop();
  }

  void _dragUpdate(DragUpdateDetails d) {
    _dx.value += d.delta.dx;
    // Up only: it sits at the top.
    _dy.value = (_dy.value + d.delta.dy).clamp(-200.0, 0.0);
    final bool past = _share() >= _swipeShare;
    if (past && !_crossed) LachesisHaptics.threshold();
    _crossed = past;
  }

  void _dragEnd(DragEndDetails d) {
    final Offset v = d.velocity.pixelsPerSecond;
    if (_share() >= _swipeShare || v.dx.abs() >= _flingSpeed || v.dy <= -_flingSpeed) {
      _fling = v.dx == 0 ? Offset(_dx.value, 0) : v;
      _act(widget.onClose);
      return;
    }
    _crossed = false;
    if (_level == MotionLevel.off) {
      _dx.value = 0;
      _dy.value = 0;
    } else {
      final SpringDescription spring = LachesisMotion.spatial(_level, LachesisMotion.springFast);
      _dx.springTo(0, spring);
      _dy.springTo(0, spring);
    }
    _time.forward();
    widget.onHold(false);
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final Color bg = widget.isError ? c.errorContainer : c.surfaceContainerHigh;
    final Color fg = widget.isError ? c.onErrorContainer : c.onSurface;
    final Color accent = widget.isError ? c.error : c.primary;
    return Positioned(
      top: MediaQuery.paddingOf(context).top + LachesisSpace.sm,
      left: LachesisSpace.screenMargin,
      right: LachesisSpace.screenMargin,
      child: AnimatedBuilder(
        animation: Listenable.merge(<Listenable>[_pos, _fade, _dx, _dy]),
        builder: (BuildContext _, Widget? child) {
          final double p = _pos.value;
          final Offset drag = Offset(_dx.value, _dy.value);
          final Widget moved = _level == MotionLevel.subtle
              ? Transform.translate(offset: Offset(0, -4 * (1 - p)), child: child)
              : FractionalTranslation(translation: Offset(0, _level == MotionLevel.off ? 0 : p - 1), child: child);
          return Opacity(
            opacity: (_fade.value * (1 - (drag.distance / 200).clamp(0.0, 0.5))).clamp(0.0, 1.0),
            child: Transform.translate(offset: drag, child: moved),
          );
        },
        child: GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragStart: _dragStart,
          onHorizontalDragUpdate: _dragUpdate,
          onHorizontalDragEnd: _dragEnd,
          onVerticalDragStart: _dragStart,
          onVerticalDragUpdate: _dragUpdate,
          onVerticalDragEnd: _dragEnd,
          child: Semantics(
            liveRegion: true,
            container: true,
            // Undo and close stay buttons of their own for TalkBack.
            explicitChildNodes: true,
            child: Material(
              color: bg,
              shape: RoundedRectangleBorder(borderRadius: LachesisShape.largeR, side: BorderSide(color: c.outlineVariant)),
              clipBehavior: Clip.antiAlias,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 56),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(LachesisSpace.lg, LachesisSpace.xs, LachesisSpace.xs, LachesisSpace.xs),
                      child: Row(
                        children: <Widget>[
                          Icon(widget.icon ?? (widget.isError ? Icons.error_rounded : Icons.check_circle_rounded), color: accent, size: 20),
                          const SizedBox(width: LachesisSpace.md),
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Text(widget.text, style: LachesisType.body.copyWith(color: fg)),
                            ),
                          ),
                          if (widget.actionLabel != null)
                            Theme(
                              data: Theme.of(context).copyWith(colorScheme: c.copyWith(primary: accent)),
                              child: AppButton(label: widget.actionLabel!, type: AppButtonType.text, compact: true, onPressed: () => _act(widget.onAction)),
                            ),
                          AppIconButton(
                            icon: Icons.close_rounded,
                            semanticLabel: 'Close',
                            filled: false,
                            tint: fg,
                            targetSize: LachesisSpace.tapTarget,
                            onPressed: () => _act(widget.onClose),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(LachesisSpace.lg, 0, LachesisSpace.lg, 10),
                    child: SizedBox(
                      height: 4,
                      width: double.infinity,
                      child: CustomPaint(painter: _TimerPainter(_time, indicator: accent, track: fg.withValues(alpha: 0.16))),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The time left: a flat 4 dp bar and track with a 4 dp gap and round ends. Repaints only itself.
class _TimerPainter extends CustomPainter {
  _TimerPainter(this.time, {required this.indicator, required this.track}) : super(repaint: time);

  final Animation<double> time;
  final Color indicator, track;

  @override
  void paint(Canvas canvas, Size size) {
    final Radius r = Radius.circular(size.height / 2);
    final double v = (1 - time.value).clamp(0.0, 1.0);
    final double w = v * size.width - (v < 1 ? 2 : 0);
    if (w > 0) canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, w, size.height), r), Paint()..color = indicator);
    final double x = w > 0 ? w + 4 : 0;
    if (x < size.width) {
      canvas.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, 0, size.width - x, size.height), r), Paint()..color = track);
    }
  }

  @override
  bool shouldRepaint(_TimerPainter o) => o.time != time || o.indicator != indicator || o.track != track;
}
