import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/providers.dart';
import '../../core/domain/evolution.dart';
import '../../core/model/enums.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/day.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/widgets.dart';
import 'builder_state.dart';
import 'field_editor.dart';

const kCategories = ['Body', 'Habits', 'Life', 'Documents', 'Health', 'Money', 'Home'];

/// The form of a tracker (steps 3 of New, and Edit). [id] is the builder provider key.
List<Widget> trackerFormChildren(int id) => [
      _Basics(id),
      const SizedBox(height: 24),
      _KindSettings(id),
      _FieldsSection(id),
      const SizedBox(height: 24),
      _ArchivedFields(id),
    ];

class _Basics extends ConsumerStatefulWidget {
  const _Basics(this.id);
  final int id;
  @override
  ConsumerState<_Basics> createState() => _BasicsState();
}

class _BasicsState extends ConsumerState<_Basics> {
  late final _name = TextEditingController(text: ref.read(builderProvider(widget.id)).name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  BuilderNotifier get _n => ref.read(builderProvider(widget.id).notifier);

  @override
  Widget build(BuildContext context) {
    final p = builderProvider(widget.id);
    final icon = ref.watch(p.select((s) => s.icon));
    final color = ref.watch(p.select((s) => s.color));
    final category = ref.watch(p.select((s) => s.category));
    final locked = ref.watch(p.select((s) => s.locked));
    return Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [
      LachesisField(label: 'Name', controller: _name, hint: 'Name', onChanged: (v) => _n.setBasics(name: v), maxLength: 40, textInputAction: TextInputAction.next),
      Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
        Expanded(
          child: PickerField(
            label: 'Icon and colour',
            value: 'Change',
            onTap: () async {
              final r = await showLachesisSheet<({String icon, String color})>(
                context: context,
                expand: true,
                builder: (c) => IconColorPicker(icon: icon, color: color, onDone: (v) => Navigator.of(c).pop(v)),
              );
              if (r != null) _n.setBasics(icon: r.icon, color: r.color);
            },
            trailing: Padding(padding: const EdgeInsets.only(right: 12), child: TrackerTile(icon: icon, color: color, size: 32)),
          ),
        ),
        Expanded(
          child: PickerField(
            label: 'Category',
            value: category,
            trailing: const Padding(padding: EdgeInsets.only(right: 8), child: Icon(Icons.expand_more_rounded)),
            onTap: () async {
              final r = await showLachesisSheet<String>(context: context, title: 'Category', builder: (c) => _CategorySheet(selected: category));
              if (r != null) _n.setBasics(category: r);
            },
          ),
        ),
      ]),
      LachesisGroup(children: [
        SwitchRow(title: 'Lock this tracker', subtitle: 'Fingerprint to open, values hidden', value: locked, onChanged: (v) => _n.setBasics(locked: v)),
      ]),
    ]);
  }
}

class _CategorySheet extends StatefulWidget {
  const _CategorySheet({required this.selected});
  final String selected;
  @override
  State<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends State<_CategorySheet> {
  final _c = TextEditingController();
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(children: [
      LachesisGroup(children: [
        for (final k in {...kCategories, widget.selected})
          LachesisRow(title: k, trailing: k == widget.selected ? Icon(Icons.check_rounded, color: cs.primary) : null, onTap: () => Navigator.pop(context, k)),
      ]),
      const SizedBox(height: 12),
      LachesisField(
        controller: _c,
        hint: 'New category',
        textInputAction: TextInputAction.done,
        onSubmitted: (v) => v.trim().isEmpty ? null : Navigator.pop(context, v.trim()),
        trailing: AppIconButton(icon: Icons.check_rounded, semanticLabel: 'Use category', kind: AppIconButtonKind.plain, onPressed: () => _c.text.trim().isEmpty ? null : Navigator.pop(context, _c.text.trim())),
      ),
    ]);
  }
}

// ---- kind settings -------------------------------------------------------

