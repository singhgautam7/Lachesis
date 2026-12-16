/// Calendar days as `yyyymmdd` ints. All day maths in the app goes through
/// here, so a DST change or a timezone move never loses a day.
int dayOf(DateTime d) => d.year * 10000 + d.month * 100 + d.day;

/// Local midnight of [day].
DateTime dateOfDay(int day) => DateTime(day ~/ 10000, day ~/ 100 % 100, day % 100);

DateTime _utc(int day) => DateTime.utc(day ~/ 10000, day ~/ 100 % 100, day % 100);

/// Whole calendar days from [a] to [b]. Negative when [b] is earlier.
int daysBetweenDays(int a, int b) => _utc(b).difference(_utc(a)).inDays;

int addDays(int day, int n) => dayOf(_utc(day).add(Duration(days: n)));

int daysBetween(DateTime a, DateTime b) => daysBetweenDays(dayOf(a.toLocal()), dayOf(b.toLocal()));

String isoOfDay(int day) =>
    '${(day ~/ 10000).toString().padLeft(4, '0')}-${(day ~/ 100 % 100).toString().padLeft(2, '0')}-${(day % 100).toString().padLeft(2, '0')}';

int? dayOfIso(String? iso) {
  final d = iso == null ? null : DateTime.tryParse(iso);
  return d == null ? null : dayOf(d);
}

/// Saturdays after [from] and before [to]. Two days of one weekend count once.
int weekendsBetween(int from, int to) {
  final first = addDays(from, (DateTime.saturday - dateOfDay(from).weekday - 1) % 7 + 1);
  return first >= to ? 0 : daysBetweenDays(first, addDays(to, -1)) ~/ 7 + 1;
}
