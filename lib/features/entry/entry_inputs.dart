import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/model/config.dart';
import '../../core/model/entry.dart';
import '../../core/model/enums.dart';
import '../../core/model/field.dart';
import '../../core/theme/app_theme.dart';
import '../../core/units/units.dart';
import '../../core/utils/day.dart';
import '../../core/utils/formatters.dart';
import '../../shared/widgets/widgets.dart';

String plainNumber(double v, int? dec) {
  var s = v.toStringAsFixed(dec ?? 3);
  if (dec == null && s.contains('.')) s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  return s;
}

double? _parse(String s) => double.tryParse(s.trim().replaceAll(',', '.'));

/// The input of one field. It keeps its own controllers, so typing here rebuilds nothing else.
/// Values are shown in the display unit and handed up in the base unit.
class FieldInput extends StatefulWidget {
  const FieldInput({required this.field, required this.system, required this.onChanged, this.initial, this.error, super.key});
  final Field field;
  final UnitSystem system;
  final EntryValue? initial;
  final String? error;
  final ValueChanged<EntryValue?> onChanged;

  @override
  State<FieldInput> createState() => _FieldInputState();
}

class _FieldInputState extends State<FieldInput> {
  Field get f => widget.field;
  FieldConfig get cfg => f.config;
  late final TextEditingController _c = TextEditingController(text: _initialText());
  late final TextEditingController _m = TextEditingController(text: _initialMinutes());
  late final TextEditingController _add = TextEditingController();
  late double? _num = widget.initial?.num;
  late String? _text = widget.initial?.text;
  late List<String> _list = [...?widget.initial?.list];

  String _initialText() {
    final v = widget.initial;
    switch (f.type) {
      case FieldType.number || FieldType.counter:
        return v?.num == null ? '' : plainNumber(toShown(f, v!.num!, widget.system), cfg.decimals);
      case FieldType.text || FieldType.longNote:
        return v?.text ?? '';
      case FieldType.duration:
        return v?.num == null ? '' : '${v!.num! ~/ 3600}';
      default:
        return '';
    }
  }

  String _initialMinutes() => widget.initial?.num == null ? '' : '${(widget.initial!.num! % 3600) ~/ 60}';

  @override
  void dispose() {
    _c.dispose();
    _m.dispose();
    _add.dispose();
    super.dispose();
  }

  void _emit({double? n, String? t, List<String>? l}) =>
      widget.onChanged(n == null && t == null && l == null ? null : EntryValue(fieldNo: f.fieldNo, num: n, text: t, list: l));