class _KindSettings extends ConsumerWidget {
  const _KindSettings(this.id);
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = builderProvider(id);
    final kind = ref.watch(p.select((s) => s.kind));
    final cfg = ref.watch(p.select((s) => s.config));
    final n = ref.read(p.notifier);
    if (kind == null) return const SizedBox.shrink();
    void set(Map<String, dynamic> m) => n.setConfig(cfg.patch(m));
    Widget? body;
    switch (kind) {
      case TrackerKind.log:
        body = LachesisGroup(children: [
          SwitchRow(title: 'One entry per day', subtitle: 'Logging again on the same day opens that entry', value: cfg.oneEntryPerDay, onChanged: (v) => set({'oneEntryPerDay': v})),
        ]);
      case TrackerKind.momentLog:
        body = LachesisGroup(children: [
          SwitchRow(title: 'Predict the next one', subtitle: 'From the usual gap between entries', value: cfg.predict, onChanged: (v) => set({'predict': v})),
        ]);
      case TrackerKind.counter:
        body = LachesisCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [
            SegmentedToggle<TargetIs>(options: const [(TargetIs.limit, 'Limit'), (TargetIs.goal, 'Goal')], selected: cfg.targetIs, onChanged: (v) => set({'targetIs': v.name})),
            _IntField(
              label: cfg.targetIs == TargetIs.limit ? 'Daily limit' : 'Daily goal',
              value: cfg.target,
              unit: 'per day',
              help: 'Leave empty for none',
              onChanged: (v) => set({'target': v}),
            ),
            const SectionHeader(label: 'Step'),
            SegmentedToggle<int>(options: const [(1, '1'), (2, '2'), (5, '5'), (10, '10')], selected: cfg.step, onChanged: (v) => set({'step': v})),
          ]),
        );
      case TrackerKind.milestone:
      case TrackerKind.abstinence:
        body = LachesisCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [
            _DateField(label: 'Start date', day: cfg.startDay, onPick: (d) => set({'startDay': d})),
            if (kind == TrackerKind.milestone) ...[
              const SectionHeader(label: 'Automatic anniversaries'),
              Wrap(spacing: 8, runSpacing: LachesisChip.runSpacing, children: [
                for (final a in Anniversary.values)
                  LachesisChip(
                    label: a.label,
                    selected: cfg.anniversaries.contains(a),
                    onTap: () => set({'anniversaries': [for (final x in Anniversary.values) if ((x == a) != cfg.anniversaries.contains(x)) x.name]}),
                  ),
              ]),
            ],
          ]),
        );
      case TrackerKind.countdown:
        body = LachesisCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 16, children: [
            _DateField(label: 'Target date', day: cfg.targetDay, future: true, onPick: (d) => set({'targetDay': d})),
            SwitchRow(title: 'Keep as a milestone after', subtitle: 'Shows days ago and anniversaries', value: cfg.keepAsMilestone, onChanged: (v) => set({'keepAsMilestone': v})),
          ]),
        );
      case TrackerKind.expiry:
        body = LachesisCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
            const SectionHeader(label: 'Count as soon within'),
            SegmentedToggle<int>(options: const [(30, '30 d'), (60, '60 d'), (120, '120 d'), (180, '180 d')], selected: cfg.soonDays, onChanged: (v) => set({'soonDays': v})),
          ]),
        );
      case TrackerKind.collection:
        break;
    }
    if (body == null) return const SizedBox.shrink();
    return Padding(padding: const EdgeInsets.only(bottom: 24), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [SectionHeader(label: '${kind.label} settings'), body]));
  }
}

class _IntField extends StatefulWidget {
  const _IntField({required this.label, required this.value, required this.onChanged, this.unit, this.help});
  final String label;
  final int? value;
  final String? unit, help;
  final ValueChanged<int?> onChanged;
  @override
  State<_IntField> createState() => _IntFieldState();
}

