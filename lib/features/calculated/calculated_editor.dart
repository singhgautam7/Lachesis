import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/drafts.dart';
import '../../core/data/providers.dart';
import '../../core/formula/formula.dart';
import '../../core/model/config.dart';
import '../../core/model/enums.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/day.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/insets.dart';
import '../../shared/widgets/widgets.dart';
import '../builder/field_editor.dart';
import 'formula_guide_screen.dart';

int aliasColorIndex(String alias) => alias.codeUnits.fold<int>(0, (a, c) => a + c - 97) % 4;

/// Source text colouring: tokens by kind, issues underlined. The spans' text equals the
/// source text, so the caret and selection behave normally.
class FormulaController extends TextEditingController {
  FormulaController({super.text});
  List<FormulaIssue> issues = const [];
  Set<String> known = const {};

  @override
  TextSpan buildTextSpan({required BuildContext context, TextStyle? style, required bool withComposing}) {
    final t = text;
    if (t.isEmpty) return TextSpan(style: style, text: t);
    final cs = Theme.of(context).colorScheme;
    final col = Theme.of(context).extension<LachesisColors>()!;
    final toks = tokenizeFormula(t);
    final cuts = <int>{0, t.length};
    for (final k in toks) {
      cuts..add(k.start)..add(k.end);
    }
    for (final i in issues) {
      cuts..add(i.start.clamp(0, t.length))..add(i.end.clamp(0, t.length));
    }
    final xs = cuts.toList()..sort();
    final spans = <InlineSpan>[];
    var ti = 0;
    for (var n = 0; n + 1 < xs.length; n++) {
      final a = xs[n], b = xs[n + 1];
      while (ti < toks.length && toks[ti].end <= a) {
        ti++;
      }
      final tok = ti < toks.length && toks[ti].start <= a ? toks[ti] : null;
      var s = style ?? const TextStyle();
      if (tok != null) {
        switch (tok.type) {
          case FormulaTokenType.alias:
            final ok = known.contains(tok.text);
            final c = ok ? col.aliasColors[aliasColorIndex(tok.text)] : cs.error;
            s = s.copyWith(color: c, fontWeight: FontWeight.w600, backgroundColor: ok ? col.aliasFill(aliasColorIndex(tok.text)) : null);
          case FormulaTokenType.function:
            s = s.copyWith(color: cs.primary, fontWeight: FontWeight.w600);
          case FormulaTokenType.number:
            s = s.copyWith(color: cs.onSurface);
          case FormulaTokenType.error:
            s = s.copyWith(color: cs.error);
          default:
            s = s.copyWith(color: cs.onSurfaceVariant);
        }
      }
      for (final i in issues) {
        if (a >= i.start && b <= i.end) {
          final c = i.severity == IssueSeverity.error ? cs.error : col.warning;
          s = s.copyWith(decoration: TextDecoration.underline, decorationStyle: TextDecorationStyle.wavy, decorationColor: c);
          break;
        }
      }
      spans.add(TextSpan(text: t.substring(a, b), style: s));
    }
    return TextSpan(style: style, children: spans);
  }
}

class _Check {
  const _Check(this.analysis, this.sugg);
  final FormulaAnalysis analysis;
  final List<_Sugg> sugg;
}

class _Sugg {
  const _Sugg(this.title, this.sub, {this.operand, this.fn});
  final String title, sub;
  final FormulaOperand? operand;
  final FormulaFunction? fn;
}

class _Preview {
  const _Preview(this.rows, this.cols, this.spark);
  final List<(String, List<String>, String)> rows;
  final List<String> cols;
  final List<double> spark;
}

Future<FieldDraft?> openCalculatedEditor(BuildContext context, FieldEditorEnv env, {FieldDraft? initial}) =>
    Navigator.of(context, rootNavigator: true).push<FieldDraft>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => CalculatedEditorScreen(env: env, initial: initial)));

class CalculatedEditorScreen extends ConsumerStatefulWidget {
  const CalculatedEditorScreen({required this.env, this.initial, super.key});
  final FieldEditorEnv env;
  final FieldDraft? initial;

