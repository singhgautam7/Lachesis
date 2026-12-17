import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../home/home_providers.dart';
import '../../../core/data/providers.dart';
import '../../../core/data/tracker_repository.dart';
import '../../../core/domain/streaks.dart';
import '../../../core/theme/colors.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/theme/typography.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/widgets.dart';
import '../detail_common.dart';
import '../../../core/utils/entry_note.dart';

const _goals = [7, 14, 30, 60, 100, 180, 365, 730, 1000, 1825, 3650];

/// Days since the start or the last slip, the next goal, the slips (design 18).
class AbstinenceView extends ConsumerWidget {
  const AbstinenceView({required this.trackerId, super.key});
  final int trackerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final d = detailOf(ref, trackerId);
    if (d == null) return const SizedBox();
    final c = context.scheme;
    final today = ref.watch(todayProvider);
    final id = trackerId;
    final slips = d.entries.where((e) => !e.isNote).toList();
    final counts = photoCountsOf(d.photos);
    final notes = d.entries.where((e) => e.isNote).toList().reversed.take(3).toList();
    final start = d.tracker.config.startDay ?? TrackerRepository.createdDay(d.tracker);
    final s = abstinence(startDay: start, slipDays: [for (final e in slips) e.day], today: today);
    final again = s.lastSlipDay == today;
    final goal = s.best > s.current ? s.best : _goals.firstWhere((g) => g > s.current, orElse: () => s.current + 365);
    final left = goal - s.current;
    final repo = ref.read(entryRepositoryProvider);

    Future<void> slip() async {
      final ok = await showConfirmDialog(context, title: 'Mark a slip?', message: 'Your streak starts again from today. Your best and your total stay.', confirmLabel: 'I slipped', danger: false);
      if (ok) await repo.addSlip(id);
    }

    Future<void> note() async {
      final ctl = TextEditingController();
      final text = await showLachesisDialog<String>(
        context: context,
        title: 'Add a note',
        content: LachesisField(controller: ctl, hint: 'What helped, what happened', maxLines: 3, autofocus: true),
        actions: (dc) => [
          AppButton(label: 'Cancel', type: AppButtonType.text, medium: true, onPressed: () => Navigator.of(dc).pop()),
          AppButton(label: 'Save', medium: true, onPressed: () => Navigator.of(dc).pop(ctl.text.trim())),
        ],
      );
      ctl.dispose();
      if (text != null && text.isNotEmpty) await repo.addNote(id, text);
    }

    return DetailPage(
      bottom: again
          ? AppButton(label: 'Add a note', icon: Icons.edit_note_rounded, type: AppButtonType.tonal, fullWidth: true, onPressed: note)
          : AppButton(label: 'I slipped', type: AppButtonType.outline, fullWidth: true, onPressed: slip),
      children: [
        if (again)
          LachesisCard(
            color: c.secondaryContainer,
            padding: const EdgeInsets.all(LachesisSpace.cardPaddingHero),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Day 1, again', style: LachesisType.headerTitle.copyWith(color: c.onSecondaryContainer)),
              const SizedBox(height: 6),
              Text(s.best == 0 ? 'This is just the next knot.' : '${countText(s.best, 'day')} is still ${countText(s.best, 'day')}. Your thread keeps every one of them. This is just the next knot.', style: LachesisType.bodySmall.copyWith(color: c.onSecondaryContainer)),
            ]),
          )
        else
          BigNumber(value: '${s.current}', label: 'Without ${d.tracker.name.replaceFirst(RegExp(r'^no ', caseSensitive: false), '')}', unit: s.current == 1 ? 'day' : 'days', sub: 'Since ${formatDay(s.lastSlipDay ?? start, weekday: true)}'),
        if (!again)
          LachesisCard(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Pair(
                s.best > s.current ? 'Next: best streak' : 'Next goal',
                '$left ${left == 1 ? 'day' : 'days'} to go',
                leftStyle: LachesisType.titleSmall.copyWith(color: c.onSurface),
                rightStyle: LachesisType.titleSmall.copyWith(color: c.tertiary, fontFeatures: tabular),
              ),
              const SizedBox(height: LachesisSpace.md),
              LachesisProgress(percent: s.current / goal * 100),
              const SizedBox(height: 6),
              Align(alignment: Alignment.centerRight, child: Text('$goal d', style: LachesisType.small.copyWith(color: c.onSurfaceVariant, fontFeatures: tabular))),
            ]),
          ),
        StatsRow([('Current', countText(s.current, 'day')), ('Best streak', countText(s.best, 'day')), ('Total', countText(s.total, 'day'))]),
        if (slips.isNotEmpty)
          sec(
            'Slips',
            LachesisGroup(children: [
              for (final e in slips.reversed.take(3))
                LachesisRow(
                  key: ValueKey(e.id),
                  title: formatDay(e.day),
                  subtitle: e.note == null || e.note!.isEmpty ? null : e.note,
                  trailing: entryMarks(context, photos: counts[e.id] ?? 0, note: hasNote(d.fields, e)),
                  chevron: true,
                  onTap: () => context.push('/tracker/$id/entry/${e.id}'),
                ),
            ]),
            count: slips.length,
            action: slips.length > 3 ? 'See all' : null,
            onAction: () => context.push('/tracker/$id/entries'),
          ),
        if (notes.isNotEmpty)
          sec('Notes', LachesisGroup(children: [for (final e in notes) LachesisRow(
                // One line of the note here; the entry page shows all of it.
                key: ValueKey(e.id), title: e.note ?? '', subtitle: formatDay(e.day), chevron: true, onTap: () => context.push('/tracker/$id/entry/${e.id}'))])),
      ],
    );
  }
}
