import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/providers.dart';
import '../../core/model/enums.dart';
import '../../core/model/field.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/day.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/widgets.dart';
import 'detail_common.dart' show tabular;
import 'entry_filter.dart';

/// Search, dates, photos, notes and tags for one tracker. Pops the new [EntryFilter].
class EntryFilterScreen extends ConsumerStatefulWidget {
  const EntryFilterScreen({required this.trackerId, this.initial = EntryFilter.empty, super.key});
  final int trackerId;
  final EntryFilter initial;

  @override
  ConsumerState<EntryFilterScreen> createState() => _EntryFilterScreenState();
}

class _EntryFilterScreenState extends ConsumerState<EntryFilterScreen> {
  late EntryFilter _f = widget.initial;
  late final TextEditingController _q = TextEditingController(text: widget.initial.query);

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _pickDay(bool from) async {
    final cur = from ? _f.fromDay : _f.toDay;
    final d = await showDatePickerSheet(context, initial: cur == null ? null : dateOfDay(cur), title: from ? 'From' : 'To');
    if (d == null || !mounted) return;
    setState(() => _f = from ? _f.copyWith(fromDay: dayOf(d)) : _f.copyWith(toDay: dayOf(d)));
  }

  void _toggle(int no, String id) {
    final m = {for (final e in _f.options.entries) e.key: {...e.value}};
    final s = m.putIfAbsent(no, () => {});
    s.contains(id) ? s.remove(id) : s.add(id);
    setState(() => _f = _f.copyWith(options: m));
  }

  Widget _dayRow(String label, int? day, bool from) => LachesisRow(
        title: label,
        onTap: () => _pickDay(from),
        trailing: day == null
            ? Icon(Icons.chevron_right_rounded, size: 20, color: context.scheme.onSurfaceVariant)
            : Row(mainAxisSize: MainAxisSize.min, children: [
                Text(formatDay(day), style: LachesisType.body.copyWith(color: context.scheme.primary, fontFeatures: tabular)),
                AppIconButton(icon: Icons.close_rounded, semanticLabel: 'Clear $label', size: 32, glyphSize: 16, kind: AppIconButtonKind.plain, onPressed: () => setState(() => _f = from ? _f.copyWith(fromDay: null) : _f.copyWith(toDay: null))),
              ]),
      );

  @override
  Widget build(BuildContext context) {
    final fields = ref.watch(fieldsProvider(widget.trackerId)).valueOrNull ?? const <Field>[];
    final live = [for (final f in fields) if (f.archivedAt == null) f];
    final hasPhotoField = live.any((f) => f.type == FieldType.photo);
    final selects = [for (final f in live) if ((f.type == FieldType.singleSelect || f.type == FieldType.multiSelect) && f.config.options.any((o) => !o.archived)) f];
    return Scaffold(
      backgroundColor: context.scheme.surface,
      body: LachesisFormScaffold(
        title: 'Filter',
        onClose: () => context.pop(),
        headerActions: [
          if (!_f.copyWith(query: _q.text).isEmpty)
            TextButton(
              onPressed: () => setState(() {
                _f = EntryFilter.empty;
                _q.clear();
              }),
              child: const Text('Clear'),
            ),
        ],
        submitLabel: 'Apply',
        onSubmit: () => context.pop(_f.copyWith(query: _q.text.trim())),
        children: [
          const SectionHeader(label: 'Search'),
          SearchField(controller: _q, hint: 'Notes and text', onChanged: (_) => setState(() {})),
          const SizedBox(height: LachesisSpace.sectionGap),
          const SectionHeader(label: 'Dates'),
          LachesisGroup(children: [_dayRow('From', _f.fromDay, true), _dayRow('To', _f.toDay, false)]),
          const SizedBox(height: LachesisSpace.sectionGap),
          const SectionHeader(label: 'Show'),
          Wrap(spacing: LachesisSpace.sm, runSpacing: LachesisChip.runSpacing, children: [
            if (hasPhotoField) LachesisChip(label: 'With photos', selected: _f.withPhotos, onTap: () => setState(() => _f = _f.copyWith(withPhotos: !_f.withPhotos))),
            LachesisChip(label: 'With a note', selected: _f.withNote, onTap: () => setState(() => _f = _f.copyWith(withNote: !_f.withNote))),
          ]),
          for (final f in selects) ...[
            const SizedBox(height: LachesisSpace.sectionGap),
            SectionHeader(label: f.label),
            _Options(field: f, chosen: _f.options[f.fieldNo] ?? const {}, onToggle: (id) => _toggle(f.fieldNo, id)),
          ],
        ],
      ),
    );
  }
}

/// A wrap of chips; a search box first when there are many.
class _Options extends StatefulWidget {
  const _Options({required this.field, required this.chosen, required this.onToggle});
  final Field field;
  final Set<String> chosen;
  final ValueChanged<String> onToggle;

  @override
  State<_Options> createState() => _OptionsState();
}

class _OptionsState extends State<_Options> {
  final _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final all = [for (final o in widget.field.config.options) if (!o.archived) o];
    final q = _q.text.trim().toLowerCase();
    final shown = [for (final o in all) if (q.isEmpty || widget.chosen.contains(o.id) || o.label.toLowerCase().contains(q)) o];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (all.length > 12) ...[
        SearchField(controller: _q, hint: 'Find in ${widget.field.label}', onChanged: (_) => setState(() {})),
        const SizedBox(height: LachesisSpace.sm),
      ],
      Wrap(spacing: LachesisSpace.sm, runSpacing: LachesisChip.runSpacing, children: [
        for (final o in shown) LachesisChip(label: o.label, selected: widget.chosen.contains(o.id), onTap: () => widget.onToggle(o.id)),
      ]),
    ]);
  }
}
