import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/providers.dart';
import '../../core/model/entry.dart';
import '../../core/model/enums.dart';
import '../../core/services/settings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/insets.dart';
import '../../shared/widgets/widgets.dart';
import 'detail_common.dart';
import 'locked_view.dart';
import 'photo_viewer.dart';

/// One entry. Not read while its tracker is locked and closed.
final _entryProvider = StreamProvider.autoDispose.family<Entry?, (int, int)>((ref, k) async* {
  if (!ref.watch(trackerUnlockedProvider(k.$1))) return;
  final repo = ref.read(entryRepositoryProvider);
  yield await repo.get(k.$2);
  await for (final _ in repo.changes(k.$1)) {
    yield await repo.get(k.$2);
  }
});

/// Every field of one entry, its calculated values and its photos (design 22).
class EntryScreen extends ConsumerWidget {
  const EntryScreen({required this.trackerId, required this.entryId, super.key});
  final int trackerId;
  final int entryId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = context.scheme;
    final locked = lockedFor(ref, trackerId);
    final e = locked != null ? null : ref.watch(_entryProvider((trackerId, entryId))).valueOrNull;
    final fields = ref.watch(fieldsProvider(trackerId)).valueOrNull ?? const [];
    final calc = ref.watch(calculatedProvider(trackerId)).valueOrNull;
    final photos = locked != null ? const [] : ref.watch(photosForEntryProvider(entryId)).valueOrNull ?? const [];
    final sys = ref.watch(unitSystemProvider);
    final repo = ref.read(entryRepositoryProvider);
    final inset = systemNavBarInset(context);

    Future<void> delete() async {
      final gone = await repo.delete(entryId);
      if (!context.mounted) return;
      undoBar(context, 'Entry deleted', restore: () => repo.restore(gone), purge: () => repo.purge(gone));
      Navigator.of(context).maybePop();
    }

    final rows = <(String, String, bool)>[];
    final texts = <(String, String)>[]; // text fields read as a section: label as its title, the text below
    if (e != null) {
      for (final f in fields) {
        if (f.type == FieldType.photo) continue;
        if (f.type == FieldType.text || f.type == FieldType.longNote) {
          final t = e.value(f.fieldNo)?.text?.trim() ?? '';
          if (t.isNotEmpty) texts.add((f.label, t));
          continue;
        }
        final EntryValue? v;
        if (f.type == FieldType.calculated) {
          final x = calc?.at(f.fieldNo, e.id);
          v = x == null ? null : EntryValue(fieldNo: f.fieldNo, num: x);
        } else {
          v = e.value(f.fieldNo);
        }
        final shown = formatFieldValue(f, v, sys);
        // A long list (multi select, checklist) reads better as a section than squeezed into the row's right side.
        if (shown.length > 24 && (f.type == FieldType.multiSelect || f.type == FieldType.checklist)) {
          texts.add((f.label, shown));
        } else {
          rows.add((f.label, shown, f.type == FieldType.calculated));
        }
      }
      if (e.amount != null) rows.add(('Amount', '${e.amount}', false));
    }
    return Scaffold(
      backgroundColor: c.surface,
      body: LachesisScaffold(
        header: LachesisHeader(
          title: locked != null || e == null ? '' : formatDay(e.day, weekday: true),
          subtitle: locked != null || e == null ? null : formatTime(e.timestamp),
          onBack: () => Navigator.of(context).maybePop(),
          actions: [
            if (e != null) ...[
              AppIconButton(icon: Icons.edit_rounded, semanticLabel: 'Edit entry', onPressed: () => context.push('/tracker/$trackerId/log?entry=$entryId')),
              OverflowButton(items: [LachesisMenuEntry(value: delete, label: 'Delete entry', icon: Icons.delete_rounded, danger: true)]),
            ],
          ],
        ),
        body: locked ??
            (e == null
                ? const SizedBox()
                : ListView(
                    padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, inset + 24),
                    children: [
                      LachesisScaffold.gap(),
                      if (photos.isNotEmpty) ...[
                        SizedBox(
                          height: 200,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: photos.length,
                            separatorBuilder: (_, _) => const SizedBox(width: LachesisSpace.sm),
                            itemBuilder: (_, i) => GestureDetector(
                              onTap: () => openPhotos(context, photos.cast(), photos[i]),
                              child: ClipRRect(
                                borderRadius: LachesisShape.largeR,
                                child: SizedBox(width: photos.length == 1 ? 320 : 160, height: 200, child: Hero(tag: 'photo-${photos[i].id}', child: PhotoImage(photos[i], size: 320))),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: LachesisSpace.lg),
                      ],
                      if (rows.isNotEmpty)
                        LachesisGroup(children: [
                          for (final r in rows)
                            LachesisRow(
                              title: r.$1,
                              subtitle: r.$3 ? 'calculated' : null,
                              trailing: ConstrainedBox(
                                constraints: const BoxConstraints(maxWidth: 160),
                                child: Text(r.$2, textAlign: TextAlign.right, style: LachesisType.title.copyWith(color: c.onSurface, fontFeatures: tabular)),
                              ),
                            ),
                        ]),
                      for (final (i, (label, text)) in [...texts, if (e.note != null && e.note!.isNotEmpty) ('Note', e.note!)].indexed) ...[
                        if (i > 0 || rows.isNotEmpty) const SizedBox(height: LachesisSpace.sectionGap),
                        sec(label, LachesisCard(child: Text(text, style: LachesisType.body.copyWith(color: c.onSurface)))),
                      ],
                    ],
                  )),
      ),
    );
  }
}
