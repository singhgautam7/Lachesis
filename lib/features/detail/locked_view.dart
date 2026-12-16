import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/providers.dart';
import '../../core/model/tracker.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../shared/widgets/widgets.dart';
import '../lock/auth.dart';
import '../lock/lock_host.dart';

/// A locked tracker, closed. Shows no value, no entry and no photo. Opens through the phone's own
/// lock, then the gate. Asks once when it appears.
class LockedView extends ConsumerStatefulWidget {
  const LockedView({required this.tracker, super.key});
  final Tracker tracker;

  @override
  ConsumerState<LockedView> createState() => _LockedViewState();
}

class _LockedViewState extends ConsumerState<LockedView> {
  bool _failed = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _ask();
    });
  }

  Future<void> _ask() async {
    final ok = await holdLock(() => authenticate('Open ${widget.tracker.name}'));
    if (!mounted) return;
    if (ok) {
      ref.read(lockGateProvider.notifier).unlock(widget.tracker.id);
    } else {
      setState(() {
        _failed = true;
        _message = authFailureMessage;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    final t = widget.tracker;
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.screenMargin),
      children: [
        LachesisScaffold.gap(),
        const SizedBox(height: 48),
        Column(children: [
          TrackerTile(icon: t.icon, color: t.color, size: 64),
          const SizedBox(height: LachesisSpace.xl),
          Text('${t.name} is locked', textAlign: TextAlign.center, style: LachesisType.headerTitle.copyWith(color: c.onSurface)),
          const SizedBox(height: LachesisSpace.md),
          const LockDots(),
          const SizedBox(height: LachesisSpace.md),
          Text('Unlock with your fingerprint to see its entries and photos.', textAlign: TextAlign.center, style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant)),
          const SizedBox(height: 48),
          AnimatedContainer(
            duration: LachesisMotion.of(context, LachesisMotion.fxDefault),
            curve: LachesisMotion.curveEffects,
            width: 88,
            height: 88,
            decoration: BoxDecoration(color: _failed ? c.errorContainer : c.secondaryContainer, borderRadius: BorderRadius.circular(_failed ? 28 : 44)),
            child: AppIconButton(
              icon: Icons.fingerprint_rounded,
              glyphSize: 48,
              size: 88,
              kind: AppIconButtonKind.plain,
              tint: _failed ? c.onErrorContainer : c.onSecondaryContainer,
              semanticLabel: 'Unlock',
              onPressed: _ask,
            ),
          ),
          const SizedBox(height: LachesisSpace.md),
          SizedBox(
            height: 40,
            child: Text(
              _failed ? (_message ?? 'Not recognised. Try again.') : 'Touch the sensor',
              textAlign: TextAlign.center,
              style: LachesisType.menu.copyWith(color: _failed ? c.error : c.onSurfaceVariant),
            ),
          ),
          if (_failed) AppButton(label: 'Use screen lock instead', type: AppButtonType.text, medium: true, onPressed: _ask),
        ]),
      ],
    );
  }
}

/// The locked view when [id] is locked and closed, else null. Every detail screen starts with this.
Widget? lockedFor(WidgetRef ref, int id) {
  final t = ref.watch(trackerProvider(id)).valueOrNull;
  if (t == null || ref.watch(trackerUnlockedProvider(id))) return null;
  return LockedView(tracker: t);
}
