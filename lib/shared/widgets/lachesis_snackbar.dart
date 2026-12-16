import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/insets.dart';
import 'app_button.dart';

OverlayEntry? _entry;
Timer? _timer;
Completer<bool>? _result;
_SnackState? _state;

/// Hides the current snackbar, if any. Completes its future with false.
void dismissLachesisSnackBar() {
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
    state.out().then((_) {
      if (entry.mounted) entry.remove();
    });
  } else {
    entry?.remove();
  }
}

/// A snackbar over the bottom of the screen: one at a time, 16 dp card, an
/// optional action button (Undo). [onAction] runs when the action is tapped;
/// the returned future completes true then, and false when it timed out, was
/// swiped away or was replaced. [aboveNav] lifts it clear of the nav pill.
Future<bool> showLachesisSnackBar(
  BuildContext context,
  String text, {
  String? actionLabel,
  VoidCallback? onAction,
  bool isError = false,
  bool aboveNav = false,
  Duration? duration,
}) {
  dismissLachesisSnackBar();
  final OverlayState? overlay = Overlay.maybeOf(context, rootOverlay: true) ?? Navigator.maybeOf(context, rootNavigator: true)?.overlay;
  if (overlay == null) return Future<bool>.value(false);
  final Completer<bool> result = Completer<bool>();
  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (BuildContext _) => _Snack(
      text: text,
      actionLabel: actionLabel,
      isError: isError,
      aboveNav: aboveNav,
      onAction: () {
        onAction?.call();
        if (!result.isCompleted) result.complete(true);
        _result = null;
        dismissLachesisSnackBar();
      },
      onClose: dismissLachesisSnackBar,
    ),
  );
  _entry = entry;
  _result = result;
  overlay.insert(entry);
  _timer = Timer(duration ?? Duration(seconds: actionLabel != null || isError ? 5 : 4), dismissLachesisSnackBar);
  return result.future;
}

class _Snack extends StatefulWidget {
  const _Snack({
    required this.text,
    required this.actionLabel,
    required this.isError,
    required this.aboveNav,
    required this.onAction,
    required this.onClose,
  });

  final String text;
  final String? actionLabel;
  final bool isError;
  final bool aboveNav;
  final VoidCallback onAction;
  final VoidCallback onClose;

  @override
  State<_Snack> createState() => _SnackState();
}

class _SnackState extends State<_Snack> with SingleTickerProviderStateMixin {
  /// 0 hidden, 1 shown (unbounded: the spring may pass 1).
  late final AnimationController _pos = AnimationController.unbounded(vsync: this);
  MotionLevel _level = MotionLevel.expressive;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _level = LachesisMotion.levelOf(context);
    if (_started) return;
    _started = true;
    _state = this;
    if (_level == MotionLevel.off) {
      _pos.value = 1;
    } else {
      _pos.springTo(1, LachesisMotion.spatial(_level, LachesisMotion.springDefault));
    }
  }

  Future<void> out() async {
    if (!mounted) return;
    if (_level == MotionLevel.off) return;
    await _pos.animateTo(0, duration: LachesisMotion.snackExit, curve: LachesisMotion.curveEffects);
  }

  @override
  void dispose() {
    _pos.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final double bottom = (widget.aboveNav ? navBarBottom(context) + 56 : systemNavBarInset(context)) + LachesisSpace.lg;
    final Color fg = widget.isError ? c.onErrorContainer : c.onInverseSurface;
    return Positioned(
      left: LachesisSpace.lg,
      right: LachesisSpace.lg,
      bottom: bottom,
      child: AnimatedBuilder(
        animation: _pos,
        builder: (BuildContext _, Widget? child) {
          final double p = _pos.value;
          return Opacity(
            opacity: p.clamp(0.0, 1.0),
            child: Transform.translate(offset: Offset(0, 24 * (1 - p)), child: child),
          );
        },
        child: Dismissible(
          key: const ValueKey<String>('lachesis-snackbar'),
          direction: DismissDirection.down,
          onDismissed: (_) => widget.onClose(),
          child: Semantics(
            liveRegion: true,
            container: true,
            // Undo stays a button of its own for TalkBack.
            explicitChildNodes: true,
            child: Material(
              color: widget.isError ? c.errorContainer : c.inverseSurface,
              shape: RoundedRectangleBorder(borderRadius: LachesisShape.largeR),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Padding(
                  padding: const EdgeInsets.only(left: LachesisSpace.lg, right: LachesisSpace.sm),
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: LachesisSpace.md),
                          child: Text(widget.text, style: LachesisType.bodySmall.copyWith(color: fg)),
                        ),
                      ),
                      if (widget.actionLabel != null)
                        Theme(
                          data: Theme.of(
                            context,
                          ).copyWith(colorScheme: c.copyWith(primary: widget.isError ? c.onErrorContainer : c.inversePrimary)),
                          child: AppButton(label: widget.actionLabel!, type: AppButtonType.text, compact: true, onPressed: widget.onAction),
                        ),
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
