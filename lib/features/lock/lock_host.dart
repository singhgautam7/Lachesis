import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/providers.dart';
import '../../core/services/settings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../shared/widgets/widgets.dart';
import 'auth.dart';

/// How long the app may sit in the background before it locks again.
const kRelockAfter = Duration(seconds: 30);

/// Clock of the lock, replaced in tests.
final lockClockProvider = Provider<DateTime Function()>((_) => DateTime.now);

/// True while the app lock covers the app. Starts locked when the lock is on.
final appLockedProvider = StateProvider<bool>((ref) => ref.read(settingsProvider).appLock);

int _holds = 0;

/// Wrap a trip out of the app that the app starts itself (camera, gallery, file picker, share
/// sheet, the system lock prompt): coming back from it never relocks, however long it took.
Future<T> holdLock<T>(Future<T> Function() trip) async {
  _holds++;
  try {
    return await trip();
  } finally {
    _holds--;
  }
}

/// The app lock. Sits above the navigator, never replaces it, so a form, a picked photo or a
/// half typed note under it survives a relock. Also relocks the open trackers after 30 s away.
class LockHost extends ConsumerStatefulWidget {
  const LockHost({required this.child, this.enabled = true, super.key});

  final Widget child;

  /// False in the widget configuration engine.
  final bool enabled;

  @override
  ConsumerState<LockHost> createState() => _LockHostState();
}

class _LockHostState extends ConsumerState<LockHost> with WidgetsBindingObserver {
  DateTime? _left;
  bool _asking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.enabled) return;
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      _left ??= ref.read(lockClockProvider)();
    } else if (state == AppLifecycleState.resumed) {
      final left = _left;
      _left = null;
      if (left == null || _holds > 0 || _asking) return;
      if (ref.read(lockClockProvider)().difference(left) < kRelockAfter) return;
      ref.read(lockGateProvider.notifier).relockAll();
      if (ref.read(settingsProvider).appLock) ref.read(appLockedProvider.notifier).state = true;
    }
  }

  /// Back on the cover leaves the app. It must never reach the page underneath.
  @override
  Future<bool> didPopRoute() async {
    if (!widget.enabled || !ref.read(appLockedProvider) || !ref.read(settingsProvider).appLock) return false;
    unawaited(SystemNavigator.pop());
    return true;
  }

  Future<void> unlock() async {
    if (_asking) return;
    _asking = true;
    try {
      if (await authenticate('Unlock Lachesis') && mounted) ref.read(appLockedProvider.notifier).state = false;
    } finally {
      _asking = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final locked = widget.enabled && ref.watch(appLockedProvider) && ref.watch(settingsProvider.select((s) => s.appLock));
    return Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        if (locked) Positioned.fill(child: LockCover(onUnlock: unlock)),
      ],
    );
  }
}

/// The cover itself: opaque, asks once when it appears, then waits for a tap.
class LockCover extends StatefulWidget {
  const LockCover({required this.onUnlock, super.key});

  final Future<void> Function() onUnlock;

  @override
  State<LockCover> createState() => _LockCoverState();
}

class _LockCoverState extends State<LockCover> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _ask();
    });
  }

  Future<void> _ask() async {
    await widget.onUnlock();
    if (!mounted) return;
    setState(() => _message = authFailureMessage);
  }

  String? _message;

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    return Material(
      color: c.surface,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(LachesisSpace.screenMargin),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_rounded, size: 40, color: c.primary),
              const SizedBox(height: LachesisSpace.lg),
              Text('Lachesis is locked', style: LachesisType.headerTitle.copyWith(color: c.onSurface)),
              const SizedBox(height: LachesisSpace.xl),
              AppButton(label: 'Unlock', icon: Icons.fingerprint_rounded, onPressed: _ask),
              if (_message != null) ...[
                const SizedBox(height: LachesisSpace.lg),
                Text(_message!, textAlign: TextAlign.center, style: LachesisType.caption.copyWith(color: c.error)),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
