import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/model/config.dart';
import 'package:lachesis/core/model/entry.dart';
import 'package:lachesis/core/model/enums.dart';
import 'package:lachesis/core/model/field.dart';
import 'package:lachesis/core/units/units.dart';
import 'package:lachesis/core/utils/formatters.dart';

Field fld(FieldType t, {String? unit, FieldConfig? c}) => Field()
  ..type = t
  ..unit = unit
  ..config = c ?? const FieldConfig();

void main() {
  test('formatNumber', () {
    for (final c in <(double, int?, bool, String)>[
      (1234567.891, 1, false, '1,234,567.9'),
      (-1234.5, 0, false, '−1,235'),
      (-0.04, 1, false, '0.0'),
      (3.1, 1, true, '+3.1'),
      (-3.1, 1, true, '−3.1'),
      (0, 1, true, '0.0'),
      (72.4, null, false, '72.4'),
      (72, null, false, '72'),
      (0.12345, null, false, '0.123'),
      (1000, null, false, '1,000'),
      (999.5, 0, false, '1,000'),
      (double.nan, 1, false, '–'),
      (double.infinity, null, false, '–'),
    ]) {
      expect(formatNumber(c.$1, decimals: c.$2, signed: c.$3), c.$4, reason: '${c.$1}');
    }
  });

  test('formatDuration', () {
    for (final c in [
      (0, '0 s'), (45, '45 s'), (60, '1 m'), (600, '10 m'), (3600, '1 h'), (25800, '7 h 10 m'), (-3660, '−1 h 1 m'),
      (86400 + 60, '24 h 1 m'),
    ]) {
      expect(formatDuration(c.$1), c.$2);
    }
  });

  test('days and times', () {
    expect(formatDay(20261128), '28 Nov 2026');
    expect(formatDay(20261128, weekday: true, year: false), 'Sat 28 Nov');
    expect(formatDay(20261128, weekday: true), 'Sat 28 Nov 2026');
    expect(formatDay(20260105, year: false), '5 Jan');
    expect(relativeDay(20261128, 20261128), 'Today');
    expect(relativeDay(20261127, 20261128), 'Yesterday');
    expect(relativeDay(20261120, 20261128), '20 Nov');
    expect(relativeDay(20251231, 20260101), 'Yesterday');
    expect(relativeDay(20251120, 20261128), '20 Nov 2025');
    expect(formatTime(DateTime(2026, 11, 28, 7, 40)), '7:40 am');
    expect(formatTime(DateTime(2026, 11, 28, 0, 5)), '12:05 am');
    expect(formatTime(DateTime(2026, 11, 28, 19, 0)), '7:00 pm');
    for (final c in [(0, 'Morning'), (11, 'Morning'), (12, 'Afternoon'), (16, 'Afternoon'), (17, 'Evening'), (23, 'Evening')]) {
      expect(greetingFor(DateTime(2026, 1, 1, c.$1, 59)), c.$2);
    }
  });

  test('formatDaysSpan', () {
    for (final c in [
      (0, 'today'), (1, 'tomorrow'), (-1, 'yesterday'), (106, 'in 106 days'), (120, 'in 120 days'),
      (182, '6 months'), (300, '10 months'), (365, '1 year'), (876, '2.4 years'), (730, '2 years'), (-5, '5 days ago'),
      (-200, '7 months ago'),
    ]) {
      expect(formatDaysSpan(c.$1), c.$2, reason: '${c.$1}');
    }
  });

  test('formatFieldValue', () {
    const metric = UnitSystem.metric, imp = UnitSystem.imperial;
    String fv(Field f, EntryValue? v, [UnitSystem s = metric]) => formatFieldValue(f, v, s);
    EntryValue n(double x) => EntryValue(num: x);
    final w = fld(FieldType.number, unit: 'kg', c: const FieldConfig(decimals: 1));
    expect(fv(w, n(72.4)), '72.4 kg');
    expect(fv(w, n(72.5748), imp), '160.0 lb');
    expect(fv(w, null), '–');
    expect(fv(w, EntryValue()), '–');
    expect(fv(fld(FieldType.number), n(1234)), '1,234');
    expect(fv(fld(FieldType.counter, unit: 'glasses'), n(3), imp), '3 glasses');
    expect(fv(fld(FieldType.calculated, unit: 'kg/m²', c: const FieldConfig(decimals: 1)), n(23.37), imp), '23.4 kg/m²');
    expect(fv(fld(FieldType.calculated, c: const FieldConfig(decimals: 1, signed: true)), n(2)), '+2.0');
    expect(fv(fld(FieldType.text), EntryValue(text: 'hello')), 'hello');
    expect(fv(fld(FieldType.text, c: const FieldConfig(masked: true)), EntryValue(text: 'abcdefgh')), 'abcd•••••');
    expect(fv(fld(FieldType.text, c: const FieldConfig(masked: true)), EntryValue(text: 'ab')), 'ab•••••');
    expect(fv(fld(FieldType.longNote), EntryValue(text: 'a\nb')), 'a\nb');
    expect(fv(fld(FieldType.yesNo), n(1)), 'Yes');
    expect(fv(fld(FieldType.yesNo), n(0)), 'No');
    expect(fv(fld(FieldType.rating), n(4)), '4/5');
    expect(fv(fld(FieldType.rating, c: const FieldConfig(stars: 10)), n(7)), '7/10');
    final opts = FieldConfig(options: const [
      SelectOption(id: 'o1', label: 'Read'),
      SelectOption(id: 'o2', label: 'Reading', archived: true),
    ]);
    expect(fv(fld(FieldType.singleSelect, c: opts), EntryValue(text: 'o2')), 'Reading');
    expect(fv(fld(FieldType.singleSelect, c: opts), EntryValue(text: 'zz')), '–');
    expect(fv(fld(FieldType.multiSelect, c: opts), EntryValue(list: ['o1', 'o2'])), 'Read, Reading');
    expect(fv(fld(FieldType.duration), n(25800)), '7 h 10 m');
    final ms = DateTime(2026, 11, 28, 7, 40).millisecondsSinceEpoch.toDouble();
    expect(fv(fld(FieldType.dateTime), n(ms)), '28 Nov 2026');
    expect(fv(fld(FieldType.dateTime, c: const FieldConfig(withTime: true)), n(ms)), '28 Nov 2026, 7:40 am');
    expect(fv(fld(FieldType.checklist), EntryValue(list: ['1|a|1', '2|b|0', '3|c|1'])), '2 of 3');
    expect(fv(fld(FieldType.photo), EntryValue(list: ['p'])), '1 photo');
  });

  test('a change in a duration reads as time, not seconds', () {
    final f = Field()..type = FieldType.duration;
    expect(formatDelta(f, -3000), '−50 m');
    expect(formatDelta(f, 3900), '+1 h 5 m');
  });
}
