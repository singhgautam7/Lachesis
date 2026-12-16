enum FormulaType { number, duration, date }

enum IssueSeverity { error, warning }

class FormulaIssue {
  FormulaIssue(this.severity, this.code, this.start, this.end, this.message, {this.fix});
  IssueSeverity severity;
  String code;
  int start, end;
  String message;
  String? fix;

  @override
  String toString() => '$code[$start,$end) $message';
}

sealed class Expr {
  const Expr(this.start, this.end);
  final int start, end;
}

class NumLit extends Expr {
  const NumLit(this.value, super.start, super.end);
  final double value;
}

/// [name] is lower case. It is an alias if the checker finds one.
class Ref extends Expr {
  const Ref(this.name, super.start, super.end);
  final String name;
}

class Unary extends Expr {
  const Unary(this.op, this.operand, super.start, super.end);
  final String op;
  final Expr operand;
}

class Binary extends Expr {
  const Binary(this.op, this.left, this.right, super.start, super.end);
  final String op;
  final Expr left, right;
}

class Call extends Expr {
  const Call(this.name, this.args, super.start, super.end);
  final String name;
  final List<Expr> args;
}

/// Every node, depth first.
void walkExpr(Expr e, void Function(Expr) f) {
  f(e);
  switch (e) {
    case Unary():
      walkExpr(e.operand, f);
    case Binary():
      walkExpr(e.left, f);
      walkExpr(e.right, f);
    case Call():
      for (final a in e.args) {
        walkExpr(a, f);
      }
    default:
  }
}
