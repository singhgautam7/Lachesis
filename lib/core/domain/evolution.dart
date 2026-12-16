import '../model/config.dart';
import '../model/enums.dart';
import '../units/units.dart';

/// Changing a form after logging (data-model.md §3). Each check returns null
/// when the change is allowed, or the message to show.

String? canChangeType(FieldType from, FieldType to) {
  if (from == to) return null;
  if (from == FieldType.text && to == FieldType.longNote) return null;
  return "You can't change ${from.label} to ${to.label}. Archive this field and add a new one.";
}

/// The base unit of a field. Only the family matters once there are values.
String? canChangeUnit(String? from, String? to, {required bool hasValues, bool usedByFormula = false}) {
  if (from == to) return null;
  if (!hasValues && !usedByFormula) return null;
  final a = unitById(from)?.family, b = unitById(to)?.family;
  if (a != null && a == b) return null; // kg to lb: values are converted on show only
  if (a == null && b == null) return null; // custom text label
  return '${from ?? 'No unit'} and ${to ?? 'no unit'} measure different things. Add a new field.';
}

/// The unit shown for one field. Always display only, but never another family.
String? canChangeDisplayUnit(String? base, String? display) {
  if (display == null || display == base) return null;
  final a = unitById(base)?.family, b = unitById(display)?.family;
  if (a != null && a == b) return null;
  return '$base and $display measure different things. Add a new field.';
}

/// Removing an option archives it. Old entries still show it.
FieldConfig archiveOption(FieldConfig c, String optionId) => c.patch({
      'options': [
        for (final o in c.options)
          (o.id == optionId ? SelectOption(id: o.id, label: o.label, archived: true) : o).toJson(),
      ],
    });

FieldConfig restoreOption(FieldConfig c, String optionId) => c.patch({
      'options': [
        for (final o in c.options)
          (o.id == optionId ? SelectOption(id: o.id, label: o.label) : o).toJson(),
      ],
    });
