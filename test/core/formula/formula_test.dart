import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/formula/formula.dart';

const N = FormulaType.number, D = FormulaType.duration, T = FormulaType.date;

FormulaOperand op(String a, FormulaType t,
        {String? label, bool archived = false, double? min, String? source, bool calc = false}) =>
    FormulaOperand(
        alias: a, label: label ?? a.toUpperCase(), type: t, isArchived: archived, min: min, source: source, isCalculated: calc);

final base = [op('a', N), op('b', N), op('c', N), op('d', N), op('t', D), op('x', T), op('y', T)];

FormulaAnalysis an(String s, [List<FormulaOperand>? o, String? self, String? label]) =>
    analyzeFormula(s, o ?? base, selfAlias: self, selfLabel: label);

/// Errors only, as "code@start-end".
List<String> errs(String s, [List<FormulaOperand>? o]) => [
      for (final i in an(s, o).issues)
        if (i.severity == IssueSeverity.error) '${i.code}@${i.start}-${i.end}'
    ];

List<double?> ev(String s, Map<String, List<double?>> cols,
    {List<FormulaOperand>? ops, DateTime? now, int? len}) {
  final calc = op('z', N, label: 'Z', source: s, calc: true);
  final r = evaluateAll(
      operands: [...(ops ?? base), calc],
      inputs: cols,
      length: len ?? cols.values.first.length,
      now: now ?? DateTime(2026, 11, 28));
  return r['z']!;
}

