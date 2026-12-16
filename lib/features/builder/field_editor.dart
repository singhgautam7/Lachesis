import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/data/drafts.dart';
import '../../core/formula/formula.dart';
import '../../core/model/config.dart';
import '../../core/model/enums.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/app_theme.dart';
import '../../core/units/units.dart';
import '../../shared/widgets/widgets.dart';
import '../calculated/calculated_editor.dart';

const _typeIcons = <FieldType, IconData>{
  FieldType.number: Icons.tag_rounded,
  FieldType.text: Icons.short_text_rounded,
  FieldType.longNote: Icons.notes_rounded,
  FieldType.photo: Icons.photo_camera_outlined,
  FieldType.yesNo: Icons.toggle_on_outlined,
  FieldType.rating: Icons.star_outline_rounded,
  FieldType.singleSelect: Icons.radio_button_checked_rounded,
  FieldType.multiSelect: Icons.checklist_rounded,
  FieldType.duration: Icons.timer_outlined,
  FieldType.dateTime: Icons.event_outlined,
  FieldType.counter: Icons.exposure_plus_1_rounded,
  FieldType.slider: Icons.tune_rounded,
  FieldType.checklist: Icons.checklist_rtl_rounded,
  FieldType.calculated: Icons.functions_rounded,
};

IconData typeIcon(FieldType t) => _typeIcons[t] ?? Icons.tag_rounded;

/// "Number · kg · required"
String fieldSubtitle(FieldDraft d) {
  final c = d.config;
  final parts = <String>[
    d.type.label,
    if (d.type == FieldType.calculated) (d.unit ?? '') else if (d.unit != null && d.unit!.isNotEmpty) d.unit!,
    if (d.type == FieldType.number && c.decimals != null && c.decimals! > 0) '${c.decimals} decimal${c.decimals == 1 ? '' : 's'}',
    if (d.type == FieldType.photo) 'max ${c.maxPhotos}',
    if (d.isRequired) 'required',
  ]..removeWhere((e) => e.isEmpty);
  return parts.join(' · ');
}

/// Everything the editor needs from the form around it.
class FieldEditorEnv {
  const FieldEditorEnv({this.operands = const [], this.selfAlias, this.trackerId, this.dateAlias, this.check, this.lockedType = false});

  /// Operands of the other fields, for a calculated field.
  final List<FormulaOperand> operands;
  final String? selfAlias, dateAlias;
  final int? trackerId;

  /// Evolution rules of an existing field. Returns the message that blocks, or null.
  final Future<String?> Function(FieldDraft)? check;
  final bool lockedType;
}

/// Type picker, then the editor of that type. Returns the field, or null when cancelled.
Future<FieldDraft?> addFieldFlow(BuildContext context, FieldEditorEnv env) async {
  final t = await showLachesisSheet<FieldType>(
    context: context,
    title: 'Add a field',
    builder: (c) => GridView.count(
      crossAxisCount: 3,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 1.15,
      children: [for (final t in FieldType.values) _TypeTile(t)],
    ),
  );
  if (t == null || !context.mounted) return null;
  return editFieldFlow(context, env, type: t);
}