  @override
  ConsumerState<CalculatedEditorScreen> createState() => _CalculatedEditorState();
}

class _CalculatedEditorState extends ConsumerState<CalculatedEditorScreen> {
  late final _f = FormulaController(text: widget.initial?.formula ?? '');
  late final _name = TextEditingController(text: widget.initial?.label ?? '');
  late final _unit = TextEditingController(text: widget.initial?.unit ?? '');
  final _focus = FocusNode();
  late final ValueNotifier<_Check> _check;
  final ValueNotifier<_Preview?> _preview = ValueNotifier(null);
  late List<FormulaOperand> _ops = [...widget.env.operands];
  Map<String, int> _aliasNo = {};
  List<Entry0> _rows = const [];
  Timer? _deb;
  bool _valid = false, _sheet = false, _hasName = false;
  late int _decimals = widget.initial?.config.decimals ?? 1;
  late bool _signed = widget.initial?.config.signed ?? false;
  late bool _chart = widget.initial?.config.chart ?? true;
  late bool _card = widget.initial?.config.onCard ?? false;
  String? _nameError;

  String get _self => widget.env.selfAlias ?? 'z';

  @override
  void initState() {
    super.initState();
    _hasName = _name.text.trim().isNotEmpty;
    _check = ValueNotifier(_run());
    _valid = _check.value.analysis.isValid;
    _f.addListener(_onText);
    _focus.addListener(() => setState(() {}));
    _load();
  }

  @override
  void dispose() {
    _deb?.cancel();
    for (final c in [_f, _name, _unit]) {
      c.dispose();
    }
    _focus.dispose();
    _check.dispose();
    _preview.dispose();
    super.dispose();
  }

  List<FormulaOperand> get _all => [
        ..._ops,
        FormulaOperand(alias: _self, label: _name.text.trim().isEmpty ? 'This field' : _name.text.trim(), type: FormulaType.number, isCalculated: true, source: _f.text),
      ];

  _Check _run() {
    final a = analyzeFormula(_f.text, _all, selfAlias: _self, selfLabel: _name.text.trim().isEmpty ? 'This field' : _name.text.trim());
    _f.issues = a.issues;
    _f.known = {for (final o in _ops) o.alias};
    return _Check(a, _suggest());
  }

  List<_Sugg> _suggest() {
    final sel = _f.selection;
    if (!sel.isValid || !sel.isCollapsed || !_focus.hasFocus) return const [];
    final at = sel.baseOffset;
    final tok = tokenizeFormula(_f.text).where((k) => (k.type == FormulaTokenType.alias || k.type == FormulaTokenType.function) && k.start < at && at <= k.end).firstOrNull;
    if (tok == null) return const [];
    final pre = tok.text.substring(0, at - tok.start);
    return [
      for (final o in _ops)
        if (!o.isArchived && (o.alias.startsWith(pre) || o.label.toLowerCase().startsWith(pre))) _Sugg(o.alias, o.label, operand: o),
      for (final f in kFormulaFunctions)
        if (f.name.startsWith(pre) && f.name != pre) _Sugg(f.signature, f.description, fn: f),
    ].take(4).toList();
  }

  void _onText() {
    final c = _run();
    final ok = c.analysis.isValid;
    _check.value = c;
    if (ok != _valid) setState(() => _valid = ok);
    _deb?.cancel();
    _deb = Timer(const Duration(milliseconds: 120), _compute);
  }

  Future<void> _load() async {
    final id = widget.env.trackerId;
    if (id == null) return;
    final repo = ref.read(trackerRepositoryProvider);
    var t = await repo.get(id);
    if (t == null) return;
    if (t.dateAlias == null) {
      await repo.setDateAlias(id);
      t = await repo.get(id);
    }
    final fields = await repo.fields(id, includeArchived: true);
    final entries = await ref.read(entryRepositoryProvider).all(id);
    if (!mounted) return;
    final da = t?.dateAlias;
    setState(() {
      if (da != null && !_ops.any((o) => o.alias == da)) _ops = [..._ops, FormulaOperand(alias: da, label: 'Entry date', type: FormulaType.date)];
      _aliasNo = {for (final f in fields) if (f.alias != null) f.alias!: f.fieldNo};
      _rows = [for (final e in entries.length > 400 ? entries.sublist(entries.length - 400) : entries) Entry0(e.timestamp, {for (final v in e.values) v.fieldNo: v.num})];
      _dateAlias = da;
    });
    _onText();
  }

