import '../model/entry.dart';
import '../model/enums.dart';
import '../model/field.dart';
import '../units/units.dart';

String _num(double v) {
  final s = v.abs() >= 1000 || v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(2);
  if (!s.contains('.')) return s;
  return s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
}

String _dur(double sec) {
  final m = (sec / 60).round();
  if (m % 60 == 0) return '${m ~/ 60} h';
  return m < 60 ? '$m min' : '${m ~/ 60} h ${m % 60} m';
}

/// Hard errors of one value (data-model.md §3). Null means valid. Limits are
/// kept in the base unit and the text shows them in the unit the user sees.
String? validateValue(Field f, EntryValue? v,
    {int photoCount = 0, UnitSystem system = UnitSystem.metric, DateTime? now}) {
  if (f.archivedAt != null || f.type == FieldType.calculated) return null;
  final c = f.config;
  final empty = f.type == FieldType.photo ? photoCount == 0 : (v == null || v.isEmpty);
  if (empty) return f.isRequired ? '${f.label} is required' : null;

  String shown(double base) {
    final u = shownUnit(f, system);
    return '${_num(toShown(f, base, system))}${u == null || u.isEmpty ? '' : ' $u'}';
  }

  switch (f.type) {
    case FieldType.number:
    case FieldType.slider:
    case FieldType.counter:
      final n = v!.num;
      if (n == null || n.isNaN || n.isInfinite) return 'Enter a number';
      if (c.min != null && n < c.min!) return 'Enter ${shown(c.min!)} or more';
      if (c.max != null && n > c.max!) return 'Enter ${shown(c.max!)} or less';
    case FieldType.text:
    case FieldType.longNote:
      final len = v!.text?.length ?? 0;
      if (c.maxLength != null && len > c.maxLength!) return 'Use ${c.maxLength} characters or fewer';
    case FieldType.photo:
      if (photoCount > c.maxPhotos) return 'Up to ${c.maxPhotos} photo${c.maxPhotos == 1 ? '' : 's'}';
    case FieldType.rating:
      final n = v!.num;
      if (n == null || n < 1 || n > c.stars) return 'Choose 1 to ${c.stars} stars';
    case FieldType.yesNo:
      final n = v!.num;
      if (n != 0 && n != 1) return 'Choose yes or no';
    case FieldType.duration:
      final n = v!.num;
      if (n == null || n < 0) return 'Enter a duration';
      if (c.max != null && n > c.max!) return 'Up to ${_dur(c.max!)}';
      if (c.min != null && n < c.min!) return 'At least ${_dur(c.min!)}';
    case FieldType.dateTime:
      final n = v!.num;
      if (n == null) return 'Pick a date';
      if (!c.allowFuture && n > (now ?? DateTime.now()).millisecondsSinceEpoch) {
        return 'Pick a date that is not in the future';
      }
    case FieldType.singleSelect:
      if (!c.options.any((o) => o.id == v!.text)) return 'Choose one of the options';
    case FieldType.multiSelect:
      final ids = {for (final o in c.options) o.id};
      if ((v!.list ?? const []).any((i) => !ids.contains(i))) return 'Choose from the options';
    case FieldType.checklist:
      if ((v!.list?.length ?? 0) > 100) return 'Up to 100 items';
    case FieldType.calculated:
      break;
  }
  return null;
}

/// The entry date. [allowFuture] is true for kinds that allow it (countdown, expiry dates are fields).
/// [dayTaken] is true when the tracker is one entry per day and another entry has this day.
String? validateEntryDay({
  required int day,
  required int today,
  bool allowFuture = false,
  bool oneEntryPerDay = false,
  bool dayTaken = false,
}) {
  if (!allowFuture && day > today) return 'Pick a date that is not in the future';
  if (oneEntryPerDay && dayTaken) return 'This day already has an entry. Edit it instead.';
  return null;
}

/// |new - old| / |old| > softWarnPct / 100. Skipped when old is 0 or missing,
/// or the field has no threshold.
bool softWarning(Field f, EntryValue? newValue, EntryValue? previousValue) {
  if (f.type != FieldType.number && f.type != FieldType.duration) return false;
  final pct = f.config.softWarnPct;
  final n = newValue?.num, o = previousValue?.num;
  if (pct == null || n == null || o == null || o == 0) return false;
  return (n - o).abs() / o.abs() > pct / 100;
}
