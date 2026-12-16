import '../model/field.dart';

enum UnitSystem { metric, imperial }

enum UnitFamily { weight, length, volume, temperature, health, time }

/// [factor] and [offset] go to the family's base: `base = v * factor + offset`.
/// A null factor means the unit is never converted (mg/dL, bpm...).
class Unit {
  const Unit(this.id, this.name, this.family, [this.factor = 1, this.offset = 0]);
  final String id, name;
  final UnitFamily family;
  final double? factor;
  final double offset;
}

const _w = UnitFamily.weight, _l = UnitFamily.length, _v = UnitFamily.volume;
const _t = UnitFamily.temperature, _h = UnitFamily.health, _m = UnitFamily.time;

const List<Unit> kUnits = [
  Unit('kg', 'Kilograms', _w),
  Unit('g', 'Grams', _w, 0.001),
  Unit('lb', 'Pounds', _w, 0.45359237),
  Unit('oz', 'Ounces', _w, 0.028349523125),
  Unit('st', 'Stone', _w, 6.35029318),
  Unit('m', 'Metres', _l),
  Unit('cm', 'Centimetres', _l, 0.01),
  Unit('mm', 'Millimetres', _l, 0.001),
  Unit('km', 'Kilometres', _l, 1000),
  Unit('in', 'Inches', _l, 0.0254),
  Unit('ft', 'Feet', _l, 0.3048),
  Unit('mi', 'Miles', _l, 1609.344),
  Unit('L', 'Litres', _v),
  Unit('ml', 'Millilitres', _v, 0.001),
  Unit('cup', 'Cups', _v, 0.2365882365),
  Unit('fl oz', 'Fluid ounces', _v, 0.0295735295625),
  Unit('gal', 'Gallons', _v, 3.785411784),
  Unit('°C', 'Celsius', _t),
  Unit('°F', 'Fahrenheit', _t, 5 / 9, -160 / 9),
  Unit('bpm', 'Beats per minute', _h, null),
  Unit('mmHg', 'mmHg', _h, null),
  Unit('mg/dL', 'mg/dL', _h, null),
  Unit('mmol/L', 'mmol/L', _h, null),
  Unit('kcal', 'Kilocalories', _h),
  Unit('kJ', 'Kilojoules', _h, 1 / 4.184),
  Unit('min', 'Minutes', _m),
  Unit('h', 'Hours', _m, 60),
];

final Map<String, Unit> _byId = {for (final u in kUnits) u.id: u};

Unit? unitById(String? id) => id == null ? null : _byId[id];

/// Same family and both convertible, else returns [v] unchanged.
double convertUnit(double v, String from, String to) {
  final a = _byId[from], b = _byId[to];
  if (a == null || b == null || a.family != b.family || a.factor == null || b.factor == null) return v;
  if (from == to) return v;
  return (v * a.factor! + a.offset - b.offset) / b.factor!;
}

// metric <-> imperial. Units not listed (st, mm, cup, health) have no partner.
const _metricToImperial = {
  'kg': 'lb',
  'g': 'oz',
  'cm': 'in',
  'm': 'ft',
  'km': 'mi',
  'ml': 'fl oz',
  'L': 'gal',
  '°C': '°F',
};
final _imperialToMetric = {for (final e in _metricToImperial.entries) e.value: e.key};

/// kg -> lb for imperial. A unit already in the chosen system is its own
/// partner. Null when there is none.
String? partnerUnit(String? unitId, UnitSystem system) {
  if (unitId == null) return null;
  final toImp = _metricToImperial[unitId], toMet = _imperialToMetric[unitId];
  if (toImp == null && toMet == null) return null;
  return system == UnitSystem.imperial ? (toImp ?? unitId) : (toMet ?? unitId);
}

/// What the field shows: displayUnit, else the partner, else its own unit.
String? shownUnit(Field f, UnitSystem system) => f.displayUnit ?? partnerUnit(f.unit, system) ?? f.unit;

double toShown(Field f, double stored, UnitSystem s) {
  final from = f.unit, to = shownUnit(f, s);
  return from == null || to == null ? stored : convertUnit(stored, from, to);
}

double toStored(Field f, double shown, UnitSystem s) {
  final base = f.unit, from = shownUnit(f, s);
  return base == null || from == null ? shown : convertUnit(shown, from, base);
}
