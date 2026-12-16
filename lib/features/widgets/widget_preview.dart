import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/providers.dart';
import '../../core/data/summary.dart';
import '../../core/model/enums.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/day.dart';
import '../../shared/widgets/widgets.dart';
import '../home/home_providers.dart';

/// The five widget kinds, in the order of the Type chips: (id, label, tracker kinds it can show).
const kWidgetKinds = <(String, String, List<TrackerKind>)>[
  ('counter', 'Counter', [TrackerKind.counter]),
  (
    'since',
    'Days since',
    [TrackerKind.momentLog, TrackerKind.abstinence, TrackerKind.milestone],
  ),
  ('countdown', 'Countdown', [TrackerKind.countdown]),
  ('latest', 'Latest value', [TrackerKind.log]),
  ('due', 'Due soon', []),
];

/// A widget drawn in Flutter, 160 x 160 small or 332 x 160 wide (Due soon is 200 high wide).
/// A locked tracker shows its tile and four dots, never a name or a value.
class WidgetPreview extends ConsumerWidget {
  const WidgetPreview({
    required this.kind,
    required this.trackerId,
    required this.style,
    required this.thread,
    required this.wide,
    super.key,
  });

  final String kind, style;
  final int? trackerId;
  final bool thread, wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Theme.of(context).colorScheme;
    final accent = style == 'accent';
    final fg = accent ? s.onPrimary : s.onSurface;
    final fgVar = accent
        ? s.onPrimary.withValues(alpha: .8)
        : s.onSurfaceVariant;
    final w = wide ? 332.0 : 160.0;
    final h = kind == 'due' && wide ? 200.0 : 160.0;
    final tracker = trackerId == null || kind == 'due'
        ? null
        : ref.watch(trackerProvider(trackerId!)).valueOrNull;
    final sum = tracker == null
        ? null
        : ref.watch(trackerSummaryProvider(tracker.id)).valueOrNull;
    final locked =
        tracker != null && (tracker.isLocked || (sum?.locked ?? false));

