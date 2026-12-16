import 'ast.dart';
import 'token.dart';

const int kMaxFormulaLength = 500;
const int kMaxFormulaDepth = 64;

class _Stop implements Exception {
  _Stop(this.issue);
  final FormulaIssue issue;
}

FormulaIssue _err(String code, int s, int e, String m, {String? fix}) =>
    FormulaIssue(IssueSeverity.error, code, s, e, m, fix: fix);

/// Recursive descent. Returns the AST, or null with the first syntax error.
(Expr?, List<FormulaIssue>) parseFormula(String source) {
  if (source.length > kMaxFormulaLength) {
    return (null, [_err('tooLong', kMaxFormulaLength, source.length, 'This formula is too long')]);
  }
  final toks = tokenizeFormula(source);
  if (toks.isEmpty) {
    return (null, [_err('empty', 0, source.length, 'Type a formula, for example a / b')]);
  }
  try {
    return (_Parser(source, toks).run(), const <FormulaIssue>[]);
  } on _Stop catch (s) {
    return (null, [s.issue]);
  } catch (_) {
    return (null, [_err('unexpectedChar', 0, source.length, "This formula can't be read")]);
  }
}

final _cache = <String, (Expr?, List<FormulaIssue>)>{};

/// In-memory AST cache keyed by source text.
(Expr?, List<FormulaIssue>) parseCached(String source) {
  final hit = _cache[source];
  if (hit != null) return hit;
  if (_cache.length > 300) _cache.clear();
  return _cache[source] = parseFormula(source);
}

class _Parser {
  _Parser(this.src, this.t);
  final String src;
  final List<FormulaToken> t;
  int i = 0;
  int depth = 0;

  FormulaToken? get _cur => i < t.length ? t[i] : null;
  bool _isOp(FormulaToken? k, [String? o]) =>
      k != null && k.type == FormulaTokenType.op && (o == null || k.op == o);

  Expr run() {
    final e = _expr();
    final k = _cur;
    if (k != null) {
      if (k.type == FormulaTokenType.rparen) {
        throw _Stop(_err('extraParen', k.start, k.end, 'This ) has no matching ('));
      }
      throw _Stop(_unexpected(k));
    }
    return e;
  }

  FormulaIssue _unexpected(FormulaToken k) =>
      _err('unexpectedChar', k.start, k.end, "${k.text} can't be used in a formula");

  void _enter() {
    if (++depth > kMaxFormulaDepth) {
      final k = _cur ?? t.last;
      throw _Stop(_err('tooDeep', k.start, k.end, 'This formula has too many brackets'));
    }
  }

  Expr _expr() {
    var l = _term();
    while (_isOp(_cur) && (_cur!.op == '+' || _cur!.op == '-')) {
      final o = t[i++].op;
      final r = _term();
      l = Binary(o, l, r, l.start, r.end);
    }
    return l;
  }

  Expr _term() {
    var l = _unary();
    while (_isOp(_cur) && (_cur!.op == '*' || _cur!.op == '/')) {
      final o = t[i++].op;
      final r = _unary();
      l = Binary(o, l, r, l.start, r.end);
    }
    return l;
  }

  Expr _unary() {
    if (_isOp(_cur, '-')) {
      final k = t[i++];
      _enter();
      final e = _unary();
      depth--;
      return Unary('-', e, k.start, e.end);
    }
    return _power();
  }

  Expr _power() {
    final b = _primary();
    if (_isOp(_cur, '^')) {
      i++;
      _enter();
      final e = _unary();
      depth--;
      return Binary('^', b, e, b.start, e.end);
    }
    return b;
  }

  Never _expectedValue() {
    final k = _cur;
    final prev = i > 0 ? t[i - 1] : null;
    if (prev != null &&
        (prev.type == FormulaTokenType.op ||
            prev.type == FormulaTokenType.lparen ||
            prev.type == FormulaTokenType.comma)) {
      final shown = prev.type == FormulaTokenType.op ? prev.display : prev.text;
      throw _Stop(_err('expectedValue', prev.start, prev.end, 'Expected a value after $shown'));
    }
    final x = k ?? prev!;
    final shown = x.type == FormulaTokenType.op ? x.display : x.text;
    throw _Stop(_err('expectedValue', x.start, x.end, 'Expected a value before $shown'));
  }

  Expr _primary() {
    final k = _cur;
    if (k == null) _expectedValue();
    final Expr node;
    switch (k.type) {
      case FormulaTokenType.number:
        i++;
        node = NumLit(double.tryParse(k.text) ?? 0, k.start, k.end);
      case FormulaTokenType.alias:
        i++;
        node = Ref(k.text, k.start, k.end);
      case FormulaTokenType.function:
        i++;
        final open = t[i++];
        _enter();
        final args = <Expr>[_expr()];
        while (_cur?.type == FormulaTokenType.comma) {
          i++;
          args.add(_expr());
        }
        node = Call(k.text, args, k.start, _close(open).end);
      case FormulaTokenType.lparen:
        i++;
        _enter();
        final e = _expr();
        _close(k);
        node = e; // brackets are not nodes: the inner node keeps its own span
      case FormulaTokenType.error:
        throw _Stop(_unexpected(k));
      case FormulaTokenType.op || FormulaTokenType.rparen || FormulaTokenType.comma:
        _expectedValue();
    }
    final n = _cur;
    if (n != null &&
        (n.type == FormulaTokenType.number ||
            n.type == FormulaTokenType.alias ||
            n.type == FormulaTokenType.function ||
            n.type == FormulaTokenType.lparen)) {
      final p = t[i - 1];
      throw _Stop(_err('implicitMultiply', p.start, n.end, 'Add × between ${p.text} and ${n.text}', fix: '×'));
    }
    return node;
  }

  FormulaToken _close(FormulaToken open) {
    depth--;
    final k = _cur;
    if (k == null) {
      throw _Stop(_err('missingParen', open.start, open.end, 'Missing a closing )'));
    }
    if (k.type == FormulaTokenType.rparen) {
      i++;
      return k;
    }
    throw _Stop(_unexpected(k));
  }
}