  String? _dateAlias;

  void _compute() {
    if (!mounted || _rows.isEmpty) return;
    final c = _check.value.analysis;
    if (!c.isValid) {
      _preview.value = null;
      return;
    }
    final ops = [..._ops, FormulaOperand(alias: _self, label: _name.text.trim(), type: c.resultType ?? FormulaType.number, isCalculated: true, source: _f.text)];
    final inputs = <String, List<double?>>{};
    for (final o in ops) {
      if (o.isCalculated) continue;
      inputs[o.alias] = [
        for (final r in _rows) o.alias == _dateAlias ? r.at.millisecondsSinceEpoch.toDouble() : r.v[_aliasNo[o.alias]],
      ];
    }
    final res = evaluateAll(operands: ops, inputs: inputs, length: _rows.length, now: DateTime.now())[_self] ?? const <double?>[];
    final used = [for (final o in ops) if (!o.isCalculated && c.refs.contains(o.alias)) o].take(3).toList();
    final last = _rows.length;
    final from = last > 5 ? last - 5 : 0;
    String fmt(double? v) => v == null ? '–' : formatNumber(v, decimals: _decimals, signed: _signed);
    _preview.value = _Preview(
      [
        for (var i = last - 1; i >= from; i--)
          (formatDay(dayOf(_rows[i].at), year: false), [for (final o in used) o.type == FormulaType.date ? '–' : formatNumber((o.alias == _dateAlias ? null : _rows[i].v[_aliasNo[o.alias]]) ?? double.nan, decimals: 1).replaceAll('NaN', '–')], i < res.length ? fmt(res[i]) : '–'),
      ],
      [for (final o in used) o.alias],
      [for (var i = from; i < last; i++) if (i < res.length && res[i] != null) res[i]!],
    );
  }

  void _insert(String text, {int back = 0}) {
    final v = _f.value;
    final s = v.selection.isValid ? v.selection : TextSelection.collapsed(offset: v.text.length);
    final nt = v.text.replaceRange(s.start, s.end, text);
    final at = s.start + text.length - back;
    _f.value = TextEditingValue(text: nt, selection: TextSelection.collapsed(offset: at));
    _focus.requestFocus();
  }

  void _pick(_Sugg s) {
    final sel = _f.selection;
    final at = sel.baseOffset;
    final tok = tokenizeFormula(_f.text).firstWhere((k) => k.start < at && at <= k.end);
    final ins = s.operand != null ? s.operand!.alias : '${s.fn!.name}()';
    final nt = _f.text.replaceRange(tok.start, tok.end, ins);
    _f.value = TextEditingValue(text: nt, selection: TextSelection.collapsed(offset: tok.start + ins.length - (s.fn != null ? 1 : 0)));
  }

