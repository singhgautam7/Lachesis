import 'dart:math' as math;

import '../utils/day.dart';
import 'ast.dart';

/// What an evaluator gets: the argument columns (the literal `n` is not a
/// column, it is [lit]), their types and the clock.
class FnArgs {
  const FnArgs(this.cols, this.types, this.lit, this.length, this.now);
  final List<List<double?>> cols;
  final List<FormulaType> types;
  final int? lit;
  final int length;
  final DateTime now;
}

class FnTypeResult {
  const FnTypeResult.ok(FormulaType this.type)
      : bad = -1,
        needs = '';
  const FnTypeResult.bad(this.bad, this.needs) : type = null;
  final FormulaType? type;

  /// Index of the wrongly typed argument, -1 when fine.
  final int bad;
  final String needs;
}

typedef FnTypeRule = FnTypeResult Function(List<FormulaType> t);
typedef FnEval = List<double?> Function(FnArgs a);

class FormulaFunction {
  const FormulaFunction({
    required this.name,
    required this.signature,
    required this.description,
    required this.example,
    required this.minArgs,
    required this.maxArgs,
    required this.typeRule,
    required this.eval,
    this.literalArg = -1,
    this.litMin = 0,
    this.litMax = 0,
    this.litMessage = '',
  });
  final String name, signature, description, example;
  final int minArgs, maxArgs;
  final FnTypeRule typeRule;
  final FnEval eval;

  /// Index of the argument that must be a whole number literal, or -1.
  final int literalArg, litMin, litMax;
  final String litMessage;
}

const _nEntries = 'The number of entries must be a whole number from 1 to 365';

const List<FormulaFunction> kFormulaFunctions = [
  FormulaFunction(
    name: 'round',
    signature: 'round(x, n)',
    description: 'Rounds half away from zero to n decimals. n is optional, default 0.',
    example: 'round(a / b, 1)',
    minArgs: 1,
    maxArgs: 2,
    literalArg: 1,
    litMin: 0,
    litMax: 10,
    litMessage: 'The number of decimals must be a whole number from 0 to 10',
    typeRule: _tNumber1,
    eval: _eRound,
  ),
  FormulaFunction(
    name: 'abs',
    signature: 'abs(x)',
    description: 'The size of x without its sign.',
    example: 'abs(delta(a))',
    minArgs: 1,
    maxArgs: 1,
    typeRule: _tNumDur,
    eval: _eAbs,
  ),
  FormulaFunction(
    name: 'min',
    signature: 'min(x, y)',
    description: 'The smaller of two values of the same type.',
    example: 'min(a, b)',
    minArgs: 2,
    maxArgs: 2,
    typeRule: _tSame2,
    eval: _eMin,
  ),
  FormulaFunction(
    name: 'max',
    signature: 'max(x, y)',
    description: 'The larger of two values of the same type.',
    example: 'max(a, b)',
    minArgs: 2,
    maxArgs: 2,
    typeRule: _tSame2,
    eval: _eMax,
  ),
  FormulaFunction(
    name: 'prev',
    signature: 'prev(x)',
    description: 'The value of x on the nearest earlier entry that has one.',
    example: 'prev(a)',
    minArgs: 1,
    maxArgs: 1,
    typeRule: _tAny,
    eval: _ePrev,
  ),
  FormulaFunction(
    name: 'delta',
    signature: 'delta(x)',
    description: 'Change since the previous value: x - prev(x).',
    example: 'delta(a)',
    minArgs: 1,
    maxArgs: 1,
    typeRule: _tDelta,
    eval: _eDelta,
  ),
  FormulaFunction(
    name: 'pct_change',
    signature: 'pct_change(x)',
    description: 'Percent change since the previous value.',
    example: 'pct_change(a)',
    minArgs: 1,
    maxArgs: 1,
    typeRule: _tPct,
    eval: _ePct,
  ),
  FormulaFunction(
    name: 'avg_last',
    signature: 'avg_last(x, n)',
    description: 'Average of the last n entries that have a value, this one included.',
    example: 'avg_last(a, 7)',
    minArgs: 2,
    maxArgs: 2,
    literalArg: 1,
    litMin: 1,
    litMax: 365,
    litMessage: _nEntries,
    typeRule: _tNumDur,
    eval: _eAvg,
  ),
  FormulaFunction(
    name: 'sum_last',
    signature: 'sum_last(x, n)',
    description: 'Sum over the last n entries that have a value, this one included.',
    example: 'sum_last(a, 7)',
    minArgs: 2,
    maxArgs: 2,
    literalArg: 1,
    litMin: 1,
    litMax: 365,
    litMessage: _nEntries,
    typeRule: _tNumDur,
    eval: _eSum,
  ),
  FormulaFunction(
    name: 'days_since',
    signature: 'days_since(date)',
    description: 'Whole calendar days from the date to today.',
    example: 'days_since(a)',
    minArgs: 1,
    maxArgs: 1,
    typeRule: _tDaysSince,
    eval: _eDaysSince,
  ),
  FormulaFunction(
    name: 'days_between',
    signature: 'days_between(d1, d2)',
    description: 'Whole calendar days between two dates. Order does not matter.',
    example: 'days_between(a, b)',
    minArgs: 2,
    maxArgs: 2,
    typeRule: _tDaysBetween,
    eval: _eDaysBetween,
  ),
];

final Map<String, FormulaFunction> kFunctionsByName = {for (final f in kFormulaFunctions) f.name: f};

