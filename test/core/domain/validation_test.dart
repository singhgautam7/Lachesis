import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/domain/validation.dart';
import 'package:lachesis/core/model/config.dart';
import 'package:lachesis/core/model/entry.dart';
import 'package:lachesis/core/model/enums.dart';
import 'package:lachesis/core/model/field.dart';
import 'package:lachesis/core/units/units.dart';

Field f(FieldType t, {FieldConfig c = const FieldConfig(), bool req = false, String? unit, String label = 'Weight'}) => Field()
  ..trackerId = 1
  ..fieldNo = 1
  ..label = label
  ..type = t
  ..unit = unit
  ..isRequired = req
  ..config = c;

EntryValue n(double x) => EntryValue(fieldNo: 1, num: x);

void main() {
  test('required', () {
    expect(validateValue(f(FieldType.number, req: true), null), 'Weight is required');
    expect(validateValue(f(FieldType.number, req: true), EntryValue(fieldNo: 1)), 'Weight is required');
    expect(validateValue(f(FieldType.number), null), isNull);
    expect(validateValue(f(FieldType.photo, req: true), null), 'Weight is required');
    expect(validateValue(f(FieldType.photo, req: true), null, photoCount: 1), isNull);
  });

  test('min and max are compared in base units and shown in the shown unit', () {
    final w = f(FieldType.number, unit: 'kg', c: const FieldConfig(min: 1, max: 500));
    expect(validateValue(w, n(72)), isNull);
    expect(validateValue(w, n(0.5)), 'Enter 1 kg or more');
    expect(validateValue(w, n(600)), 'Enter 500 kg or less');
    // imperial: the same limit is told in lb
    expect(validateValue(w, n(600), system: UnitSystem.imperial), 'Enter 1102 lb or less');
    expect(validateValue(w, n(double.nan)), 'Enter a number');
  });

  test('text length, photo count, rating, select options', () {
    expect(validateValue(f(FieldType.text, c: const FieldConfig(maxLength: 5)), EntryValue(fieldNo: 1, text: 'abcdef')), 'Use 5 characters or fewer');
    expect(validateValue(f(FieldType.photo, c: const FieldConfig(maxPhotos: 2)), null, photoCount: 3), 'Up to 2 photos');
    expect(validateValue(f(FieldType.photo, c: const FieldConfig(maxPhotos: 1)), null, photoCount: 2), 'Up to 1 photo');
    expect(validateValue(f(FieldType.rating), n(6)), 'Choose 1 to 5 stars');
    final sel = f(FieldType.singleSelect, c: const FieldConfig(options: [SelectOption(id: 'a', label: 'A')]));
    expect(validateValue(sel, EntryValue(fieldNo: 1, text: 'a')), isNull);
    expect(validateValue(sel, EntryValue(fieldNo: 1, text: 'zz')), 'Choose one of the options');
    // an archived option still validates, so old entries stay valid
    final arch = f(FieldType.singleSelect, c: const FieldConfig(options: [SelectOption(id: 'a', label: 'A', archived: true)]));
    expect(validateValue(arch, EntryValue(fieldNo: 1, text: 'a')), isNull);
  });

  test('duration max in seconds, dates in the future', () {
    final d = f(FieldType.duration, c: const FieldConfig(max: 86400));
    expect(validateValue(d, n(8 * 3600)), isNull);
    expect(validateValue(d, n(25 * 3600)), 'Up to 24 h');
    final now = DateTime(2026, 11, 28, 12);
    final future = now.add(const Duration(days: 2)).millisecondsSinceEpoch.toDouble();
    expect(validateValue(f(FieldType.dateTime), n(future), now: now), 'Pick a date that is not in the future');
    expect(validateValue(f(FieldType.dateTime, c: const FieldConfig(allowFuture: true)), n(future), now: now), isNull);
  });

  test('archived and calculated fields are never validated', () {
    expect(validateValue(f(FieldType.calculated, req: true), null), isNull);
    expect(validateValue(f(FieldType.number, req: true)..archivedAt = DateTime.now(), null), isNull);
  });

  test('entry day', () {
    expect(validateEntryDay(day: 20261129, today: 20261128), 'Pick a date that is not in the future');
    expect(validateEntryDay(day: 20261129, today: 20261128, allowFuture: true), isNull);
    expect(validateEntryDay(day: 20261128, today: 20261128, oneEntryPerDay: true, dayTaken: true), isNotNull);
    expect(validateEntryDay(day: 20261128, today: 20261128, oneEntryPerDay: false, dayTaken: true), isNull);
  });

  group('soft warning', () {
    final w = f(FieldType.number, c: const FieldConfig(softWarnPct: 20));
    test('over the threshold', () {
      expect(softWarning(w, n(90), n(72)), isTrue);
      expect(softWarning(w, n(55), n(72)), isTrue);
      expect(softWarning(w, n(80), n(72)), isFalse);
    });
    test('skipped when there is nothing to compare with', () {
      expect(softWarning(w, n(90), null), isFalse);
      expect(softWarning(w, n(90), n(0)), isFalse);
      expect(softWarning(w, null, n(72)), isFalse);
      expect(softWarning(f(FieldType.number), n(900), n(72)), isFalse, reason: 'no threshold set');
      expect(softWarning(f(FieldType.text, c: const FieldConfig(softWarnPct: 1)), n(900), n(72)), isFalse);
    });
    test('duration uses it too', () {
      final d = f(FieldType.duration, c: const FieldConfig(softWarnPct: 60));
      expect(softWarning(d, n(3600), n(8 * 3600)), isTrue);
      expect(softWarning(d, n(7 * 3600), n(8 * 3600)), isFalse);
    });
  });
}