class _TypeTile extends StatelessWidget {
  const _TypeTile(this.type);
  final FieldType type;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Pressable(
      onTap: () => Navigator.pop(context, type),
      child: Container(
        decoration: BoxDecoration(
          color: c.surfaceContainer,
          borderRadius: LachesisShape.largeR,
          border: Border.all(color: c.outlineVariant),
        ),
        alignment: Alignment.center,
        padding: const EdgeInsets.all(4),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Icon(typeIcon(type), color: c.primary, size: 24),
          const SizedBox(height: 6),
          Text(type.label, textAlign: TextAlign.center, style: LachesisType.caption.copyWith(color: c.onSurface, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }
}

/// Opens the editor of [initial], or of a new field of [type].
Future<FieldDraft?> editFieldFlow(BuildContext context, FieldEditorEnv env, {FieldDraft? initial, FieldType? type}) {
  final t = initial?.type ?? type!;
  if (t == FieldType.calculated) {
    return openCalculatedEditor(context, env, initial: initial);
  }
  return showLachesisSheet<FieldDraft>(
    context: context,
    title: '${t.label} field',
    builder: (c) => FieldEditor(type: t, initial: initial, env: env),
  );
}

double? _p(String s) => double.tryParse(s.trim().replaceAll(',', '.'));
String _s(double? v) => v == null ? '' : (v == v.roundToDouble() ? v.round().toString() : v.toString());

class FieldEditor extends StatefulWidget {
  const FieldEditor({required this.type, required this.env, this.initial, super.key});
  final FieldType type;
  final FieldDraft? initial;
  final FieldEditorEnv env;

  @override
  State<FieldEditor> createState() => _FieldEditorState();
}

class _FieldEditorState extends State<FieldEditor> {
  late final FieldType _type = widget.type;
  late final FieldConfig _c0 = widget.initial?.config ?? const FieldConfig();
  late final _name = TextEditingController(text: widget.initial?.label ?? '');
  late final _min = TextEditingController(text: _type == FieldType.duration ? _s(_c0.min == null ? null : _c0.min! / 60) : _s(_c0.min));
  late final _max = TextEditingController(text: _type == FieldType.duration ? _s(_c0.max == null ? null : _c0.max! / 60) : _s(_c0.max));
  late final _step = TextEditingController(text: _s(_c0.step ?? 1));
  late final _len = TextEditingController(text: _c0.maxLength?.toString() ?? '');
  late String? _unit = widget.initial?.unit;
  late bool _req = widget.initial?.isRequired ?? false;
  late int _decimals = _c0.decimals ?? (widget.initial == null ? 0 : 0);
  late bool _warn = _c0.softWarnPct != null;
  late bool _fill = _c0.fillFromLast;
  late bool _masked = _c0.masked;
  late int _photos = _c0.maxPhotos;
  late bool _compare = _c0.inCompare;
  late int _stars = _c0.stars;
  late bool _scale = _c0.chartAsScale;
  late bool _future = _c0.allowFuture;
  late bool _time = _c0.withTime;
  late List<SelectOption> _opts = [..._c0.options];
  late final Set<String> _oldIds = {for (final o in _c0.options) o.id};
  final Map<String, TextEditingController> _optCtl = {};
  String? _error, _nameError, _rangeError;
  bool _busy = false;

  TextEditingController _ctl(SelectOption o) => _optCtl.putIfAbsent(o.id, () => TextEditingController(text: o.label));

  @override
  void dispose() {
    for (final c in [_name, _min, _max, _step, _len, ..._optCtl.values]) {
      c.dispose();
    }
    super.dispose();
  }

  void _addOption() => setState(() {
        var n = 1;
        while (_opts.any((o) => o.id == 'o$n')) {
          n++;
        }
        _opts = [..._opts, SelectOption(id: 'o$n', label: '')];
      });

  void _removeOption(SelectOption o) => setState(() {
        _opts = _oldIds.contains(o.id) ? [for (final x in _opts) x.id == o.id ? SelectOption(id: x.id, label: x.label, archived: true) : x] : [..._opts]..remove(o);
      });

  Future<void> _save() async {
    final name = _name.text.trim();
    String? ne, re;
    if (name.isEmpty) ne = 'Give it a name';
    final mn = _p(_min.text), mx = _p(_max.text);
    if (mn != null && mx != null && mn > mx) re = 'Min is above max';
    final isSel = _type == FieldType.singleSelect || _type == FieldType.multiSelect;
    final opts = [for (final o in _opts) SelectOption(id: o.id, label: _ctl(o).text.trim(), archived: o.archived)];
    if (isSel && re == null && !opts.any((o) => !o.archived && o.label.isNotEmpty)) re = 'Add at least one option';
    if (_type == FieldType.slider && re == null && (mn == null || mx == null || mn >= mx)) re = 'Set a min below the max';
    if (ne != null || re != null) {
      setState(() {
        _nameError = ne;
        _rangeError = re;
      });
      return;
    }
    final k = _type == FieldType.duration ? 60.0 : 1.0;
    final cfg = FieldConfig(
      decimals: _type == FieldType.number ? _decimals : null,
      min: mn == null ? null : mn * k,
      max: mx == null ? null : mx * k,
      step: (_type == FieldType.counter || _type == FieldType.slider) ? (_p(_step.text) ?? 1) : null,
      softWarnPct: (_type == FieldType.number || _type == FieldType.duration) && _warn ? (_c0.softWarnPct ?? 50) : null,
      fillFromLast: _type == FieldType.number && _fill,
      maxLength: int.tryParse(_len.text.trim()),
      masked: _type == FieldType.text && _masked,
      maxPhotos: _photos,
      inCompare: _compare,
      stars: _stars,
      options: isSel ? [for (final o in opts) if (o.label.isNotEmpty || _oldIds.contains(o.id)) o] : const [],
      chartAsScale: _type == FieldType.singleSelect && _scale,
      allowFuture: _future,
      withTime: _time,
    );
    final d = FieldDraft(
      label: name,
      type: _type,
      unit: (_type == FieldType.number || _type == FieldType.slider || _type == FieldType.counter) ? (_unit?.isEmpty ?? true ? null : _unit) : null,
      displayUnit: widget.initial?.displayUnit,
      isRequired: _req,
      config: cfg,
      role: widget.initial?.role,
    );
    setState(() => _busy = true);
    final msg = await widget.env.check?.call(d);
    if (!mounted) return;
    if (msg != null) {
      setState(() {
        _error = msg;
        _busy = false;
      });
      return;
    }
    Navigator.pop(context, d);
  }

  @override
  Widget build(BuildContext context) {
    final isNum = _type == FieldType.number;
    final hasUnit = isNum || _type == FieldType.slider || _type == FieldType.counter;
    final isSel = _type == FieldType.singleSelect || _type == FieldType.multiSelect;
    final minMax = isNum || _type == FieldType.slider || _type == FieldType.counter || _type == FieldType.duration;
    final dur = _type == FieldType.duration;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      LachesisField(label: 'Name', controller: _name, errorText: _nameError, autofocus: widget.initial == null, onChanged: (_) => _nameError == null ? null : setState(() => _nameError = null)),
      const SizedBox(height: 18),
      if (isNum) ...[
        const SectionHeader(label: 'Number type'),
        SegmentedToggle<bool>(options: const [(false, 'Whole'), (true, 'Decimal')], selected: _decimals > 0, onChanged: (v) => setState(() => _decimals = v ? 1 : 0)),
        ExpandCollapse(
          expanded: _decimals > 0,
          child: Padding(
            padding: const EdgeInsets.only(top: 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const SectionHeader(label: 'Decimals'),
              SegmentedToggle<int>(options: const [(1, '1'), (2, '2'), (3, '3')], selected: _decimals.clamp(1, 3), onChanged: (v) => setState(() => _decimals = v)),
            ]),
          ),
        ),
        const SizedBox(height: 18),
      ],
      if (hasUnit) ...[
        PickerField(
          label: 'Unit',
          value: _unit,
          placeholder: 'None',
          trailing: const Icon(Icons.expand_more_rounded),
          helpText: unitById(_unit)?.family == UnitFamily.weight || unitById(_unit)?.family == UnitFamily.length ? 'Converted to the other system in Settings' : null,
          onTap: () async {
            final u = await showLachesisSheet<String>(context: context, title: 'Unit', expand: true, builder: (c) => UnitPicker(selected: _unit));
            if (u != null) setState(() => _unit = u.isEmpty ? null : u);
          },
        ),
        const SizedBox(height: 18),
      ],
      if (minMax) ...[
        Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
          Expanded(child: _num('Min', _min, dur ? 'min' : null, _rangeError)),
          Expanded(child: _num('Max', _max, dur ? 'min' : null, null)),
        ]),
        const SizedBox(height: 18),
      ],
      if (_type == FieldType.counter || _type == FieldType.slider) ...[_num('Step', _step, null, null), const SizedBox(height: 18)],
      if (_type == FieldType.text || _type == FieldType.longNote) ...[_num('Max characters', _len, null, null), const SizedBox(height: 18)],
      if (_type == FieldType.photo) ...[
        const SectionHeader(label: 'Max photos per entry'),
        SegmentedToggle<int>(options: const [(1, '1'), (2, '2'), (4, '4'), (10, '10')], selected: _photos, onChanged: (v) => setState(() => _photos = v)),
        const SizedBox(height: 18),
      ],
      if (_type == FieldType.rating) ...[
        const SectionHeader(label: 'Stars'),
        SegmentedToggle<int>(options: const [(3, '3'), (5, '5'), (10, '10')], selected: _stars, onChanged: (v) => setState(() => _stars = v)),
        const SizedBox(height: 18),
      ],
      if (isSel) ...[
        SectionHeader(label: 'Options', count: _opts.where((o) => !o.archived).length, actionLabel: 'Add', onAction: _addOption),
        LachesisGroup(children: [
          for (final o in _opts)
            if (!o.archived)
              Padding(
                key: ValueKey(o.id),
                padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _ctl(o),
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(hintText: 'Option', border: InputBorder.none),
                    ),
                  ),
                  AppIconButton(icon: Icons.close_rounded, kind: AppIconButtonKind.plain, semanticLabel: 'Remove option', onPressed: () => _removeOption(o)),
                ]),
              ),
        ]),
        if (_rangeError != null && !minMax) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_rangeError!, style: LachesisType.caption.copyWith(color: Theme.of(context).colorScheme.error))),
        const SizedBox(height: 18),
        if (_type == FieldType.singleSelect) ...[
          LachesisGroup(children: [SwitchRow(title: 'Chart as a scale', subtitle: 'Top option is highest', value: _scale, onChanged: (v) => setState(() => _scale = v))]),
          const SizedBox(height: 18),
        ],
      ],
      LachesisGroup(children: [
        SwitchRow(title: 'Required', value: _req, onChanged: (v) => setState(() => _req = v)),
        if (isNum || dur) SwitchRow(title: 'Warn if far from the last entry', subtitle: 'Catches 7.5 typed instead of 75', value: _warn, onChanged: (v) => setState(() => _warn = v)),
        if (isNum) SwitchRow(title: 'Fill from the last entry', value: _fill, onChanged: (v) => setState(() => _fill = v)),
        if (_type == FieldType.text) SwitchRow(title: 'Hide the value', subtitle: 'Shown as dots', value: _masked, onChanged: (v) => setState(() => _masked = v)),
        if (_type == FieldType.photo) SwitchRow(title: 'Show in photo compare', value: _compare, onChanged: (v) => setState(() => _compare = v)),
        if (_type == FieldType.dateTime) SwitchRow(title: 'Allow future dates', value: _future, onChanged: (v) => setState(() => _future = v)),
        if (_type == FieldType.dateTime) SwitchRow(title: 'Include the time', value: _time, onChanged: (v) => setState(() => _time = v)),
      ]),
      if (_error != null) Padding(padding: const EdgeInsets.only(top: 12), child: Text(_error!, style: LachesisType.caption.copyWith(color: Theme.of(context).colorScheme.error))),
      const SizedBox(height: 18),
      AppButton(label: 'Save field', fullWidth: true, isLoading: _busy, onPressed: _busy ? null : _save),
      const SizedBox(height: 8),
    ]);
  }

  Widget _num(String label, TextEditingController c, String? unit, String? err) => LachesisField(
        label: label,
        controller: c,
        unit: unit,
        errorText: err,
        keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]'))],
        onChanged: (_) => err == null ? null : setState(() => _rangeError = null),
      );
}

