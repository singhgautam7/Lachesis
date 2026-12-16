import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/model/enums.dart';
import 'package:lachesis/core/model/field.dart';
import 'package:lachesis/core/units/units.dart';

Field fld(String? unit, {String? display}) => Field()
  ..type = FieldType.number
  ..unit = unit
  ..displayUnit = display;

void main() {
  test('known conversions', () {
    for (final c in [
      (160.0, 'lb', 'kg', 72.5748),
      (1.0, 'kg', 'g', 1000.0),
      (1.0, 'st', 'lb', 14.0),
      (16.0, 'oz', 'lb', 1.0),
      (176.0, 'cm', 'in', 69.2913),
      (6.0, 'ft', 'in', 72.0),
      (1.0, 'mi', 'km', 1.609344),
      (1.0, 'gal', 'L', 3.785411784),
      (1000.0, 'ml', 'L', 1.0),
      (8.0, 'fl oz', 'cup', 1.0),
      (100.0, '°C', '°F', 212.0),
      (-40.0, '°F', '°C', -40.0),
      (37.0, '°C', '°F', 98.6),
      (1.0, 'kcal', 'kJ', 4.184),
      (90.0, 'min', 'h', 1.5),
    ]) {
      expect(convertUnit(c.$1, c.$2, c.$3), closeTo(c.$4, 1e-3), reason: '${c.$2}>${c.$3}');
    }
  });

  test('round trip through every convertible pair of a family', () {
    for (final a in kUnits) {
      for (final b in kUnits) {
        if (a.family != b.family || a.factor == null || b.factor == null) continue;
        expect(convertUnit(convertUnit(12.34, a.id, b.id), b.id, a.id), closeTo(12.34, 1e-9), reason: '${a.id}/${b.id}');
      }
    }
  });

  test('no conversion across families or for health readings, unknown units', () {
    for (final c in [('kg', 'cm'), ('mg/dL', 'mmol/L'), ('bpm', 'mmHg'), ('kg', 'glasses'), ('x', 'y')]) {
      expect(convertUnit(5, c.$1, c.$2), 5);
    }
    expect(unitById('L')?.family, UnitFamily.volume);
    expect(unitById('nope'), isNull);
    expect(unitById(null), isNull);
    expect({for (final u in kUnits) u.id}.length, kUnits.length);
  });

  test('partners', () {
    for (final c in [
      ('kg', 'lb'), ('g', 'oz'), ('cm', 'in'), ('m', 'ft'), ('km', 'mi'), ('ml', 'fl oz'), ('L', 'gal'), ('°C', '°F'),
    ]) {
      expect(partnerUnit(c.$1, UnitSystem.imperial), c.$2);
      expect(partnerUnit(c.$1, UnitSystem.metric), c.$1);
      expect(partnerUnit(c.$2, UnitSystem.metric), c.$1);
      expect(partnerUnit(c.$2, UnitSystem.imperial), c.$2);
    }
    for (final u in ['bpm', 'mmHg', 'mg/dL', 'mmol/L', 'kcal', 'kJ', 'glasses', 'st', null]) {
      expect(partnerUnit(u, UnitSystem.imperial), isNull, reason: '$u');
    }
  });

  test('shownUnit, toShown, toStored', () {
    expect(shownUnit(fld('kg'), UnitSystem.imperial), 'lb');
    expect(shownUnit(fld('kg'), UnitSystem.metric), 'kg');
    expect(shownUnit(fld('kg', display: 'st'), UnitSystem.imperial), 'st');
    expect(shownUnit(fld('mg/dL'), UnitSystem.imperial), 'mg/dL');
    expect(shownUnit(fld('glasses'), UnitSystem.imperial), 'glasses');
    expect(shownUnit(fld(null), UnitSystem.imperial), isNull);
    expect(toStored(fld('kg'), 160, UnitSystem.imperial), closeTo(72.5748, 1e-3));
    expect(toShown(fld('kg'), toStored(fld('kg'), 160, UnitSystem.imperial), UnitSystem.imperial), closeTo(160, 1e-9));
    expect(toShown(fld('kg'), 72.4, UnitSystem.metric), 72.4);
    expect(toShown(fld('°C'), 37, UnitSystem.imperial), closeTo(98.6, 1e-9));
    expect(toStored(fld('°C'), 98.6, UnitSystem.imperial), closeTo(37, 1e-9));
    expect(toShown(fld('glasses'), 3, UnitSystem.imperial), 3);
    expect(toShown(fld(null), 3, UnitSystem.imperial), 3);
  });
}