  Future<void> _functions() async {
    setState(() => _sheet = true);
    final f = await showLachesisSheet<FormulaFunction>(context: context, title: 'Functions', expand: true, builder: (c) => const _FunctionList());
    if (!mounted) return;
    setState(() => _sheet = false);
    if (f != null) {
      final nm = f.name;
      _insert('$nm()', back: 1);
    } else {
      _focus.requestFocus();
    }
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _nameError = 'Give it a name');
      return;
    }
    final a = _check.value.analysis;
    Navigator.pop(
      context,
      FieldDraft(
        label: name,
        type: FieldType.calculated,
        unit: _unit.text.trim().isEmpty ? null : _unit.text.trim(),
        formula: _f.text.trim(),
        role: widget.initial?.role,
        config: FieldConfig(decimals: a.resultType == FormulaType.number || a.resultType == null ? _decimals : null, signed: _signed, chart: _chart, onCard: _card),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: c.surface,
      body: Column(children: [
        Expanded(
          child: LachesisFormScaffold(
            title: _name.text.trim().isEmpty ? 'Calculated field' : _name.text.trim(),
            onClose: () => Navigator.pop(context),
            submitLabel: 'Save field',
            onSubmit: _valid ? _save : null,
            headerActions: [
              AppIconButton(icon: Icons.help_outline_rounded, semanticLabel: 'Formula guide', onPressed: () {
                final r = GoRouter.maybeOf(context);
                r != null ? r.push('/guide') : Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const FormulaGuideScreen()));
              }),
            ],
            children: [
              const SectionHeader(label: 'Fields'),
              LachesisGroup(children: [
                for (final o in _ops)
                  LachesisRow(
                    title: o.label,
                    subtitle: o.isArchived ? 'Archived' : (o.type == FormulaType.date ? 'Date' : o.isCalculated ? 'Calculated' : 'Number'),
                    leading: _AliasChip(o.alias),
                    onTap: o.isArchived ? null : () => _insert(o.alias),
                  ),
                if (_ops.isEmpty) const LachesisRow(title: 'No number or date fields yet'),
              ]),
              const SizedBox(height: 8),
              Text('Number and date fields from this tracker. Type a letter to use one.', style: LachesisType.small.copyWith(color: c.onSurfaceVariant)),
              const SizedBox(height: 24),
              SectionHeader(label: 'Formula', actionLabel: 'Functions', onAction: _functions),
              LachesisField(
                controller: _f,
                focusNode: _focus,
                mono: true,
                hint: 'a / b',
                maxLines: null,
                minLines: 1,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.none,
                inputFormatters: const [],
              ),
              ValueListenableBuilder<_Check>(valueListenable: _check, builder: (_, k, _) => _Messages(k, _decimals, _ops)),
              ValueListenableBuilder<_Check>(valueListenable: _check, builder: (_, k, _) => _Suggestions(k.sugg, _pick)),
              ValueListenableBuilder<_Preview?>(valueListenable: _preview, builder: (_, p, _) => p == null ? const SizedBox.shrink() : _PreviewCard(p, _decimals)),
              const SizedBox(height: 24),
              Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 12, children: [
                Expanded(flex: 14, child: LachesisField(label: 'Name', controller: _name, errorText: _nameError, onChanged: (v) {
                  if (_hasName != v.trim().isNotEmpty || _nameError != null) setState(() { _hasName = v.trim().isNotEmpty; _nameError = null; });
                  _onText();
                })),
                Expanded(flex: 10, child: LachesisField(label: 'Unit', controller: _unit, hint: 'None')),
              ]),
              const SizedBox(height: 18),
              const SectionHeader(label: 'Decimals'),
              SegmentedToggle<int>(options: const [(0, '0'), (1, '1'), (2, '2'), (3, '3')], selected: _decimals, onChanged: (v) { setState(() => _decimals = v); _compute(); }),
              const SizedBox(height: 18),
              const SectionHeader(label: 'Show the sign'),
              SegmentedToggle<bool>(options: const [(true, '+0.4 / −0.6'), (false, '0.4 / 0.6')], selected: _signed, onChanged: (v) { setState(() => _signed = v); _compute(); }),
              const SizedBox(height: 18),
              LachesisGroup(children: [
                SwitchRow(title: 'Show on charts', subtitle: 'Charted like any number field', value: _chart, onChanged: (v) => setState(() => _chart = v)),
                SwitchRow(title: 'Show on the tracker card', value: _card, onChanged: (v) => setState(() => _card = v)),
              ]),
            ],
          ),
        ),
        if (_focus.hasFocus || _sheet) _Strip(ops: _ops, insert: _insert, onFunctions: _functions),
      ]),
    );
  }
}

/// One entry reduced to what the preview needs.
class Entry0 {
  const Entry0(this.at, this.v);
  final DateTime at;
  final Map<int, double?> v;
}