void main() {
  test('tokenizer', () {
    final t = tokenizeFormula('2 × a−.5 ÷ round(b)');
    expect(t.map((e) => e.text).toList(), ['2', '×', 'a', '−', '.5', '÷', 'round', '(', 'b', ')']);
    expect(t.map((e) => e.start).toList(), [0, 2, 4, 5, 6, 9, 11, 16, 17, 18]);
    expect(t[1].op, '*');
    expect(t[6].type, FormulaTokenType.function);
    expect(tokenizeFormula('A#').last.type, FormulaTokenType.error);
    expect(tokenizeFormula('A').first.text, 'a');
    expect(tokenizeFormula('a😀').last.end, 3);
  });

  group('parser', () {
    String show(Expr e) => switch (e) {
          NumLit() => '${e.value}',
          Ref() => e.name,
          Unary() => '(-${show(e.operand)})',
          Binary() => '(${show(e.left)}${e.op}${show(e.right)})',
          Call() => '${e.name}[${e.args.map(show).join(',')}]',
        };
    for (final c in const {
      'a+b*c': '(a+(b*c))',
      'a-b-c': '((a-b)-c)',
      'a/b/c': '((a/b)/c)',
      '-2^2': '(-(2.0^2.0))',
      '2^3^2': '(2.0^(3.0^2.0))',
      '2^-2': '(2.0^(-2.0))',
      '(a+b)*c': '((a+b)*c)',
      'ROUND(a/b, 1)': 'round[(a/b),1.0]',
      '--a': '(-(-a))',
      'a × b ÷ c − d': '(((a*b)/c)-d)',
    }.entries) {
      test(c.key, () => expect(show(parseFormula(c.key).$1!), c.value));
    }
    for (final c in const {
      '': 'empty@0-0',
      '  ': 'empty@0-2',
      'a +': 'expectedValue@2-3',
      'a − ': 'expectedValue@2-3',
      '*a': 'expectedValue@0-1',
      'a # b': 'unexpectedChar@2-3',
      '(a+b': 'missingParen@0-1',
      'a+b)': 'extraParen@3-4',
      '2a': 'implicitMultiply@0-2',
      'a b': 'implicitMultiply@0-3',
      '(a)(b)': 'implicitMultiply@2-4',
      'round(a,)': 'expectedValue@7-8',
      'round(': 'expectedValue@5-6',
      'round(a': 'missingParen@5-6',
      'a,b': 'unexpectedChar@1-2',
    }.entries) {
      test('error "${c.key}"', () {
        final (e, i) = parseFormula(c.key);
        expect(e, isNull);
        expect('${i.single.code}@${i.single.start}-${i.single.end}', c.value);
      });
    }
    test('messages', () {
      String m(String s) => parseFormula(s).$2.single.message;
      expect(m('a −'), 'Expected a value after −');
      expect(m('a*'), 'Expected a value after ×');
      expect(m('a#'), "# can't be used in a formula");
      expect(m('(a'), 'Missing a closing )');
      expect(m('a)'), 'This ) has no matching (');
      expect(m('2a'), 'Add × between 2 and a');
      expect(m(''), 'Type a formula, for example a / b');
    });
    test('limits', () {
      expect(parseFormula('1+' * 251).$2.single.code, 'tooLong');
      expect(parseFormula('${'(' * 70}a${')' * 70}').$2.single.code, 'tooDeep');
      expect(parseFormula('${'-' * 100}a').$2.single.code, 'tooDeep');
      expect(parseFormula('${'(' * 64}a${')' * 64}').$1, isNotNull);
      expect(parseFormula('a${'+a' * 240}').$1, isNotNull);
    });
  });

  group('types', () {
    String tp(String s) => an(s).resultType?.name ?? 'err';
    for (final c in const {
      'a+a': 'number', 'a-a': 'number', 'a*a': 'number', 'a/a': 'number', 'a^a': 'number',
      't+t': 'duration', 't-t': 'duration', 't*a': 'duration', 'a*t': 'duration', 't/a': 'duration',
      't/t': 'number', 'x-x': 'duration', 'x+t': 'date', 't+x': 'date', 'x-t': 'date',
      '-a': 'number', '-t': 'duration',
      'x+a': 'err', 'a+x': 'err', 'x+x': 'err', 'x*a': 'err', 't+a': 'err', 'a/t': 'err', 't*t': 'err',
      't^a': 'err', 'a-t': 'err', 'a-x': 'err', 't-x': 'err', '-x': 'err', 'a/x': 'err',
    }.entries) {
      test(c.key, () => expect(tp(c.key), c.value));
    }
    for (final c in const {
      'round(a)': 'number', 'round(t)': 'err', 'abs(a)': 'number', 'abs(t)': 'duration', 'abs(x)': 'err',
      'min(a,a)': 'number', 'max(t,t)': 'duration', 'min(x,x)': 'date', 'min(a,t)': 'err',
      'prev(a)': 'number', 'prev(x)': 'date', 'delta(a)': 'number', 'delta(t)': 'duration',
      'delta(x)': 'duration', 'pct_change(a)': 'number', 'pct_change(t)': 'number', 'pct_change(x)': 'err',
      'avg_last(a,3)': 'number', 'avg_last(t,3)': 'duration', 'avg_last(x,3)': 'err',
      'sum_last(t,3)': 'duration', 'sum_last(x,3)': 'err',
      'days_since(x)': 'number', 'days_since(a)': 'err', 'days_between(x,y)': 'number',
      'days_between(x,a)': 'err', 'avg_last(a/b,7)': 'number',
    }.entries) {
      test(c.key, () => expect(tp(c.key), c.value));
    }
    test('issue codes and messages', () {
      String m(String s, [List<FormulaOperand>? o]) => an(s, o).issues.first.message;
      expect(an('a+x').issues.single.code, 'opType');
      expect(m('a+x'), "Can't add a number and a date");
      expect(m('days_since(a)'), 'days_since needs a date. a is a number.');
      expect(m('round(a,1,2)'), 'round takes 1 or 2 values, this has 3');
      expect(m('abs(a,b)'), 'abs takes 1 value, this has 2');
      expect(m('min(a)'), 'min takes 2 values, this has 1');
      expect(m('e+a'), 'Unknown field e. This tracker has a, b, c, d, t, x, y.');
      expect(m('avrg(a)'), 'Unknown function avrg. Did you mean avg_last?');
      expect(m('zzzz(a)'), 'Unknown function zzzz.');
      for (final s in ['avg_last(a,0)', 'avg_last(a,366)', 'avg_last(a,1.5)', 'sum_last(a,b)', 'avg_last(a,-1)']) {
        expect(an(s).issues.single.code, 'nLiteral', reason: s);
      }
      expect(m('avg_last(a,0)'), 'The number of entries must be a whole number from 1 to 365');
      expect(errs('round(a,11)'), ['nLiteral@8-10']);
      expect(an('round(a,10)').isValid, isTrue);
      expect(an('a+').isValid, isFalse);
    });
    test('divide by zero warning', () {
      final o = [op('a', N), op('b', N, label: 'Height'), op('h', N, min: 1)];
      String? w(String s) => an(s, o).issues.where((i) => i.code == 'divideByZero').map((i) => i.message).firstOrNull;
      expect(w('a/b'), 'Possible divide by zero when b = 0. Entries without a height are skipped.');
      expect(w('a/(b/100)^2'), contains('when b = 0'));
      expect(w('a/h'), isNull);
      expect(w('a/2'), isNull);
      expect(w('a/0'), isNotNull);
      expect(an('a/b', o).isValid, isTrue);
      expect(an('a/(a-b)', o).issues.single.message, contains('when a-b = 0'));
    });
    test('usesToday, refs', () {
      expect(an('days_since(x)').usesToday, isTrue);
      expect(an('a+b').usesToday, isFalse);
      expect(an('a+b*t').refs, {'a', 'b', 't'});
      final o = [...base, op('q', N, calc: true, source: 'days_since(x)')];
      expect(an('q+1', o).usesToday, isTrue);
    });
  });

  group('functions', () {
    final v = <String, List<double?>>{
      'a': [1, 2, null, 4, 8],
      'b': [2, 0, 5, null, 4],
    };
    for (final c in <String, List<double?>>{
      'a+b': [3, 2, null, null, 12],
      'a/b': [0.5, null, null, null, 2],
      'a*2': [2, 4, null, 8, 16],
      '-a': [-1, -2, null, -4, -8],
      'prev(a)': [null, 1, 2, 2, 4],
      'prev(prev(a))': [null, null, 1, 2, 2],
      'delta(a)': [null, 1, null, 2, 4],
      'pct_change(a)': [null, 100, null, 100, 100],
      'avg_last(a,2)': [1, 1.5, null, 3, 6],
      'avg_last(a,100)': [1, 1.5, null, 7 / 3, 15 / 4],
      'sum_last(a,3)': [1, 3, null, 7, 14],
      'sum_last(a,1)': [1, 2, null, 4, 8],
      'min(a,b)': [1, 0, null, null, 4],
      'max(a,b)': [2, 2, null, null, 8],
      'abs(delta(a)-5)': [null, 4, null, 3, 1],
      'avg_last(a/b,2)': [0.5, null, null, null, 1.25],
      'round(a/3,1)': [0.3, 0.7, null, 1.3, 2.7],
      'round(a/3)': [0, 1, null, 1, 3],
      'a^2': [1, 4, null, 16, 64],
    }.entries) {
      test(c.key, () {
        final r = ev(c.key, v);
        for (var i = 0; i < r.length; i++) {
          expect(r[i], c.value[i] == null ? isNull : closeTo(c.value[i]!, 1e-9), reason: '${c.key}[$i]');
        }
      });
    }
    test('round half away from zero', () {
      expect(ev('round(a,2)', {'a': [2.675, -2.675, 1.005]}), [2.68, -2.68, 1.01]);
      expect(ev('round(a)', {'a': [2.5, -2.5, 0.49, 0.5, -0.5]}), [3, -3, 0, 1, -1]);
    });
    test('prev with back-dated order (columns already sorted) and window larger than history', () {
      expect(ev('sum_last(a,365)', {'a': [3, 1, 2]}), [3, 4, 6]);
      expect(ev('delta(a)', {'a': [3]}), [null]);
      expect(ev('a', {'a': <double?>[]}, len: 0), isEmpty);
    });
    test('missing values and faults', () {
      final z = {'a': <double?>[1, -8, 0, null, 1e308]};
      expect(ev('a/0', z), everyElement(isNull));
      expect(ev('0/a', z), [0, -0.0, null, null, 0]);
      expect(ev('a^0.5', z), [1, null, 0, null, closeTo(1e154, 1e140)]);
      expect(ev('a*a', z), [1, 64, 0, null, null]);
      expect(ev('a+a', z)[4], isNull);
      expect(ev('pct_change(a)', {'a': [0, 5, 7]}), [null, null, 40]);
      expect(ev('a', {'a': [1, 2]}, len: 4), [1, 2, null, null]);
      expect(ev('a+1', <String, List<double?>>{}, len: 2), [null, null]);
      expect(ev('a+', z), everyElement(isNull));
    });
    test('duration and date maths', () {
      final x1 = DateTime(2026, 11, 1).millisecondsSinceEpoch.toDouble();
      final x2 = DateTime(2026, 11, 1, 12).millisecondsSinceEpoch.toDouble();
      expect(ev('x-y', {'x': [x2], 'y': [x1]}), [43200]);
      expect(ev('y+t', {'y': [x1], 't': [3600]}), [x1 + 3600000]);
      expect(ev('t/t', {'t': [60]}), [1]);
      expect(ev('t*2', {'t': [60]}), [120]);
      expect(ev('delta(x)', {'x': [x1, x2]}), [null, 43200]);
      expect(ev('avg_last(t,2)', {'t': [60, 120]}), [60, 90]);
    });
    test('dates', () {
      double ms(int y, int m, int d, [int h = 0]) => DateTime(y, m, d, h).millisecondsSinceEpoch.toDouble();
      for (final c in [
        (ms(2026, 3, 7, 23), ms(2026, 3, 9, 1), 2.0), // US DST 8 Mar, EU 29 Mar
        (ms(2026, 3, 28, 23), ms(2026, 3, 30, 0), 2.0),
        (ms(2026, 10, 24, 12), ms(2026, 10, 26, 12), 2.0),
        (ms(2028, 2, 28), ms(2028, 3, 1), 2.0), // leap day
        (ms(2027, 2, 28), ms(2027, 3, 1), 1.0),
        (ms(2026, 11, 28, 23), ms(2026, 11, 28, 1), 0.0),
        (ms(2026, 12, 1), ms(2026, 11, 1), 30.0), // order does not matter
      ]) {
        expect(ev('days_between(x,y)', {'x': [c.$1], 'y': [c.$2]}), [c.$3]);
      }
      final now = DateTime(2026, 11, 28, 0, 5);
      expect(ev('days_since(x)', {'x': [ms(2026, 11, 27, 23, ), ms(2026, 11, 28), ms(2026, 11, 30), null]}, now: now),
          [1, 0, -2, null]);
      expect(ev('days_since(x)', {'x': [1e300, double.nan]}), [null, null]);
    });
  });

  group('graph', () {
    List<FormulaOperand> ops(Map<String, String> calc) => [
          op('a', N),
          op('b', N),
          for (final e in calc.entries) op(e.key, N, label: 'F${e.key}', calc: true, source: e.value),
        ];
    test('self, two and three step cycles', () {
      var r = an('delta(f)', [...base, op('f', N)], 'f', 'BMI');
      expect(r.issues.single.message, 'Circular reference: BMI uses itself');
      final o2 = ops({'p': 'a+q', 'q': 'p+1'});
      r = an('p+1', o2, 'q', 'Q');
      expect(r.issues.single.code, 'circularChain');
      expect(r.issues.single.message, 'Circular reference: Q → Fp → Q');
      final o3 = ops({'p': 'q', 'q': 'r', 'r': 'a'});
      r = an('p', o3, 'r', 'BMI');
      expect(r.issues.single.message, 'Circular reference: BMI → Fp → Fq → BMI');
      expect(an('a', o3, 'r', 'R').isValid, isTrue);
    });
    test('loaded cycles are all null, others evaluate, calculated uses calculated in order', () {
      final o = ops({'za': 'zb+1', 'zb': 'za+1', 'zc': 'zc', 'ya': 'yb*2', 'yb': 'a+b', 'yc': 'za+1'});
      final r = evaluateAll(operands: o, inputs: {'a': [1, 2], 'b': [3, 4]}, length: 2, now: DateTime(2026));
      expect(r['za'], [null, null]);
      expect(r['zb'], [null, null]);
      expect(r['zc'], [null, null]);
      expect(r['yc'], [null, null]);
      expect(r['yb'], [4, 6]);
      expect(r['ya'], [8, 12]);
    });
    test('invalid source gives nulls, never throws', () {
      final o = ops({'p': 'a +', 'q': ''});
      final r = evaluateAll(operands: o, inputs: {'a': [1]}, length: 1, now: DateTime(2026));
      expect(r, {'p': [null], 'q': [null]});
    });
  });

  test('archived field: old results stay, new are empty, restore brings them back', () {
    final arch = [op('a', N), op('c', N, label: 'Waist', archived: true)];
    final r = an('a+c', arch);
    expect(r.isValid, isTrue);
    expect(r.issues.single.severity, IssueSeverity.warning);
    expect(r.issues.single.message,
        'Waist (c) is archived. New entries show no value until you restore it or edit the formula.');
    expect(ev('a+c', {'a': [1, 2, 3], 'c': [10, 20, null]}, ops: arch), [11, 22, null]);
    expect(ev('a+c', {'a': [1, 2, 3], 'c': [10, 20, 30]}, ops: [op('a', N), op('c', N)]), [11, 22, 33]);
  });

  test('BMI is 23.4 in kg/cm and when typed as lb/in then stored in base units', () {
    final ops = [op('a', N, label: 'Weight'), op('b', N, label: 'Height', min: 1)];
    const f = 'round(z0 / (b/100)^2, 1)';
    List<double?> bmi(double kg, double cm) => ev(f.replaceAll('z0', 'a'), {'a': [kg], 'b': [cm]}, ops: ops);
    expect(bmi(72.4, 176), [23.4]);
    // 159.6 lb and 69.3 in as typed, stored as kg and cm
    final kg = 159.6 * 0.45359237, cm = 69.3 * 2.54;
    expect(bmi(kg, cm), [23.4]);
    expect(an(f.replaceAll('z0', 'a'), ops).issues, isEmpty);
  });

  test('fuzz: 10,000 random strings never throw and stay in bounds', () {
    final rnd = Random(20261128);
    const parts = ['a', 'b', 'z', 'x', '1', '2.5', '.', '(', ')', ',', '+', '-', '*', '/', '^', '×', '÷', '−', ' ', '#',
      'round', 'avg_last', 'days_since', 'delta', 'prev', 'min', 'é', '😀', '\u0000', '9' '9' '9', '_', 'ab', 'xyz'];
    for (var n = 0; n < 10000; n++) {
      final s = rnd.nextInt(8) == 0
          ? String.fromCharCodes([for (var k = rnd.nextInt(30); k > 0; k--) rnd.nextInt(0x3000)])
          : [for (var k = rnd.nextInt(25); k > 0; k--) parts[rnd.nextInt(parts.length)]].join();
      final r = an(s, [...base, op('f', N, calc: true, source: 'a+1')], 'f', 'F');
      for (final i in r.issues) {
        expect(i.start >= 0 && i.start <= i.end && i.end <= s.length, isTrue, reason: '"$s" $i');
      }
      for (final t in tokenizeFormula(s)) {
        expect(t.start >= 0 && t.start < t.end && t.end <= s.length, isTrue, reason: '"$s"');
      }
      if (r.isValid) ev(s, {'a': [1, 2, null], 'b': [0, 1, 2], 'x': [1e12, 2e12, 3e12]}, len: 3);
    }
  });
}