    TextStyle num(
      double size, {
      Color? color,
      FontWeight w = FontWeight.w700,
    }) => TextStyle(
      fontFamily: LachesisType.sans,
      fontSize: size,
      height: 1.1,
      fontWeight: w,
      color: color ?? fg,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final name = LachesisType.titleSmall.copyWith(fontSize: 13, color: fgVar);

    Widget head(String? text) => Row(
      children: [
        if (tracker != null)
          TrackerTile(icon: tracker.icon, color: tracker.color, size: 28),
        if (tracker != null && text != null)
          const SizedBox(width: LachesisSpace.sm),
        if (text != null)
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: name,
            ),
          ),
      ],
    );

    Widget body;
    if (kind == 'due') {
      final map = ref.watch(trackerMapProvider);
      final today = ref.watch(todayProvider);
      final rows = [
        for (final d
            in ref.watch(dueSoonProvider).valueOrNull ?? const <DueItem>[])
          if (map[d.trackerId] != null && !map[d.trackerId]!.isLocked) d,
      ].take(wide ? 3 : 2);
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Due soon', style: name),
          for (final d in rows)
            Padding(
              padding: const EdgeInsets.only(top: LachesisSpace.sm),
              child: Row(
                children: [
                  TrackerTile(
                    icon: map[d.trackerId]!.icon,
                    color: map[d.trackerId]!.color,
                    size: 28,
                  ),
                  const SizedBox(width: LachesisSpace.sm),
                  Expanded(
                    child: Text(
                      d.trackerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: LachesisType.menu.copyWith(
                        fontSize: 14,
                        color: fg,
                      ),
                    ),
                  ),
                  Text(
                    switch (daysBetweenDays(today, d.day)) {
                      0 => 'Today',
                      final n when n < 0 => '${-n} d ago',
                      final n => '$n d',
                    },
                    style: num(
                      13,
                      color: accent ? s.onPrimary : s.primary,
                      w: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
        ],
      );
    } else if (tracker == null) {
      body = Center(
        child: Text(
          'Pick a tracker',
          style: LachesisType.bodySmall.copyWith(color: fgVar),
        ),
      );
    } else if (locked) {
      body = Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              TrackerTile(icon: tracker.icon, color: tracker.color, size: 28),
              Icon(Icons.lock_rounded, size: 18, color: fgVar),
            ],
          ),
          const LockDots(),
        ],
      );
    } else {
      final big = sum?.bigValue ?? (sum?.count?.toString() ?? '');
      final percent = switch (kind) {
        'counter' =>
          sum?.target == null || sum!.target == 0
              ? 0.0
              : ((sum.count ?? 0) / sum.target! * 100).clamp(0, 100).toDouble(),
        _ =>
          sum?.gap == null || sum!.gap == 0
              ? 0.0
              : ((int.tryParse(big) ?? 0) / sum.gap! * 100)
                    .clamp(0, 100)
                    .toDouble(),
      };
      final line = thread && wide && (kind == 'counter' || kind == 'since')
          ? Padding(
              padding: const EdgeInsets.only(top: LachesisSpace.sm),
              child: LachesisProgress(
                percent: percent,
                color: accent ? s.onPrimary : null,
                animate: false,
              ),
            )
          : const SizedBox.shrink();
      final unit = sum?.unit ?? '';
      switch (kind) {
        case 'counter':
          body = Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              head(tracker.name),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text.rich(
                          TextSpan(
                            text: '${sum?.count ?? 0}',
                            children: [
                              if (wide && sum?.target != null)
                                TextSpan(
                                  text: ' of ${sum!.target}',
                                  style: num(
                                    16,
                                    color: fgVar,
                                    w: FontWeight.w500,
                                  ),
                                ),
                            ],
                          ),
                          style: num(wide ? 40 : 36),
                        ),
                        line,
                      ],
                    ),
                  ),
                  Container(
                    width: wide ? 72 : 40,
                    height: wide ? 72 : 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: accent ? s.onPrimary : s.primary,
                    ),
                    child: Text(
                      '+1',
                      style: num(
                        wide ? 24 : 16,
                        color: accent ? s.primary : s.onPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          );
        case 'since':
          body = Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              head(tracker.name),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      text: big,
                      children: [
                        TextSpan(
                          text: ' days since',
                          style: num(14, color: fgVar, w: FontWeight.w500),
                        ),
                      ],
                    ),
                    style: num(40),
                  ),
                  line,
                  if (sum?.subText != null)
                    Padding(
                      padding: const EdgeInsets.only(top: LachesisSpace.xs),
                      child: Text(
                        sum!.subText!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: LachesisType.small.copyWith(
                          fontWeight: FontWeight.w600,
                          color: accent ? s.onPrimary : s.tertiary,
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        case 'countdown':
          body = Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                tracker.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: name,
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(big, style: num(48)),
                  Text(
                    'days to go',
                    style: LachesisType.bodySmall.copyWith(
                      fontWeight: FontWeight.w500,
                      color: fg,
                    ),
                  ),
                ],
              ),
            ],
          );
        default: // latest
          body = Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              head(sum?.label ?? tracker.name),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(big, style: num(32)),
                        Text(
                          [
                            if (unit.isNotEmpty) unit,
                            if (wide && sum?.change != null) sum!.change!,
                          ].join(' · '),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: LachesisType.small.copyWith(
                            fontWeight: FontWeight.w500,
                            color: fgVar,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (wide && (sum?.spark.length ?? 0) > 1)
                    Sparkline(
                      points: sum!.spark,
                      width: 120,
                      height: 40,
                      color: accent ? s.onPrimary : s.primary,
                    ),
                ],
              ),
            ],
          );
      }
    }

    return Semantics(
      label: locked ? 'Locked widget' : 'Widget preview',
      child: Container(
        width: w,
        height: h,
        padding: const EdgeInsets.all(LachesisSpace.lg),
        decoration: BoxDecoration(
          color: accent
              ? s.primary
              : (style == 'clear' ? null : s.surfaceContainer),
          borderRadius: BorderRadius.circular(24),
          border: style == 'clear' ? Border.all(color: s.outlineVariant) : null,
        ),
        child: body,
      ),
    );
  }
}