class _IntFieldState extends State<_IntField> {
  late final _c = TextEditingController(text: widget.value?.toString() ?? '');
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LachesisField(
        label: widget.label,
        controller: _c,
        unit: widget.unit,
        helpText: widget.help,
        keyboardType: TextInputType.number,
        // 0 is no limit: it would read as reached before the first tap.
        onChanged: (v) {
          final n = int.tryParse(v.trim());
          widget.onChanged(n == null || n < 1 ? null : n);
        },
      );
}

class _DateField extends StatelessWidget {
  const _DateField({required this.label, required this.day, required this.onPick, this.future = false});
  final String label;
  final int? day;
  final bool future;
  final ValueChanged<int> onPick;
  @override
  Widget build(BuildContext context) => PickerField(
        label: label,
        icon: Icons.event_rounded,
        value: day == null ? null : formatDay(day!, weekday: true),
        placeholder: 'Pick a date',
        onTap: () async {
          final today = DateTime.now();
          final d = await showDatePickerSheet(
            context,
            title: label,
            initial: day == null ? null : dateOfDay(day!),
            first: future ? today : null,
            last: future ? null : today,
          );
          if (d != null) onPick(dayOf(d));
        },
      );
}

// ---- fields --------------------------------------------------------------

class _FieldsSection extends ConsumerWidget {
  const _FieldsSection(this.id);
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = builderProvider(id);
    final ids = ref.watch(p.select((s) => [for (final f in s.fields) if (!f.archived) f.uid].join(',')));
    final uids = ids.isEmpty ? <int>[] : ids.split(',').map(int.parse).toList();
    final c = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionHeader(label: 'Fields', count: uids.length, actionLabel: 'Add field', onAction: () => _add(context, ref, id)),
      if (uids.isNotEmpty)
        LachesisCard(
          padding: EdgeInsets.zero,
          child: ClipRRect(
            borderRadius: LachesisShape.cardR,
            child: ReorderableListView(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              proxyDecorator: (child, _, _) => Material(color: c.surfaceContainerHigh, child: child),
              onReorderItem: ref.read(p.notifier).move,
              children: [for (var i = 0; i < uids.length; i++) FieldRow(key: ValueKey(uids[i]), id: id, uid: uids[i], index: i, last: i == uids.length - 1)],
            ),
          ),
        ),
      const SizedBox(height: 12),
      AppButton(label: 'Add field', type: AppButtonType.outline, icon: Icons.add_rounded, fullWidth: true, medium: true, onPressed: () => _add(context, ref, id)),
      if (uids.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text('Hold the handle to reorder. Swipe left to archive a field. Its old values are kept.', style: LachesisType.small.copyWith(color: c.onSurfaceVariant)),
      ],
    ]);
  }
}

FieldEditorEnv _env(WidgetRef ref, int id, {DraftField? row}) {
  final s = ref.read(builderProvider(id));
  final alias = row == null ? s.nextNewAlias : s.aliases[row.uid];
  final repo = ref.read(trackerRepositoryProvider);
  return FieldEditorEnv(
    operands: [for (final o in s.operands()) if (o.alias != alias) o],
    selfAlias: alias,
    trackerId: s.trackerId,
    dateAlias: s.dateAlias,
    check: row == null || row.fieldNo == null
        ? null
        : (nd) async {
            final old = row.d;
            final t = canChangeType(old.type, nd.type);
            if (t != null) return t;
            final used = row.alias != null && s.fields.any((f) => !f.archived && f.d.type == FieldType.calculated && RegExp('(?<![A-Za-z_])${row.alias}(?![A-Za-z_(])').hasMatch(f.d.formula ?? ''));
            final u = canChangeUnit(old.unit, nd.unit, hasValues: await repo.fieldHasValues(s.trackerId!, row.fieldNo!), usedByFormula: used);
            return u ?? canChangeDisplayUnit(nd.unit, nd.displayUnit);
          },
  );
}

Future<void> _add(BuildContext context, WidgetRef ref, int id) async {
  final d = await addFieldFlow(context, _env(ref, id));
  if (d != null) ref.read(builderProvider(id).notifier).addField(d);
}