class _AliasChip extends StatelessWidget {
  const _AliasChip(this.alias);
  final String alias;
  @override
  Widget build(BuildContext context) {
    final col = context.colors;
    final i = aliasColorIndex(alias);
    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: col.aliasFill(i), borderRadius: BorderRadius.circular(8)),
      child: Text(alias, style: LachesisType.mono(size: 14, w: 600).copyWith(color: col.aliasColors[i])),
    );
  }
}

class _Messages extends StatelessWidget {
  const _Messages(this.k, this.decimals, this.ops);
  final _Check k;
  final int decimals;
  final List<FormulaOperand> ops;

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final col = context.colors;
    final a = k.analysis;
    final items = <(IconData, Color, String)>[
      for (final i in a.issues) if (i.code != 'empty') (i.severity == IssueSeverity.error ? Icons.error_rounded : Icons.warning_amber_rounded, i.severity == IssueSeverity.error ? c.error : col.warning, i.message),
      if (a.isValid)
        (
          Icons.check_circle_rounded,
          c.primary,
          'Valid · returns ${switch (a.resultType) {
            FormulaType.duration => 'a duration',
            FormulaType.date => 'a date',
            _ => decimals == 0 ? 'a whole number' : 'a number with $decimals decimal${decimals == 1 ? '' : 's'}',
          }}'
        ),
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
        for (final m in items)
          Row(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
            Padding(padding: const EdgeInsets.only(top: 1), child: Icon(m.$1, size: 16, color: m.$2)),
            Expanded(child: Text(m.$3, style: LachesisType.caption.copyWith(color: m.$2))),
          ]),
      ]),
    );
  }
}

class _Suggestions extends StatelessWidget {
  const _Suggestions(this.items, this.onPick);
  final List<_Sugg> items;
  final ValueChanged<_Sugg> onPick;
  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final c = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: LachesisShape.cardR, border: Border.all(color: c.outlineVariant)),
      clipBehavior: Clip.antiAlias,
      child: Column(children: [
        for (final s in items)
          InkWell(
            onTap: () => onPick(s),
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Row(spacing: 12, children: [
                s.operand != null ? _AliasChip(s.operand!.alias) : Icon(Icons.functions_rounded, size: 20, color: c.primary),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.operand != null ? s.operand!.alias : s.title, style: LachesisType.mono(size: 14, w: 600).copyWith(color: c.onSurface)),
                    Text(s.sub, style: LachesisType.small.copyWith(color: c.onSurfaceVariant)),
                  ]),
                ),
              ]),
            ),
          ),
      ]),
    );
  }
}

class _PreviewCard extends StatelessWidget {
  const _PreviewCard(this.p, this.decimals);
  final _Preview p;
  final int decimals;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final num = LachesisType.caption.copyWith(color: c.onSurfaceVariant, fontFeatures: const [FontFeature.tabularFigures()]);
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const SectionHeader(label: 'Preview'),
        LachesisCard(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 6, children: [
            Row(children: [
              Expanded(child: Text('Last ${p.rows.length} entries', style: LachesisType.titleSmall.copyWith(color: c.onSurface))),
              if (p.spark.length > 1) Sparkline(points: p.spark, width: 72, height: 20),
            ]),
            Table(
              columnWidths: {0: const FlexColumnWidth(1.3), for (var i = 0; i <= p.cols.length; i++) i + 1: const FlexColumnWidth(1)},
              defaultVerticalAlignment: TableCellVerticalAlignment.middle,
              children: [
                TableRow(children: [const SizedBox(height: 24), for (final a in p.cols) Align(alignment: Alignment.centerRight, child: Text(a, style: LachesisType.mono(size: 13, w: 600).copyWith(color: context.colors.aliasColors[aliasColorIndex(a)]))), Align(alignment: Alignment.centerRight, child: Text('Result', style: LachesisType.caption.copyWith(color: c.primary, fontWeight: FontWeight.w600)))]),
                for (final r in p.rows)
                  TableRow(children: [
                    Text(r.$1, style: num),
                    for (final v in r.$2) Align(alignment: Alignment.centerRight, child: Text(v, style: num)),
                    Align(alignment: Alignment.centerRight, child: Text(r.$3, style: num.copyWith(color: c.onSurface, fontWeight: FontWeight.w600))),
                  ]),
              ],
            ),
          ]),
        ),
      ]),
    );
  }
}

