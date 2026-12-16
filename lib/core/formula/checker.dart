import 'dart:math' as math;

import 'ast.dart';
import 'functions.dart';
import 'parser.dart';

class FormulaOperand {
  const FormulaOperand({
    required this.alias,
    required this.label,
    required this.type,
    this.isArchived = false,
    this.isCalculated = false,
    this.min,
    this.source,
  });
  final String alias, label;
  final FormulaType type;
  final bool isArchived, isCalculated;

  /// Silences the divide-by-zero warning when above 0.
  final double? min;

  /// Calculated only, for the graph.
  final String? source;
}

class FormulaAnalysis {
  const FormulaAnalysis(this.ast, this.issues, this.resultType, this.refs, this.usesToday);
  final Expr? ast;
  final List<FormulaIssue> issues;
  final FormulaType? resultType;
  final Set<String> refs;
  final bool usesToday;
  bool get isValid => !issues.any((i) => i.severity == IssueSeverity.error);
}

const _typeName = {
  FormulaType.number: 'a number',
  FormulaType.duration: 'a duration',
  FormulaType.date: 'a date',
};

/// Result type of `l op r`, or null when the combination is not allowed.
FormulaType? binaryType(String op, FormulaType l, FormulaType r) {
  const n = FormulaType.number, d = FormulaType.duration, t = FormulaType.date;
  switch (op) {
    case '+':
      if (l == r && l != t) return l;
      if ((l == t && r == d) || (l == d && r == t)) return t;
    case '-':
      if (l == r) return l == t ? d : l;
      if (l == t && r == d) return t;
    case '*':
      if (l == n && r == n) return n;
      if ((l == d && r == n) || (l == n && r == d)) return d;
    case '/':
      if (l == n && r == n) return n;
      if (l == d && r == n) return d;
      if (l == d && r == d) return n;
    case '^':
      if (l == n && r == n) return n;
  }
  return null;
}

Set<String> _refsOf(Expr e) {
  final s = <String>{};
  walkExpr(e, (x) {
    if (x is Ref) s.add(x.name);
  });
  return s;
}

bool _usesDaysSince(Expr e) {
  var f = false;
  walkExpr(e, (x) {
    if (x is Call && x.name == 'days_since') f = true;
  });
  return f;
}

int _edit(String a, String b) {
  var prev = List<int>.generate(b.length + 1, (i) => i);
  for (var i = 1; i <= a.length; i++) {
    final cur = List<int>.filled(b.length + 1, 0)..[0] = i;
    for (var j = 1; j <= b.length; j++) {
      final c = a[i - 1] == b[j - 1] ? 0 : 1;
      cur[j] = [prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + c].reduce((x, y) => x < y ? x : y);
    }
    prev = cur;
  }
  return prev[b.length];
}

FormulaAnalysis analyzeFormula(String source, List<FormulaOperand> operands,
    {String? selfAlias, String? selfLabel}) {
  try {
    return _Checker(source, operands, selfAlias, selfLabel).run();
  } catch (_) {
    return FormulaAnalysis(null, [FormulaIssue(IssueSeverity.error, 'unexpectedChar', 0, source.length, "This formula can't be read")],
        null, const {}, false);
  }
}

class _Checker {
  _Checker(this.src, List<FormulaOperand> ops, this.selfAlias, this.selfLabel)
      : byAlias = {for (final o in ops) o.alias: o};
  final String src;
  final Map<String, FormulaOperand> byAlias;
  final String? selfAlias, selfLabel;
  final issues = <FormulaIssue>[];
  final refs = <String>{};
  final archivedSeen = <String>{};

  String _label(String alias) => alias == selfAlias ? (selfLabel ?? alias) : (byAlias[alias]?.label ?? alias);

  void _add(IssueSeverity s, String code, Expr e, String m, {String? fix}) =>
      issues.add(FormulaIssue(s, code, e.start, e.end, m, fix: fix));
  void _error(String code, Expr e, String m, {String? fix}) => _add(IssueSeverity.error, code, e, m, fix: fix);

  FormulaAnalysis run() {
    final (ast, parseIssues) = parseCached(src);
    if (ast == null) {
      return FormulaAnalysis(null, [...parseIssues], null, const {}, false);
    }
    final t = _type(ast);
    issues.sort((a, b) => a.start != b.start ? a.start - b.start : a.end - b.end);
    final bad = issues.any((i) => i.severity == IssueSeverity.error);
    return FormulaAnalysis(ast, issues, bad ? null : t, refs, _usesToday(ast, {}));
  }

  bool _usesToday(Expr e, Set<String> seen) {
    if (_usesDaysSince(e)) return true;
    for (final r in _refsOf(e)) {
      final o = byAlias[r];
      if (o != null && o.isCalculated && o.source != null && seen.add(r)) {
        final (a, _) = parseCached(o.source!);
        if (a != null && _usesToday(a, seen)) return true;
      }
    }
    return false;
  }

  /// Aliases from [from] down to [selfAlias], or null.
  List<String>? _pathToSelf(String from, Set<String> seen) {
    if (from == selfAlias) return [from];
    final o = byAlias[from];
    if (o == null || !o.isCalculated || o.source == null || !seen.add(from)) return null;
    final (a, _) = parseCached(o.source!);
    if (a == null) return null;
    for (final r in _refsOf(a)) {
      final p = _pathToSelf(r, seen);
      if (p != null) return [from, ...p];
    }
    return null;
  }

