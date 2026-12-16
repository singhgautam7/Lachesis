import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../home/home_providers.dart';
import '../../../core/data/providers.dart';
import '../../../core/domain/anniversaries.dart';
import '../../../core/model/entry.dart';
import '../../../core/model/enums.dart';
import '../../../core/theme/colors.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/theme/typography.dart';
import '../../../core/utils/day.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/widgets.dart';
import '../detail_common.dart';
import '../photo_viewer.dart';

/// Days left, the thread since it was set, the checklist (design 19).
class CountdownView extends ConsumerWidget {
  const CountdownView({required this.trackerId, super.key});
  final int trackerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = detailOf(ref, trackerId);
    if (d == null) return const SizedBox();
    final c = context.scheme;
    final today = ref.watch(todayProvider);
    final id = trackerId;
    final target = d.tracker.config.targetDay;
    final checkField = d.ofType(FieldType.checklist);
    final entry = d.entries.isEmpty ? null : d.entries.first;
    final items = checkField == null || entry == null ? const <String>[] : (entry.value(checkField.fieldNo)?.list ?? const <String>[]);
    final done = items.where((e) => e.endsWith('|1')).length;
    final left = target == null ? 0 : daysBetweenDays(today, target);
    final created = dayOf(d.tracker.createdAt);
    final span = target == null ? 0 : daysBetweenDays(created, target);
    var weekends = 0;
    if (target != null && left > 0) {
      for (var i = 0; i <= left && i < 3650; i++) {
        final w = dateOfDay(addDays(today, i)).weekday;
        if (w == DateTime.saturday || w == DateTime.sunday) weekends++;
      }
    }
    final repo = ref.read(entryRepositoryProvider);

    Future<void> toggle(int i) async {
      final e = entry ?? await repo.countdownEntry(id);
      final f = checkField;
      if (f == null) return;
      final list = [...(e.value(f.fieldNo)?.list ?? const <String>[])];
      final p = list[i].split('|');
      list[i] = '${p[0]}|${p.length > 1 ? p[1] : ''}|${p.length > 2 && p[2] == '1' ? 0 : 1}';
      final values = [for (final v in e.values) if (v.fieldNo != f.fieldNo) v, EntryValue(fieldNo: f.fieldNo, list: list)];
      await repo.save(trackerId: id, entryId: e.id, timestamp: e.timestamp, values: values, note: e.note);
    }

    final photos = [...d.photos]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    final over = target != null && left < 0;
    final coming = target == null || !over ? const <AnniversaryItem>[] : nextAnniversaries(target, d.tracker.config.anniversaries, today, count: 2);
    return DetailPage(
      children: [
        if (target == null)
          const SizedBox(height: 280, child: EmptyState(title: 'No date set', message: 'Edit the tracker to pick the day.'))
        else ...[
          BigNumber(
            value: '${left.abs()}',
            label: d.tracker.name,
            unit: left.abs() == 1 ? 'day' : 'days',
            sub: '${over ? 'ago' : 'to go'} · ${formatDay(target, weekday: true)}',
          ),
          if (over)
            LachesisCard(
              child: Row(children: [
                Icon(Icons.celebration_rounded, color: c.tertiary),
                const SizedBox(width: LachesisSpace.md),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('The countdown is over', style: LachesisType.title.copyWith(color: c.onSurface)),
                    Text('It now counts up, with anniversaries.', style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant)),
                  ]),
                ),
              ]),
            )
          else
            LachesisCard(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text('Since you set it on ${formatDay(created, year: false)}', style: LachesisType.titleSmall.copyWith(color: c.onSurface)),
                const SizedBox(height: LachesisSpace.md),
                ThreadProgress(percent: span <= 0 ? 100 : ((span - left) / span * 100).clamp(0, 100).toDouble(), knots: const [25, 50, 75]),
                const SizedBox(height: 6),
                Pair(formatDay(created, year: false), formatDay(target, year: false)),
              ]),
            ),
          if (!over) StatsRow([('Weeks', '${left ~/ 7} w ${left % 7} d'), ('Hours', '~ ${left * 24} h'), ('Weekends', '$weekends')]),
          if (coming.isNotEmpty)
            sec('Coming up', LachesisGroup(children: [for (final a in coming) LachesisRow(key: ValueKey(a.day), title: '${a.label} since', subtitle: formatDay(a.day, weekday: true))])),
        ],
        if (checkField != null)
          sec(
            'Checklist',
            items.isEmpty
                ? Text('Nothing to pack or do yet.', style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant))
                : LachesisCard(
                    padding: EdgeInsets.zero,
                    child: Column(children: [
                      for (final (i, raw) in items.indexed)
                        InkWell(
                          onTap: () => toggle(i),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.sm),
                            child: Row(children: [
                              Checkbox(value: raw.endsWith('|1'), onChanged: (_) => toggle(i)),
                              Expanded(
                                child: Text(
                                  raw.split('|').length > 1 ? raw.split('|')[1] : '',
                                  style: LachesisType.body.copyWith(color: raw.endsWith('|1') ? c.onSurfaceVariant : c.onSurface, decoration: raw.endsWith('|1') ? TextDecoration.lineThrough : null),
                                ),
                              ),
                            ]),
                          ),
                        ),
                    ]),
                  ),
            count: items.isEmpty ? null : items.length,
            action: items.isEmpty ? 'Add' : '$done of ${items.length}',
            onAction: items.isEmpty ? () => context.push('/tracker/$id/log${entry == null ? '' : '?entry=${entry.id}'}') : null,
          ),
        if (photos.isNotEmpty) sec('Photos', PhotoStrip(photos.take(12).toList(), size: 96, onTap: (p) => openPhotos(context, photos, p))),
      ],
    );
  }
}
