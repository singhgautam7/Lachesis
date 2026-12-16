import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/data/providers.dart';
import '../../../core/data/summary.dart';
import '../../../core/model/enums.dart';
import '../../../core/model/tracker.dart';
import '../../../core/motion/haptics.dart';
import '../../../core/theme/colors.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/theme/typography.dart';
import '../../../shared/widgets/widgets.dart';

const _tabular = <FontFeature>[FontFeature.tabularFigures()];

/// One tracker as a card (design 01 pinned cards, 08 tracker cards). Watches only its own
/// summary, so a write to one tracker redraws one card. Counters get a +1 with Undo, logs get
/// a quick log button.
class TrackerCard extends ConsumerWidget {
  const TrackerCard({required this.tracker, this.onLongPress, super.key});

  final Tracker tracker;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(trackerSummaryProvider(tracker.id).select((v) => v.valueOrNull));
    final scheme = context.scheme;
    final locked = s?.locked ?? tracker.isLocked;
    final Widget? action = locked
        ? Icon(Icons.lock_rounded, size: 20, color: scheme.onSurfaceVariant)
        : switch (tracker.kind) {
            TrackerKind.counter => AppIconButton(
                icon: Icons.add_rounded,
                glyphSize: 22,
                kind: AppIconButtonKind.filled,
                semanticLabel: 'Add one to ${tracker.name}',
                onPressed: s == null ? null : () => _plusOne(context, ref),
              ),
            TrackerKind.log || TrackerKind.momentLog => AppIconButton(
                icon: Icons.edit_note_rounded,
                semanticLabel: 'Log ${tracker.name}',
                onPressed: () => context.push('/tracker/${tracker.id}/log'),
              ),
            _ => null,
          };

    return LachesisCard(
      padding: const EdgeInsets.all(14),
      onTap: () => context.push('/tracker/${tracker.id}'),
      onLongPress: onLongPress,
      semanticLabel: locked ? '${tracker.name}, locked' : tracker.name,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            height: 40,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [TrackerTile(icon: tracker.icon, color: tracker.color), ?action],
            ),
          ),
          const SizedBox(height: LachesisSpace.md),
          Row(
            children: [
              Flexible(
                child: Text(
                  tracker.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LachesisType.titleSmall.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
              if (tracker.isSample) ...[
                const SizedBox(width: LachesisSpace.xs),
                Icon(Icons.science_outlined, size: 14, color: scheme.outline, semanticLabel: 'Sample'),
              ],
            ],
          ),
          if (locked) ...[
            const SizedBox(height: 11),
            const LockDots(),
            const SizedBox(height: 11),
            Text('Locked', style: LachesisType.small.copyWith(color: scheme.onSurfaceVariant)),
          ] else if (s == null) ...[
            const SizedBox(height: 4),
            const Skeleton(width: 64, height: 24),
            const SizedBox(height: 4),
            const Skeleton(width: 96, height: 12, radius: 6),
            const SizedBox(height: 2),
          ] else
            ..._body(context, s),
        ],
      ),
    );
  }

  List<Widget> _body(BuildContext context, TrackerSummary s) {
    final scheme = context.scheme;
    final big = s.bigValue ?? '';
    final unit = tracker.kind == TrackerKind.counter && s.target != null
        ? 'of ${s.target}${s.unit == null ? '' : ' ${s.unit}'}'
        : s.unit;
    final style = LachesisType.number.copyWith(color: scheme.onSurface, fontFeatures: _tabular);
    return [
      SizedBox(
        height: 32,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              flex: 0,
              child: tracker.kind == TrackerKind.counter
                  ? RollingNumber.text(big, style: style)
                  : Text(big.isEmpty ? '–' : big, maxLines: 1, overflow: TextOverflow.fade, softWrap: false, style: style),
            ),
            if (unit != null && unit.isNotEmpty) ...[
              const SizedBox(width: LachesisSpace.xs),
              Flexible(
                child: Text(
                  unit,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: LachesisType.bodySmall.copyWith(color: scheme.onSurfaceVariant, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ],
        ),
      ),
      SizedBox(
        height: 16,
        child: Text(
          s.subText ?? s.change ?? s.lastText ?? '',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: LachesisType.small.copyWith(color: scheme.onSurfaceVariant, fontFeatures: _tabular),
        ),
      ),
      if (tracker.kind == TrackerKind.log && s.spark.length > 1)
        Padding(
          padding: const EdgeInsets.only(top: LachesisSpace.sm),
          child: Sparkline(points: s.spark, width: 130, height: 24, semanticLabel: '${tracker.name} trend'),
        ),
    ];
  }

  Future<void> _plusOne(BuildContext context, WidgetRef ref) async {
    final repo = ref.read(entryRepositoryProvider);
    LachesisHaptics.confirm();
    await repo.addAmount(tracker.id);
    if (!context.mounted) return;
    final step = tracker.config.step;
    showLachesisSnackBar(
      context,
      '${tracker.name} +$step',
      actionLabel: 'Undo',
      aboveNav: true,
      onAction: () => repo.undoLastTapToday(tracker.id),
    );
  }
}

/// Two cards a row, each row as tall as its taller card.
class TrackerCardGrid extends StatelessWidget {
  const TrackerCardGrid({required this.trackers, this.onLongPress, super.key});

  final List<Tracker> trackers;
  final void Function(BuildContext card, Tracker tracker)? onLongPress;

  Widget _card(Tracker t) => Expanded(
        key: ValueKey(t.id),
        child: Builder(builder: (c) => TrackerCard(tracker: t, onLongPress: onLongPress == null ? null : () => onLongPress!(c, t))),
      );

  @override
  Widget build(BuildContext context) => Column(
        spacing: LachesisSpace.cardGap,
        children: [
          for (var i = 0; i < trackers.length; i += 2)
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: LachesisSpace.cardGap,
                children: [_card(trackers[i]), i + 1 < trackers.length ? _card(trackers[i + 1]) : const Expanded(child: SizedBox.shrink())],
              ),
            ),
        ],
      );
}