  FormulaType? _type(Expr e) {
    switch (e) {
      case NumLit():
        return FormulaType.number;
      case Ref():
        return _ref(e);
      case Unary():
        final t = _type(e.operand);
        if (t == null) return null;
        if (t == FormulaType.date) {
          _error('opType', e, "Can't negate a date");
          return null;
        }
        return t;
      case Binary():
        return _binary(e);
      case Call():
        return _call(e);
    }
  }

  FormulaType? _ref(Ref e) {
    final o = byAlias[e.name];
    if (e.name == selfAlias) {
      refs.add(e.name);
      _error('circular', e, 'Circular reference: ${_label(e.name)} uses itself');
      return o?.type ?? FormulaType.number;
    }
    if (o == null) {
      final all = byAlias.keys.where((a) => a != selfAlias).toList();
      _error('unknownField', e,
          'Unknown field ${e.name}. ${all.isEmpty ? 'This tracker has no other fields.' : 'This tracker has ${all.join(', ')}.'}');
      return null;
    }
    refs.add(e.name);
    if (selfAlias != null && o.isCalculated) {
      final p = _pathToSelf(e.name, {});
      if (p != null) {
        _error('circularChain', e, 'Circular reference: ${_label(selfAlias!)} → ${p.map(_label).join(' → ')}');
      }
    }
    if (o.isArchived && archivedSeen.add(e.name)) {
      _add(IssueSeverity.warning, 'archivedField', e,
          '${o.label} (${o.alias}) is archived. New entries show no value until you restore it or edit the formula.');
    }
    return o.type;
  }

  FormulaType? _binary(Binary e) {
    final l = _type(e.left), r = _type(e.right);
    if (l == null || r == null) return null;
    final t = binaryType(e.op, l, r);
    if (t == null) {
      final a = _typeName[l]!, b = _typeName[r]!;
      _error(
          'opType',
          e,
          switch (e.op) {
            '+' => "Can't add $a and $b",
            '-' => "Can't subtract $b from $a",
            '*' => "Can't multiply $a and $b",
            '/' => "Can't divide $a by $b",
            _ => "Can't raise $a to the power of $b",
          });
      return null;
    }
    if (e.op == '/') _divideCheck(e.right);
    return t;
  }

  /// The ref whose being 0 makes [d] 0, when that is clear.
  Ref? _zeroSource(Expr d) => switch (d) {
        Ref() => d,
        Unary() => _zeroSource(d.operand),
        Binary(op: '^') => _zeroSource(d.left),
        Binary(op: '*' || '/') when d.right is NumLit && (d.right as NumLit).value != 0 => _zeroSource(d.left),
        Binary(op: '*') when d.left is NumLit && (d.left as NumLit).value != 0 => _zeroSource(d.right),
        _ => null,
      };

  void _divideCheck(Expr d) {
    if (d is NumLit && d.value != 0) return;
    final z = _zeroSource(d);
    final o = z == null ? null : byAlias[z.name];
    if (o != null && (o.min ?? 0) > 0) return;
    final who = z?.name ?? src.substring(d.start, d.end);
    final what = o == null ? 'that value' : 'a ${o.label.toLowerCase()}';
    _add(IssueSeverity.warning, 'divideByZero', d,
        'Possible divide by zero when $who = 0. Entries without $what are skipped.');
  }

  FormulaType? _call(Call e) {
    final f = kFunctionsByName[e.name];
    if (f == null) {
      String? best;
      var bd = 3;
      for (final n in kFunctionsByName.keys) {
        final cut = n.length > e.name.length ? n.substring(0, e.name.length) : n;
        final d = n.startsWith(e.name) || e.name.startsWith(n) ? 1 : math.min(_edit(e.name, n), _edit(e.name, cut));
        if (d < bd) {
          bd = d;
          best = n;
        }
      }
      _error('unknownFunction', e,
          'Unknown function ${e.name}.${best == null ? '' : ' Did you mean $best?'}',
          fix: best);
      return null;
    }
    final c = e.args.length;
    if (c < f.minArgs || c > f.maxArgs) {
      final takes = f.minArgs == f.maxArgs
          ? '${f.minArgs} value${f.minArgs == 1 ? '' : 's'}'
          : '${f.minArgs} or ${f.maxArgs} values';
      _error('argCount', e, '${f.name} takes $takes, this has $c');
      return null;
    }
    var ok = true;
    final types = <FormulaType>[];
    for (var k = 0; k < c; k++) {
      final a = e.args[k];
      if (k == f.literalArg) {
        final v = a is NumLit ? a.value : null;
        if (v == null || v != v.roundToDouble() || v < f.litMin || v > f.litMax) {
          _error('nLiteral', a, f.litMessage);
          ok = false;
        }
        continue;
      }
      final t = _type(a);
      if (t == null) {
        ok = false;
      } else {
        types.add(t);
      }
    }
    if (!ok) return null;
    final r = f.typeRule(types);
    if (r.bad >= 0) {
      final a = e.args[r.bad];
      _error('argType', a,
          '${f.name} needs ${r.needs}. ${src.substring(a.start, a.end)} is ${_typeName[types[r.bad]]}.');
      return null;
    }
    return r.type;
  }
}