  String get _label => f.label;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final err = widget.error;
    switch (f.type) {
      case FieldType.number:
      case FieldType.counter:
        final unit = shownUnit(f, widget.system);
        return LachesisField(
          label: _label,
          controller: _c,
          unit: unit == null || unit.isEmpty ? null : unit,
          errorText: err,
          keyboardType: TextInputType.numberWithOptions(decimal: f.type == FieldType.number && (cfg.decimals ?? 1) > 0, signed: (cfg.min ?? -1) < 0),
          inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,\-]'))],
          textInputAction: TextInputAction.next,
          onChanged: (s) {
            final x = _parse(s);
            _emit(n: x == null ? null : toStored(f, x, widget.system));
          },
        );
      case FieldType.text:
      case FieldType.longNote:
        return LachesisField(
          label: _label,
          controller: _c,
          errorText: err,
          maxLines: f.type == FieldType.longNote ? 6 : 1,
          minLines: f.type == FieldType.longNote ? 3 : null,
          maxLength: cfg.maxLength,
          textInputAction: f.type == FieldType.text ? TextInputAction.next : null,
          onChanged: (s) => _emit(t: s.trim().isEmpty ? null : s),
        );
      case FieldType.yesNo:
        return _Labeled(
          _label,
          err,
          SegmentedToggle<int>(
            options: const [(1, 'Yes'), (0, 'No')],
            selected: _num?.round() ?? -1,
            onChanged: (v) {
              setState(() => _num = v.toDouble());
              _emit(n: v.toDouble());
            },
          ),
        );
      case FieldType.rating:
        return _Labeled(
          _label,
          err,
          StarRating(
            value: _num?.round() ?? 0,
            max: cfg.stars,
            size: 32,
            onChanged: (v) {
              setState(() => _num = v == 0 ? null : v.toDouble());
              _emit(n: _num);
            },
          ),
        );
      case FieldType.singleSelect:
        return _Labeled(
          _label,
          err,
          Wrap(spacing: 8, runSpacing: LachesisChip.runSpacing, children: [
            for (final o in cfg.options)
              if (!o.archived || _text == o.id)
                LachesisChip(
                  label: o.label,
                  selected: _text == o.id,
                  onTap: () {
                    setState(() => _text = _text == o.id ? null : o.id);
                    _emit(t: _text);
                  },
                ),
          ]),
        );
      case FieldType.multiSelect:
        return _Labeled(
          _label,
          err,
          Wrap(spacing: 8, runSpacing: LachesisChip.runSpacing, children: [
            for (final o in cfg.options)
              if (!o.archived || _list.contains(o.id))
                LachesisChip(
                  label: o.label,
                  selected: _list.contains(o.id),
                  onTap: () {
                    setState(() => _list = _list.contains(o.id) ? ([..._list]..remove(o.id)) : [..._list, o.id]);
                    _emit(l: _list.isEmpty ? null : _list);
                  },
                ),
          ]),
        );
      case FieldType.duration:
        void dur() {
          final h = _parse(_c.text), m = _parse(_m.text);
          _emit(n: h == null && m == null ? null : (h ?? 0) * 3600 + (m ?? 0) * 60);
        }
        return _Labeled(
          _label,
          err,
          Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
            Expanded(child: LachesisField(controller: _c, unit: 'h', keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], onChanged: (_) => dur())),
            Expanded(child: LachesisField(controller: _m, unit: 'min', keyboardType: TextInputType.number, inputFormatters: [FilteringTextInputFormatter.digitsOnly], onChanged: (_) => dur())),
          ]),
        );
      case FieldType.dateTime:
        final d = _num == null ? null : DateTime.fromMillisecondsSinceEpoch(_num!.round());
        return PickerField(
          label: _label,
          icon: Icons.event_rounded,
          value: d == null ? null : '${formatDay(dayOf(d), weekday: true)}${cfg.withTime ? ', ${formatTime(d)}' : ''}',
          placeholder: 'Pick a date',
          errorText: err,
          trailing: d == null || f.isRequired
              ? null
              : AppIconButton(icon: Icons.close_rounded, kind: AppIconButtonKind.plain, semanticLabel: 'Clear', onPressed: () {
                  setState(() => _num = null);
                  _emit();
                }),
          onTap: () async {
            final now = DateTime.now();
            final p = await showDatePickerSheet(context, title: _label, initial: d, last: cfg.allowFuture ? null : now);
            if (p == null || !mounted) return;
            var at = p;
            if (cfg.withTime) {
              final t = await showTimePicker(context: this.context, initialTime: TimeOfDay.fromDateTime(d ?? now));
              if (t == null || !mounted) return;
              at = DateTime(p.year, p.month, p.day, t.hour, t.minute);
            }
            setState(() => _num = at.millisecondsSinceEpoch.toDouble());
            _emit(n: _num);
          },
        );
      case FieldType.slider:
        final lo = cfg.min ?? 0, hi = (cfg.max ?? 10) > lo ? (cfg.max ?? 10) : lo + 1, step = cfg.step ?? 1;
        final v = (_num ?? lo).clamp(lo, hi).toDouble();
        final unit = shownUnit(f, widget.system);
        return _Labeled(
          _label,
          err,
          Row(children: [
            Expanded(
              child: Slider(
                value: v,
                min: lo,
                max: hi,
                divisions: ((hi - lo) / step).round().clamp(1, 1000),
                onChanged: (x) {
                  setState(() => _num = x);
                  _emit(n: x);
                },
              ),
            ),
            SizedBox(
              width: 72,
              child: Text('${plainNumber(v, step < 1 ? 1 : 0)}${unit == null ? '' : ' $unit'}', textAlign: TextAlign.right, style: LachesisType.title.copyWith(color: c.onSurface, fontFeatures: const [FontFeature.tabularFigures()])),
            ),
          ]),
        );
      case FieldType.checklist:
        void push() => _emit(l: _list.isEmpty ? null : _list);
        void addItem(String s) {
          final t = s.trim().replaceAll('|', '/');
          if (t.isEmpty) return;
          final id = _list.map((e) => int.tryParse(e.split('|').first) ?? 0).fold<int>(0, (a, b) => a > b ? a : b) + 1;
          setState(() => _list = [..._list, '$id|$t|0']);
          _add.clear();
          push();
        }
        return _Labeled(
          _label,
          err,
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final (i, raw) in _list.indexed)
              Builder(builder: (_) {
                final p = raw.split('|');
                final done = p.length > 2 && p[2] == '1';
                return Row(key: ValueKey(p.first), children: [
                  Checkbox(
                    value: done,
                    onChanged: (v) {
                      setState(() => _list = [..._list]..[i] = '${p[0]}|${p[1]}|${v == true ? 1 : 0}');
                      push();
                    },
                  ),
                  Expanded(child: Text(p.length > 1 ? p[1] : '', style: LachesisType.body.copyWith(color: c.onSurface, decoration: done ? TextDecoration.lineThrough : null))),
                  AppIconButton(icon: Icons.close_rounded, kind: AppIconButtonKind.plain, semanticLabel: 'Remove item', onPressed: () {
                    setState(() => _list = [..._list]..removeAt(i));
                    push();
                  }),
                ]);
              }),
            LachesisField(
              controller: _add,
              hint: 'Add an item',
              textInputAction: TextInputAction.done,
              onSubmitted: addItem,
              trailing: AppIconButton(icon: Icons.add_rounded, kind: AppIconButtonKind.plain, semanticLabel: 'Add item', onPressed: () => addItem(_add.text)),
            ),
          ]),
        );
      case FieldType.photo:
      case FieldType.calculated:
        return const SizedBox.shrink();
    }
  }
}

class _Labeled extends StatelessWidget {
  const _Labeled(this.label, this.error, this.child);
  final String label;
  final String? error;
  final Widget child;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label.toUpperCase(), style: LachesisType.label.copyWith(color: error != null ? c.error : c.onSurfaceVariant)),
      const SizedBox(height: LachesisSpace.sm),
      child,
      if (error != null)
        Padding(padding: const EdgeInsets.only(top: 6), child: Text(error!, style: LachesisType.caption.copyWith(color: c.error))),
    ]);
  }
}
