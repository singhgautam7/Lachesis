import '../utils/day.dart';

/// Moment log prediction (data-model.md §6). Pure.
class GapStats {
  const GapStats({
    required this.gaps,
    required this.median,
    required this.mean,
    required this.shortest,
    required this.longest,
    required this.lastDay,
    required this.nextDay,
  });

  /// Whole days between neighbouring distinct marks, oldest first, last 12 only.
  final List<int> gaps;
  final double median;
  final double mean;
  final int shortest;
  final int longest;
  final int lastDay;

  /// Last mark plus the median gap, rounded to a whole day.
  final int nextDay;
}

const int kPredictionGaps = 12;

/// Distinct days (same-day marks count once), ascending.
List<int> distinctDays(Iterable<int> days) => (days.toSet().toList()..sort());

List<int> gapsOf(Iterable<int> days) {
  final d = distinctDays(days);
  final gaps = [for (var i = 1; i < d.length; i++) daysBetweenDays(d[i - 1], d[i])];
  return gaps.length > kPredictionGaps ? gaps.sublist(gaps.length - kPredictionGaps) : gaps;
}

double medianOf(List<num> v) {
  if (v.isEmpty) return 0;
  final s = [...v]..sort();
  final m = s.length ~/ 2;
  return s.length.isOdd ? s[m].toDouble() : (s[m - 1] + s[m]) / 2;
}

/// Null with fewer than 3 distinct marks (2 gaps).
GapStats? predictNext(Iterable<int> markDays) {
  final d = distinctDays(markDays);
  if (d.length < 3) return null;
  final gaps = gapsOf(d);
  final med = medianOf(gaps);
  return GapStats(
    gaps: gaps,
    median: med,
    mean: gaps.reduce((a, b) => a + b) / gaps.length,
    shortest: gaps.reduce((a, b) => a < b ? a : b),
    longest: gaps.reduce((a, b) => a > b ? a : b),
    lastDay: d.last,
    nextDay: addDays(d.last, med.round()),
  );
}