class _Strip extends StatelessWidget {
  const _Strip({required this.ops, required this.insert, required this.onFunctions});
  final List<FormulaOperand> ops;
  final void Function(String, {int back}) insert;
  final VoidCallback onFunctions;
  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final col = context.colors;
    Widget key(String s) => Expanded(
          child: Pressable(
            kind: PressKind.chip,
            onTap: () => insert(s),
            child: Container(
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c.secondaryContainer, borderRadius: LachesisShape.fullR),
              child: Semantics(label: s, child: Text(s, style: LachesisType.mono(size: 18, w: 600).copyWith(color: c.onSecondaryContainer))),
            ),
          ),
        );
    return Container(
      color: c.surfaceContainerHigh,
      padding: EdgeInsets.fromLTRB(8, 8, 8, 6 + (MediaQuery.viewInsetsOf(context).bottom > 0 ? 0 : systemNavBarInset(context))),
      child: Column(mainAxisSize: MainAxisSize.min, spacing: 6, children: [
        SizedBox(
          height: 40,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            for (final o in ops)
              if (!o.isArchived)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Pressable(
                    kind: PressKind.chip,
                    onTap: () => insert(o.alias),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 40),
                      padding: const EdgeInsets.only(left: 4, right: 10),
                      decoration: BoxDecoration(color: c.surface, borderRadius: LachesisShape.fullR),
                      child: Row(spacing: 6, children: [
                        Container(width: 28, height: 28, alignment: Alignment.center, decoration: BoxDecoration(color: col.aliasFill(aliasColorIndex(o.alias)), shape: BoxShape.circle), child: Text(o.alias, style: LachesisType.mono(size: 13, w: 600).copyWith(color: col.aliasColors[aliasColorIndex(o.alias)]))),
                        Text(o.label, style: LachesisType.caption.copyWith(color: c.onSurface, fontWeight: FontWeight.w600)),
                      ]),
                    ),
                  ),
                ),
          ]),
        ),
        Row(spacing: 4, children: [
          for (final s in ['+', '−', '×', '÷', '^', '(', ')']) key(s),
          Expanded(
            child: Pressable(
              kind: PressKind.chip,
              onTap: onFunctions,
              child: Container(height: 44, alignment: Alignment.center, decoration: BoxDecoration(color: c.secondaryContainer, borderRadius: LachesisShape.fullR), child: Semantics(label: 'Functions', child: Icon(Icons.functions_rounded, color: c.onSecondaryContainer))),
            ),
          ),
        ]),
      ]),
    );
  }
}

class _FunctionList extends StatefulWidget {
  const _FunctionList();
  @override
  State<_FunctionList> createState() => _FunctionListState();
}

class _FunctionListState extends State<_FunctionList> {
  final _q = TextEditingController();
  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = Theme.of(context).colorScheme;
    final q = _q.text.trim().toLowerCase();
    final list = [for (final f in kFormulaFunctions) if (q.isEmpty || f.name.contains(q) || f.description.toLowerCase().contains(q)) f];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 8, children: [
      SearchField(controller: _q, hint: 'Search functions', onChanged: (_) => setState(() {})),
      const SizedBox(height: 4),
      for (final f in list)
        Pressable(
          onTap: () => Navigator.pop(context, f),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(color: c.surfaceContainer, borderRadius: LachesisShape.largeR, border: Border.all(color: c.outlineVariant)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, spacing: 2, children: [
              Text(f.signature, style: LachesisType.mono(size: 14, w: 600).copyWith(color: c.primary)),
              Text(f.description, style: LachesisType.caption.copyWith(color: c.onSurfaceVariant)),
              Padding(padding: const EdgeInsets.only(top: 2), child: Text('e.g. ${f.example}', style: LachesisType.mono(size: 12, w: 500).copyWith(color: c.onSurface))),
            ]),
          ),
        ),
    ]);
  }
}