/// One row. Reads only its own [DraftField], so the rest of the form stays still.
class FieldRow extends ConsumerWidget {
  const FieldRow({required this.id, required this.uid, required this.index, required this.last, super.key});
  final int id, uid, index;
  final bool last;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = builderProvider(id);
    final f = ref.watch(p.select((s) => s.fields.firstWhere((x) => x.uid == uid)));
    final alias = ref.watch(p.select((s) => s.aliases[uid]));
    final editing = ref.watch(p.select((s) => s.editing));
    final cs = Theme.of(context).colorScheme;
    final col = context.colors;
    final aliasIdx = alias == null ? 0 : (alias.codeUnitAt(0) - 97).clamp(0, 25) % col.aliasColors.length;
    final row = Material(
      color: cs.surfaceContainer,
      child: InkWell(
        onTap: () async {
          final d = await editFieldFlow(context, _env(ref, id, row: f), initial: f.d);
          if (d != null) ref.read(p.notifier).replaceField(uid, d);
        },
        child: Container(
          decoration: BoxDecoration(border: last ? null : Border(bottom: BorderSide(color: cs.outlineVariant))),
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
          child: Row(spacing: 10, children: [
            ReorderableDragStartListener(index: index, child: SizedBox(width: 32, height: 40, child: Icon(Icons.drag_indicator_rounded, color: cs.onSurfaceVariant, size: 20))),
            Icon(typeIcon(f.d.type), color: cs.primary, size: 20),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(f.d.label.isEmpty ? 'Untitled' : f.d.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: LachesisType.title.copyWith(fontSize: 15, color: cs.onSurface)),
                Text(fieldSubtitle(f.d), maxLines: 1, overflow: TextOverflow.ellipsis, style: LachesisType.caption.copyWith(color: cs.onSurfaceVariant)),
              ]),
            ),
            if (alias != null)
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: col.aliasFill(aliasIdx), borderRadius: BorderRadius.circular(6)),
                child: Text(alias, style: LachesisType.mono(size: 13, w: 600).copyWith(color: col.aliasColors[aliasIdx])),
              ),
            Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant, size: 20),
          ]),
        ),
      ),
    );
    return MotionListItem(
      animateIn: f.fresh,
      child: Dismissible(
        key: ValueKey('d$uid'),
        direction: DismissDirection.endToStart,
        onDismissed: (_) => ref.read(p.notifier).removeField(uid),
        background: Container(
          color: col.warningContainer,
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 20),
          child: Row(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
            Icon(editing ? Icons.archive_outlined : Icons.delete_outline_rounded, color: col.onWarningContainer, size: 20),
            Text(editing && f.fieldNo != null ? 'Archive' : 'Remove', style: LachesisType.titleSmall.copyWith(color: col.onWarningContainer)),
          ]),
        ),
        child: row,
      ),
    );
  }
}

class _ArchivedFields extends ConsumerWidget {
  const _ArchivedFields(this.id);
  final int id;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = builderProvider(id);
    final ids = ref.watch(p.select((s) => [for (final f in s.fields) if (f.archived) f.uid].join(',')));
    if (ids.isEmpty) return const SizedBox.shrink();
    final uids = ids.split(',').map(int.parse).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SectionHeader(label: 'Archived fields', count: uids.length),
      LachesisGroup(children: [for (final u in uids) _ArchivedRow(id: id, uid: u)]),
    ]);
  }
}

class _ArchivedRow extends ConsumerWidget {
  const _ArchivedRow({required this.id, required this.uid});
  final int id, uid;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final f = ref.watch(builderProvider(id).select((s) => s.fields.firstWhere((x) => x.uid == uid)));
    return LachesisRow(
      title: f.d.label,
      subtitle: '${fieldSubtitle(f.d)} · values kept',
      trailing: AppButton(label: 'Restore', type: AppButtonType.tonal, compact: true, onPressed: () => ref.read(builderProvider(id).notifier).restoreField(uid)),
    );
  }
}
