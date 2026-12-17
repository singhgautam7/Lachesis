import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../home/home_providers.dart';
import '../../../core/model/enums.dart';
import '../../../core/theme/colors.dart';
import '../../../core/utils/day.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/data/queries.dart';
import '../../../shared/widgets/widgets.dart';
import '../detail_common.dart';
import '../../../core/utils/entry_note.dart';

/// Items sorted by date: expired, soon, later (design 21).
class ExpiryView extends ConsumerWidget {
  const ExpiryView({required this.trackerId, super.key});
  final int trackerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = detailOf(ref, trackerId);
    if (d == null) return const SizedBox();
    final c = context.scheme;
    final w = context.colors;
    // The section title already says it, and the name needs the room.
    final large = MediaQuery.textScalerOf(context).scale(10) > 15;
    final today = ref.watch(todayProvider);
    final id = trackerId;
    final dateField = d.role(FieldRole.expiry) ?? d.ofType(FieldType.dateTime);
    final soon = d.tracker.config.soonDays;
    final counts = photoCountsOf(d.photos);
    final byId = {for (final e in d.entries) e.id: e};
    final rows = <(int?, int, String)>[]; // day, entry id, title
    for (final e in d.entries) {
      final day = dateField == null ? null : epochToDay(e.value(dateField.fieldNo)?.num);
      rows.add((day, e.id, titleOf(d.fields, e)));
    }
    rows.sort((a, b) => a.$1 == null ? (b.$1 == null ? 0 : 1) : (b.$1 == null ? -1 : a.$1!.compareTo(b.$1!)));
    final expired = [for (final r in rows) if (r.$1 != null && r.$1! < today) r];
    final soonL = [for (final r in rows) if (r.$1 != null && r.$1! >= today && daysBetweenDays(today, r.$1!) <= soon) r];
    final later = [for (final r in rows) if (r.$1 == null || daysBetweenDays(today, r.$1!) > soon && r.$1! >= today) r];

    Widget group(List<(int?, int, String)> l, Widget? Function((int?, int, String)) badge) => LachesisGroup(children: [
          for (final r in l)
            LachesisRow(
              key: ValueKey(r.$2),
              tile: (icon: d.tracker.icon, color: d.tracker.color),
              title: r.$3.isEmpty ? 'Untitled' : r.$3,
              subtitle: r.$1 == null
                  ? 'No date'
                  : r.$1! < today
                      ? 'Expired ${formatDay(r.$1!)} · ${formatDaysSpan(daysBetweenDays(today, r.$1!))}'
                      : '${formatDay(r.$1!)} · ${formatDaysSpan(daysBetweenDays(today, r.$1!))}',
              trailing: _withMarks(badge(r), entryMarks(context, photos: counts[r.$2] ?? 0, note: hasNote(d.fields, byId[r.$2]!))),
              chevron: true,
              onTap: () => context.push('/tracker/$id/entry/${r.$2}'),
            ),
        ]);

    return DetailPage(
      children: [
        if (rows.isEmpty) SizedBox(height: 280, child: EmptyState(title: 'Nothing to track yet', message: 'Add a passport, a medicine, a card. Dates sort themselves.', actionLabel: 'Add item', onAction: () => context.push('/tracker/$id/log'))),
        if (expired.isNotEmpty) sec('Expired', group(expired, (_) => large ? null : StatusPill('Expired', fill: c.errorContainer, color: c.onErrorContainer)), count: expired.length),
        if (soonL.isNotEmpty) sec('Expiring soon', group(soonL, (_) => large ? null : StatusPill('Soon', fill: w.warningContainer, color: w.onWarningContainer)), count: soonL.length),
        if (later.isNotEmpty) sec('Later', group(later, (_) => null), count: later.length),
      ],
    );
  }
}

Widget? _withMarks(Widget? badge, Widget? marks) => badge == null || marks == null ? badge ?? marks : Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: [marks, badge]);
