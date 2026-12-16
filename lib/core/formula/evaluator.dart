import 'dart:math' as math;

import 'ast.dart';
import 'checker.dart';
import 'functions.dart';
import 'parser.dart';

class _Col {
  const _Col(this.type, this.v);
  final FormulaType type;
  final List<double?> v;
}

List<double?> _nulls(int n) => List<double?>.filled(n, null);

/// Columns are in timestamp order. Returns calculated alias -> column.
/// Invalid or cyclic ones give a column of nulls. Never throws.
Map<String, List<double?>> evaluateAll({
  required List<FormulaOperand> operands,
  required Map<String, List<double?>> inputs,
  required int length,
  required DateTime now,
}) {
  final n = length < 0 ? 0 : length;
  final out = <String, List<double?>>{};
  final calc = <String, FormulaOperand>{
    for (final o in operands)
      if (o.isCalculated) o.alias: o,
  };
  try {
    final deps = <String, Set<String>>{};
    for (final o in calc.values) {
      final (ast, _) = o.source == null ? (null, null) : parseCached(o.source!);
      final r = <String>{};
      if (ast != null) walkExpr(ast, (x) => x is Ref && calc.containsKey(x.name) ? r.add(x.name) : null);
      deps[o.alias] = r;
    }
    final state = <String, int>{}, stack = <String>[], order = <String>[], cyclic = <String>{};
    void visit(String a) {
      state[a] = 1;
      stack.add(a);
      for (final d in deps[a]!) {
        final s = state[d];
        if (s == null) {
          visit(d);
        } else if (s == 1) {
          cyclic.addAll(stack.sublist(stack.indexOf(d)));
        }
      }
      stack.removeLast();
      state[a] = 2;
      order.add(a);
    }

    for (final a in calc.keys) {
      if (state[a] == null) visit(a);
    }
    final ctx = _Ctx(operands, inputs, out, n, now);
    for (final a in order) {
      final o = calc[a]!;
      List<double?> col = _nulls(n);
      if (!cyclic.contains(a) && o.source != null) {
        try {
          final an = analyzeFormula(o.source!, operands, selfAlias: a, selfLabel: o.label);
          if (an.isValid && an.ast != null) col = ctx.eval(an.ast!).v;
        } catch (_) {
          col = _nulls(n);
        }
      }
      out[a] = col;
    }
  } catch (_) {
    // fall through: anything missing becomes a null column
  }
  for (final a in calc.keys) {
    out.putIfAbsent(a, () => _nulls(n));
  }
  return out;
}

class _Ctx {
  _Ctx(List<FormulaOperand> ops, this.inputs, this.results, this.n, this.now)
      : byAlias = {for (final o in ops) o.alias: o};
  final Map<String, FormulaOperand> byAlias;
  final Map<String, List<double?>> inputs, results;
  final int n;
  final DateTime now;

  List<double?> _fit(List<double?>? c) {
    if (c == null) return _nulls(n);
    if (c.length == n) return c;
    return [for (var i = 0; i < n; i++) i < c.length ? c[i] : null];
  }

  _Col eval(Expr e) {
    switch (e) {
      case NumLit():
        return _Col(FormulaType.number, List<double?>.filled(n, e.value.isFinite ? e.value : null));
      case Ref():
        final o = byAlias[e.name];
        final c = o == null ? null : (o.isCalculated ? results[e.name] : inputs[e.name]);
        return _Col(o?.type ?? FormulaType.number, _fit(c));
      case Unary():
        final c = eval(e.operand);
        return _Col(c.type, [for (final v in c.v) v == null ? null : -v]);
      case Binary():
        return _binary(e);
      case Call():
        final f = kFunctionsByName[e.name]!;
        final cols = <List<double?>>[], types = <FormulaType>[];
        int? lit;
        for (var k = 0; k < e.args.length; k++) {
          if (k == f.literalArg) {
            lit = (e.args[k] as NumLit).value.toInt();
            continue;
          }
          final c = eval(e.args[k]);
          cols.add(c.v);
          types.add(c.type);
        }
        final t = f.typeRule(types).type ?? FormulaType.number;
        final r = f.eval(FnArgs(cols, types, lit, n, now));
        return _Col(t, [for (final v in r) v != null && v.isFinite ? v : null]);
    }
  }

  _Col _binary(Binary e) {
    final l = eval(e.left), r = eval(e.right);
    final t = binaryType(e.op, l.type, r.type) ?? FormulaType.number;
    final lt = l.type, rt = r.type;
    double? Function(double, double) f = switch (e.op) {
      '+' => lt == FormulaType.date ? (a, b) => a + b * 1000 : (rt == FormulaType.date ? (a, b) => a * 1000 + b : (a, b) => a + b),
      '-' => lt == FormulaType.date
          ? (rt == FormulaType.date ? (a, b) => (a - b) / 1000 : (a, b) => a - b * 1000)
          : (a, b) => a - b,
      '*' => (a, b) => a * b,
      '/' => (a, b) => b == 0 ? null : a / b,
      _ => (a, b) => math.pow(a, b).toDouble(),
    };
    final x = l.v, y = r.v;
    final out = _nulls(n);
    for (var i = 0; i < n; i++) {
      final a = x[i], b = y[i];
      if (a == null || b == null) continue;
      final v = f(a, b);
      if (v != null && v.isFinite) out[i] = v;
    }
    return _Col(t, out);
  }
}
