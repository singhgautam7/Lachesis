import 'package:intl/intl.dart';

import '../domain/anniversaries.dart' show groupThousands;

import '../model/config.dart';
import '../model/enums.dart';
import '../model/entry.dart';
import '../model/field.dart';
import '../units/units.dart';
import 'day.dart';

final _dateFormats = <String, DateFormat>{};
DateFormat _df(String p) => _dateFormats[p] ??= DateFormat(p);

const _empty = '–';

/// Thousands separators and the real minus sign. Without [decimals] it shows
/// up to 3, trimming trailing zeros. Not finite gives "–".
String formatNumber(double v, {int? decimals, bool signed = false}) {
  if (!v.isFinite) return _empty;
  var s = v.abs().toStringAsFixed((decimals ?? 3).clamp(0, 10));
  if (decimals == null && s.contains('.')) s = s.replaceFirst(RegExp(r'\.?0+$'), '');
  if (!s.contains('e')) {
    final dot = s.indexOf('.');
    final whole = dot < 0 ? s : s.substring(0, dot);
    final buf = StringBuffer();
    for (var i = 0; i < whole.length; i++) {
      if (i > 0 && (whole.length - i) % 3 == 0) buf.write(',');
      buf.write(whole[i]);
    }
    s = buf.toString() + (dot < 0 ? '' : s.substring(dot));
  }
  final zero = !s.contains(RegExp(r'[1-9]'));
  return zero ? s : (v < 0 ? '−$s' : (signed ? '+$s' : s));
}

/// "7 h 10 m", "10 m", "45 s". Minutes are rounded once past a minute.
/// A difference between two shown values of [f]: "+0.4", "−50 m". The unit of a number is left to the caller.
String formatDelta(Field f, double d) => f.type == FieldType.duration
    ? (d > 0 ? '+${formatDuration(d)}' : formatDuration(d))
    : formatNumber(d, decimals: f.config.decimals, signed: true);

String formatDuration(num seconds) {
  if (!seconds.isFinite) return _empty;
  final neg = seconds < 0;
  final sec = seconds.abs().round();
  final String body;
  if (sec < 60) {
    body = '$sec s';
  } else {
    final min = (sec / 60).round(), h = min ~/ 60, m = min % 60;
    body = h == 0 ? '$m m' : (m == 0 ? '$h h' : '$h h $m m');
  }
  return neg ? '−$body' : body;
}

String _unitSuffix(String? u) => u == null || u.isEmpty ? '' : ' $u';

String formatFieldValue(Field f, EntryValue? v, UnitSystem s) {
  if (v == null || v.isEmpty) return _empty;
  final c = f.config;
  switch (f.type) {
    case FieldType.number || FieldType.slider || FieldType.counter:
      final x = v.num;
      return x == null ? _empty : formatNumber(toShown(f, x, s), decimals: c.decimals) + _unitSuffix(shownUnit(f, s));
    case FieldType.calculated:
      final x = v.num;
      return x == null ? _empty : formatNumber(x, decimals: c.decimals, signed: c.signed) + _unitSuffix(f.unit);
    case FieldType.text:
      final t = v.text ?? '';
      return c.masked ? '${t.length > 4 ? t.substring(0, 4) : t}•••••' : t;
    case FieldType.longNote:
      return v.text ?? _empty;
    case FieldType.photo:
      final n = v.list?.length ?? 1;
      return n == 1 ? '1 photo' : '$n photos';
    case FieldType.yesNo:
      return v.num == null ? _empty : (v.num != 0 ? 'Yes' : 'No');
    case FieldType.rating:
      return v.num == null ? _empty : '${v.num!.round()}/${c.stars}';
    case FieldType.singleSelect:
      return _optionLabel(c.options, v.text) ?? _empty;
    case FieldType.multiSelect:
      final l = [for (final id in v.list ?? const <String>[]) ?_optionLabel(c.options, id)];
      return l.isEmpty ? _empty : l.join(', ');
    case FieldType.duration:
      return v.num == null ? _empty : formatDuration(v.num!);
    case FieldType.dateTime:
      final x = v.num;
      if (x == null || !x.isFinite || x.abs() > 8.64e15) return _empty;
      final d = DateTime.fromMillisecondsSinceEpoch(x.round());
      return c.withTime ? '${formatDay(dayOf(d))}, ${formatTime(d)}' : formatDay(dayOf(d));
    case FieldType.checklist:
      final l = v.list ?? const <String>[];
      final done = l.where((e) => e.endsWith('|1')).length;
      return '$done of ${l.length}';
  }
}

String? _optionLabel(List<SelectOption> o, String? id) {
  for (final x in o) {
    if (x.id == id) return x.label;
  }
  return null;
}

/// "28 Nov 2026", or with [weekday] and no [year] "Sat 28 Nov".
String formatDay(int day, {bool weekday = false, bool year = true}) =>
    _df('${weekday ? 'EEE ' : ''}d MMM${year ? ' y' : ''}').format(dateOfDay(day));

/// Today, Yesterday, else the date (year only when it is not this year).
String relativeDay(int day, int today) {
  final d = daysBetweenDays(day, today);
  if (d == 0) return 'Today';
  if (d == 1) return 'Yesterday';
  return formatDay(day, year: day ~/ 10000 != today ~/ 10000);
}

/// "7:40 am"
String formatTime(DateTime t) => _df('h:mm a').format(t).toLowerCase();

String greetingFor(DateTime t) => t.hour < 12 ? 'Morning' : (t.hour < 17 ? 'Afternoon' : 'Evening');

/// Days from today as expiry lists show it: "in 106 days", "6 months",
/// "2.4 years". Negative is the past: "3 days ago". Up to 120 days is counted
/// in days, up to a year in months, then years with one decimal.
String formatDaysSpan(int days) {
  if (days == 0) return 'today';
  if (days == 1) return 'tomorrow';
  if (days == -1) return 'yesterday';
  final a = days.abs();
  final String body;
  if (a <= 120) {
    body = '$a days';
  } else if (a < 365) {
    final m = (a / 30.4375).round();
    body = '$m month${m == 1 ? '' : 's'}';
  } else {
    final y = (a / 365.25 * 10).round() / 10;
    body = '${y == y.roundToDouble() ? y.round().toString() : y.toStringAsFixed(1)} ${y == 1 ? 'year' : 'years'}';
  }
  if (days < 0) return '$body ago';
  return a <= 120 ? 'in $body' : body;
}

/// "1,210 entries", "1 photo".
String countText(int n, String one, [String? many]) => '${groupThousands(n)} ${n == 1 ? one : (many ?? '${one}s')}';
