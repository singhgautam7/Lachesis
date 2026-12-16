import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/providers.dart';
import '../../core/model/enums.dart';
import '../../core/model/tracker.dart';
import '../../core/motion/haptics.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../shared/widgets/widgets.dart';

/// Pick a tracker to log: counters take +1 right here, the rest open their entry form.
Future<void> showQuickLog(BuildContext context) {
  return showLachesisSheet<void>(
    context: context,
    title: 'Quick log',
    builder: (sheet) => _QuickLog(home: context),
  );
}

class _QuickLog extends ConsumerWidget {
  const _QuickLog({required this.home});

  final BuildContext home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(trackersProvider).valueOrNull ?? const <Tracker>[];
    final c = context.scheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        LachesisGroup(children: [
          for (final t in list) _QuickRow(key: ValueKey(t.id), tracker: t, home: home),
          LachesisRow(
            leading: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                borderRadius: LachesisShape.mediumR,
                border: Border.all(color: c.outline, width: 1.5),
              ),
              child: Icon(Icons.add_rounded, size: 22, color: c.primary),
            ),
            title: 'New tracker',
            onTap: () {
              Navigator.of(context).pop();
              home.push('/new');
            },
          ),
        ]),
      ],
    );
  }
}

class _QuickRow extends ConsumerWidget {
  const _QuickRow({required this.tracker, required this.home, super.key});

  final Tracker tracker;
  final BuildContext home;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(trackerSummaryProvider(tracker.id).select((v) => v.valueOrNull));
    final c = context.scheme;
    final locked = s?.locked ?? tracker.isLocked;
    final counter = tracker.kind == TrackerKind.counter && !locked;
    final sub = locked ? 'Locked' : [tracker.kind.label, if (s?.bigValue != null) counter ? '${s!.bigValue} today' : [s!.bigValue!, ?s.unit].join(' ')].join(' · ');
    return LachesisRow(
      tile: (icon: tracker.icon, color: tracker.color),
      title: tracker.name,
      subtitle: sub,
      trailing: locked
          ? Icon(Icons.lock_rounded, size: 18, color: c.onSurfaceVariant)
          : counter
              ? Text('+1', style: LachesisType.titleSmall.copyWith(color: c.primary))
              : null,
      chevron: !locked && !counter,
      onTap: () async {
        final nav = Navigator.of(context);
        if (counter) {
          final repo = ref.read(entryRepositoryProvider);
          LachesisHaptics.confirm();
          await repo.addAmount(tracker.id);
          nav.pop();
          if (home.mounted) {
            showLachesisSnackBar(home, '${tracker.name} +${tracker.config.step}',
                actionLabel: 'Undo', aboveNav: true, onAction: () => repo.undoLastTapToday(tracker.id));
          }
        } else {
          nav.pop();
          home.push(locked ? '/tracker/${tracker.id}' : '/tracker/${tracker.id}/log');
        }
      },
    );
  }
}