// ---- type rules ----

FnTypeResult _tNumber1(List<FormulaType> t) =>
    t[0] == FormulaType.number ? const FnTypeResult.ok(FormulaType.number) : const FnTypeResult.bad(0, 'a number');

FnTypeResult _tNumDur(List<FormulaType> t) =>
    t[0] == FormulaType.date ? const FnTypeResult.bad(0, 'a number or duration') : FnTypeResult.ok(t[0]);

FnTypeResult _tSame2(List<FormulaType> t) =>
    t[0] == t[1] ? FnTypeResult.ok(t[0]) : const FnTypeResult.bad(1, 'two values of the same type');

FnTypeResult _tAny(List<FormulaType> t) => FnTypeResult.ok(t[0]);

FnTypeResult _tDelta(List<FormulaType> t) =>
    FnTypeResult.ok(t[0] == FormulaType.number ? FormulaType.number : FormulaType.duration);

FnTypeResult _tPct(List<FormulaType> t) =>
    t[0] == FormulaType.date ? const FnTypeResult.bad(0, 'a number or duration') : const FnTypeResult.ok(FormulaType.number);

FnTypeResult _tDaysSince(List<FormulaType> t) =>
    t[0] == FormulaType.date ? const FnTypeResult.ok(FormulaType.number) : const FnTypeResult.bad(0, 'a date');

FnTypeResult _tDaysBetween(List<FormulaType> t) {
  for (var k = 0; k < 2; k++) {
    if (t[k] != FormulaType.date) return FnTypeResult.bad(k, 'dates');
  }
  return const FnTypeResult.ok(FormulaType.number);
}

// ---- evaluators ----

List<double?> _nulls(int n) => List<double?>.filled(n, null);

double? _fin(double v) => v.isFinite ? v : null;

List<double?> _map(List<double?> x, double? Function(double) f) =>
    [for (final v in x) v == null ? null : f(v)];

List<double?> _eRound(FnArgs a) {
  final p = math.pow(10, a.lit ?? 0).toDouble();
  // The nudge fixes 2.675 * 100 = 267.49999999999994 without moving real ties.
  return _map(a.cols[0], (v) {
    final r = (v * p * (1 + 1e-15)).roundToDouble();
    return r.isFinite ? r / p + 0.0 : null;
  });
}

List<double?> _eAbs(FnArgs a) => _map(a.cols[0], (v) => v.abs());

List<double?> _pick(FnArgs a, bool Function(double, double) takeFirst) {
  final x = a.cols[0], y = a.cols[1];
  return [
    for (var i = 0; i < a.length; i++)
      x[i] == null || y[i] == null ? null : (takeFirst(x[i]!, y[i]!) ? x[i] : y[i]),
  ];
}

List<double?> _eMin(FnArgs a) => _pick(a, (p, q) => p <= q);
List<double?> _eMax(FnArgs a) => _pick(a, (p, q) => p >= q);

/// prev(x)[i] = last non-null x[j], j < i.
List<double?> prevColumn(List<double?> x) {
  final out = _nulls(x.length);
  double? last;
  for (var i = 0; i < x.length; i++) {
    out[i] = last;
    if (x[i] != null) last = x[i];
  }
  return out;
}

List<double?> _ePrev(FnArgs a) => prevColumn(a.cols[0]);

List<double?> _eDelta(FnArgs a) {
  final x = a.cols[0], p = prevColumn(x);
  final div = a.types[0] == FormulaType.date ? 1000.0 : 1.0;
  return [
    for (var i = 0; i < x.length; i++) x[i] == null || p[i] == null ? null : _fin((x[i]! - p[i]!) / div),
  ];
}

List<double?> _ePct(FnArgs a) {
  final x = a.cols[0], p = prevColumn(x);
  return [
    for (var i = 0; i < x.length; i++)
      x[i] == null || p[i] == null || p[i] == 0 ? null : _fin((x[i]! - p[i]!) / p[i]!.abs() * 100),
  ];
}

/// Over the last n non-empty values, this one included. Empty where x is empty.
List<double?> _window(FnArgs a, bool avg) {
  final x = a.cols[0], n = a.lit ?? 1;
  final out = _nulls(x.length);
  final buf = <double>[];
  for (var i = 0; i < x.length; i++) {
    final v = x[i];
    if (v == null) continue;
    buf.add(v);
    var s = 0.0;
    final from = buf.length > n ? buf.length - n : 0;
    for (var k = from; k < buf.length; k++) {
      s += buf[k];
    }
    out[i] = _fin(avg ? s / (buf.length - from) : s);
  }
  return out;
}

List<double?> _eAvg(FnArgs a) => _window(a, true);
List<double?> _eSum(FnArgs a) => _window(a, false);

const _maxMs = 8.64e15;

DateTime? _dt(double? ms) => ms == null || !ms.isFinite || ms.abs() > _maxMs
    ? null
    : DateTime.fromMillisecondsSinceEpoch(ms.round());

List<double?> _eDaysSince(FnArgs a) => [
      for (final v in a.cols[0])
        _dt(v) == null ? null : daysBetween(_dt(v)!, a.now).toDouble(),
    ];

List<double?> _eDaysBetween(FnArgs a) {
  final x = a.cols[0], y = a.cols[1];
  return [
    for (var i = 0; i < a.length; i++)
      _dt(x[i]) == null || _dt(y[i]) == null ? null : daysBetween(_dt(x[i])!, _dt(y[i])!).abs().toDouble(),
  ];
}
