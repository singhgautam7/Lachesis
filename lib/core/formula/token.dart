/// Tokenizer. Never throws. Positions are UTF-16 offsets into the source.
enum FormulaTokenType { number, alias, function, op, lparen, rparen, comma, error }

class FormulaToken {
  const FormulaToken(this.type, this.text, this.start, this.end);
  final FormulaTokenType type;
  final String text;
  final int start, end;

  /// Operator normalised to + - * / ^ (typographic forms mapped).
  String get op => switch (text) {
        '×' => '*',
        '÷' => '/',
        '−' => '-',
        _ => text,
      };

  /// Operator as the editor shows it.
  String get display => switch (op) {
        '-' => '−',
        '*' => '×',
        '/' => '÷',
        _ => text,
      };

  @override
  String toString() => '$type($text $start-$end)';
}

typedef Token = FormulaToken;

bool _isSpace(int c) =>
    c <= 32 || c == 0xA0 || (c >= 0x2000 && c <= 0x200B) || c == 0x202F || c == 0x205F || c == 0x3000 || c == 0xFEFF;
bool _isDigit(int c) => c >= 48 && c <= 57;
bool _isWord(int c) => (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c == 95;

List<FormulaToken> tokenizeFormula(String s) {
  final out = <FormulaToken>[];
  final n = s.length;
  var i = 0;
  while (i < n) {
    final c = s.codeUnitAt(i);
    if (_isSpace(c)) {
      i++;
    } else if (_isDigit(c) || (c == 46 && i + 1 < n && _isDigit(s.codeUnitAt(i + 1)))) {
      final st = i;
      while (i < n && _isDigit(s.codeUnitAt(i))) {
        i++;
      }
      if (i < n && s.codeUnitAt(i) == 46) {
        i++;
        while (i < n && _isDigit(s.codeUnitAt(i))) {
          i++;
        }
      }
      out.add(FormulaToken(FormulaTokenType.number, s.substring(st, i), st, i));
    } else if (_isWord(c)) {
      final st = i;
      while (i < n && _isWord(s.codeUnitAt(i))) {
        i++;
      }
      out.add(FormulaToken(FormulaTokenType.alias, s.substring(st, i).toLowerCase(), st, i));
    } else {
      final st = i;
      i++;
      final type = switch (c) {
        43 || 45 || 42 || 47 || 94 || 0xD7 || 0xF7 || 0x2212 => FormulaTokenType.op,
        40 => FormulaTokenType.lparen,
        41 => FormulaTokenType.rparen,
        44 => FormulaTokenType.comma,
        _ => FormulaTokenType.error,
      };
      // Keep a surrogate pair in one token so spans never split a character.
      if (type == FormulaTokenType.error && c >= 0xD800 && c < 0xDC00 && i < n) {
        final d = s.codeUnitAt(i);
        if (d >= 0xDC00 && d < 0xE000) i++;
      }
      out.add(FormulaToken(type, s.substring(st, i), st, i));
    }
  }
  // Names of 3+ letters followed by "(" are functions.
  for (var k = 0; k + 1 < out.length; k++) {
    if (out[k].type == FormulaTokenType.alias &&
        out[k].text.length >= 3 &&
        out[k + 1].type == FormulaTokenType.lparen) {
      final t = out[k];
      out[k] = FormulaToken(FormulaTokenType.function, t.text, t.start, t.end);
    }
  }
  return out;
}
