import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/domain/evolution.dart';
import 'package:lachesis/core/model/config.dart';
import 'package:lachesis/core/model/enums.dart';

/// One test per row of the table in data-model.md §3. The rows that need a
/// database (archive a field, tighten a limit) are in test/core/data.
void main() {
  test('text to long note is allowed', () {
    expect(canChangeType(FieldType.text, FieldType.longNote), isNull);
    expect(canChangeType(FieldType.text, FieldType.text), isNull);
  });

  test('any other type change is blocked with the exact message', () {
    expect(canChangeType(FieldType.number, FieldType.photo), "You can't change Number to Photo. Archive this field and add a new one.");
    expect(canChangeType(FieldType.longNote, FieldType.text), isNotNull, reason: 'only text to long note is listed');
    for (final a in FieldType.values) {
      for (final b in FieldType.values) {
        if (a == b || (a == FieldType.text && b == FieldType.longNote)) continue;
        expect(canChangeType(a, b), isNotNull, reason: '$a -> $b');
      }
    }
  });

  test('unit to another family is blocked once there are values', () {
    expect(canChangeUnit('kg', 'cm', hasValues: true), 'kg and cm measure different things. Add a new field.');
    expect(canChangeUnit('kg', 'cm', hasValues: false), isNull);
    expect(canChangeUnit('kg', 'cm', hasValues: false, usedByFormula: true), isNotNull);
    expect(canChangeUnit('kg', 'lb', hasValues: true), isNull, reason: 'same family');
    expect(canChangeUnit('kg', 'kg', hasValues: true), isNull);
    expect(canChangeUnit('glasses', 'cups', hasValues: true), isNull, reason: 'custom text labels');
    expect(canChangeUnit('kg', 'glasses', hasValues: true), isNotNull);
  });

  test('display unit within a family only', () {
    expect(canChangeDisplayUnit('kg', 'lb'), isNull);
    expect(canChangeDisplayUnit('kg', null), isNull);
    expect(canChangeDisplayUnit('kg', 'cm'), isNotNull);
    expect(canChangeDisplayUnit('glasses', 'kg'), isNotNull);
  });

  test('removing a select option archives it, restoring brings it back', () {
    const c = FieldConfig(options: [SelectOption(id: 'a', label: 'Okay'), SelectOption(id: 'b', label: 'Low')]);
    final r = archiveOption(c, 'a');
    expect(r.options.map((o) => (o.id, o.archived)), [('a', true), ('b', false)]);
    expect(r.options.first.label, 'Okay');
    expect(restoreOption(r, 'a').options.first.archived, isFalse);
  });
}