/// Search, family chips and the unit list. Pops the unit id, or text typed by the user.
class UnitPicker extends StatefulWidget {
  const UnitPicker({this.selected, super.key});
  final String? selected;
  @override
  State<UnitPicker> createState() => _UnitPickerState();
}

class _UnitPickerState extends State<UnitPicker> {
  final _q = TextEditingController();
  UnitFamily? _fam;

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = _q.text.trim().toLowerCase();
    final list = [
      for (final u in kUnits)
        if ((_fam == null || u.family == _fam) && (q.isEmpty || u.id.toLowerCase().contains(q) || u.name.toLowerCase().contains(q))) u,
    ];
    final c = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SearchField(controller: _q, hint: 'Search units or type your own', onChanged: (_) => setState(() {})),
      const SizedBox(height: 12),
      SizedBox(
        height: 48,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final f in UnitFamily.values)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: Center(child: LachesisChip(label: f.name[0].toUpperCase() + f.name.substring(1), selected: _fam == f, onTap: () => setState(() => _fam = _fam == f ? null : f))),
            ),
        ]),
      ),
      const SizedBox(height: 4),
      LachesisGroup(children: [
        if (widget.selected != null) LachesisRow(title: 'No unit', onTap: () => Navigator.pop(context, '')),
        for (final u in list)
          LachesisRow(
            title: u.id,
            subtitle: u.name,
            trailing: u.id == widget.selected ? Icon(Icons.check_rounded, color: c.primary) : null,
            onTap: () => Navigator.pop(context, u.id),
          ),
        if (q.isNotEmpty && !kUnits.any((u) => u.id.toLowerCase() == q))
          LachesisRow(title: 'Use "${_q.text.trim()}"', subtitle: 'Custom unit, never converted', onTap: () => Navigator.pop(context, _q.text.trim())),
      ]),
    ]);
  }
}
