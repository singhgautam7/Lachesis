import '../formula/formula.dart';
import '../model/entry.dart';
import '../model/enums.dart';
import '../model/field.dart';

/// Calculated columns of one tracker, aligned with [entryIds] (timestamp order).
/// Results are never stored (CLAUDE.md rule 17).
class CalculatedColumns {
  const CalculatedColumns(this.entryIds, this.columns, {this.usesToday = false});
  static const empty = CalculatedColumns([], {});

  final List<int> entryIds;

  /// fieldNo of a calculated field -> one cell per entry. Null is empty, never 0.
  final Map<int, List<double?>> columns;
  final bool usesToday;

  double? at(int fieldNo, int entryId) {
    final i = entryIds.indexOf(entryId);
    final c = columns[fieldNo];
    return i < 0 || c == null ? null : c[i];
  }
}

FormulaType _typeOf(FieldType t) => switch (t) {
      FieldType.duration => FormulaType.duration,
      FieldType.dateTime => FormulaType.date,
      _ => FormulaType.number,
    };

/// Operands of a tracker, one per alias. Archived fields stay in, flagged, so
/// old results keep showing.
List<FormulaOperand> operandsOf(List<Field> fields, {String? dateAlias}) {
  final ops = <String, FormulaOperand>{};
  if (dateAlias != null) {
    ops[dateAlias] = FormulaOperand(alias: dateAlias, label: 'Date', type: FormulaType.date);
  }
  final withAlias = fields.where((f) => f.alias != null && f.type.isOperand).toList();
  // Result types of calculated fields can depend on each other: settle in a few passes.
  final calcTypes = <String, FormulaType>{};
  for (var pass = 0; pass < 3; pass++) {
    final current = [
      for (final f in withAlias)
        FormulaOperand(
          alias: f.alias!,
          label: f.label,
          type: f.type == FieldType.calculated ? (calcTypes[f.alias] ?? FormulaType.number) : _typeOf(f.type),
          isArchived: f.archivedAt != null,
          isCalculated: f.type == FieldType.calculated,
          min: f.config.min,
          source: f.type == FieldType.calculated ? f.formula : null,
        ),
    ];
    for (final f in withAlias.where((f) => f.type == FieldType.calculated)) {
      final r = analyzeFormula(f.formula ?? '', current, selfAlias: f.alias, selfLabel: f.label);
      if (r.resultType != null) calcTypes[f.alias!] = r.resultType!;
    }
    if (pass == 2) {
      for (final o in current) {
        ops[o.alias] = o;
      }
    }
  }
  return ops.values.toList();
}

/// [entries] must be in timestamp order. Plain function, so it can run on an isolate.
CalculatedColumns evaluateCalculated(List<Field> fields, List<Entry> entries, DateTime now, {String? dateAlias}) {
  final calc = [for (final f in fields) if (f.type == FieldType.calculated && f.alias != null) f];
  if (calc.isEmpty) return CalculatedColumns([for (final e in entries) e.id], const {});
  final operands = operandsOf(fields, dateAlias: dateAlias);
  final inputs = <String, List<double?>>{};
  for (final f in fields) {
    if (f.alias == null || !f.type.isOperand || f.type == FieldType.calculated) continue;
    inputs[f.alias!] = [for (final e in entries) e.value(f.fieldNo)?.num];
  }
  if (dateAlias != null) {
    inputs[dateAlias] = [for (final e in entries) e.timestamp.millisecondsSinceEpoch.toDouble()];
  }
  final res = evaluateAll(operands: operands, inputs: inputs, length: entries.length, now: now);
  var today = false;
  for (final f in calc) {
    if (analyzeFormula(f.formula ?? '', operands, selfAlias: f.alias, selfLabel: f.label).usesToday) today = true;
  }
  return CalculatedColumns(
    [for (final e in entries) e.id],
    {for (final f in calc) f.fieldNo: res[f.alias] ?? List<double?>.filled(entries.length, null)},
    usesToday: today,
  );
}
