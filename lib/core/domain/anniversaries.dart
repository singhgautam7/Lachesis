import '../model/enums.dart';
import '../utils/day.dart';

class AnniversaryItem {
  const AnniversaryItem(this.day, this.kind, this.n, this.label);
  final int day;
  final Anniversary kind;

  /// Years, days or months, by [kind].
  final int n;

  /// "1,800 days", "5 years", "7 months".
  final String label;

  @override
  String toString() => '$label @ $day';
}

String groupThousands(int n) {
  final s = n.abs().toString();
  final b = StringBuffer(n < 0 ? '-' : '');
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return b.toString();
}

/// [start] plus [months] calendar months. A day past the end of the month
/// (29 Feb, 31st) moves back to the last day of that month.
int addMonths(int start, int months) {
  final y0 = start ~/ 10000, m0 = start ~/ 100 % 100 - 1, d = start % 100;
  final t = y0 * 12 + m0 + months;
  final y = t ~/ 12, m = t % 12 + 1;
  final last = DateTime(y, m + 1, 0).day;
  return y * 10000 + m * 100 + (d > last ? last : d);
}

AnniversaryItem _item(int start, Anniversary k, int n) => switch (k) {
      Anniversary.yearly =>
        AnniversaryItem(addMonths(start, 12 * n), k, n, n == 1 ? '1 year' : '$n years'),
      Anniversary.monthly =>
        AnniversaryItem(addMonths(start, n), k, n, n == 1 ? '1 month' : '$n months'),
      Anniversary.every100 =>
        AnniversaryItem(addDays(start, 100 * n), k, 100 * n, '${groupThousands(100 * n)} days'),
      Anniversary.every1000 =>
        AnniversaryItem(addDays(start, 1000 * n), k, 1000 * n, '${groupThousands(1000 * n)} days'),
    };

/// Every item of [kinds] up to day [upTo] (inclusive), sorted. The start is day 0.
/// A month that is a whole year is the yearly item when yearly is on, and a
/// multiple of 1,000 days is not repeated as a 100-day item when every1000 is on.
List<AnniversaryItem> _generate(int start, Set<Anniversary> kinds, int upTo) {
  final out = <AnniversaryItem>[];
  for (final k in kinds) {
    for (var n = 1; n < 100000; n++) {
      if (k == Anniversary.every100 && kinds.contains(Anniversary.every1000) && n % 10 == 0) continue;
      if (k == Anniversary.monthly && kinds.contains(Anniversary.yearly) && n % 12 == 0) continue;
      final it = _item(start, k, n);
      if (it.day > upTo) break;
      out.add(it);
    }
  }
  out.sort((a, b) => a.day != b.day ? a.day.compareTo(b.day) : a.kind.index.compareTo(b.kind.index));
  return out;
}

/// The next [count] items on or after [fromDay].
List<AnniversaryItem> nextAnniversaries(int startDay, Set<Anniversary> kinds, int fromDay,
    {int count = 3}) {
  if (kinds.isEmpty) return const [];
  // Look far enough ahead: the next item of any kind is within 1,000 days or 1 year.
  var horizon = addDays(fromDay, 800 * 4);
  var items = _generate(startDay, kinds, horizon).where((i) => i.day >= fromDay).toList();
  while (items.length < count && horizon < 99991231) {
    horizon = addDays(horizon, 4000);
    items = _generate(startDay, kinds, horizon).where((i) => i.day >= fromDay).toList();
  }
  return items.take(count).toList();
}

/// Items reached on or before [uptoDay], newest first.
List<AnniversaryItem> anniversaryHistory(int startDay, Set<Anniversary> kinds, int uptoDay) =>
    kinds.isEmpty
        ? const []
        : (_generate(startDay, kinds, uptoDay)..sort((a, b) => b.day.compareTo(a.day)));

/// The newest item reached, for the brass reveal. Null before the first one.
AnniversaryItem? latestReached(int startDay, Set<Anniversary> kinds, int today) {
  final h = anniversaryHistory(startDay, kinds, today);
  return h.isEmpty ? null : h.first;
}
