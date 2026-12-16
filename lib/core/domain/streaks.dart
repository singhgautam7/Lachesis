import '../model/enums.dart';
import '../utils/day.dart';

class StreakResult {
  const StreakResult(this.current, this.best);
  final int current;
  final int best;
}

/// Counter streak over days. [totals] maps `Entry.day` to the day's sum.
/// goal: total >= target. limit: total <= target, on days from [firstDay]
/// (the day the tracker existed). Today never breaks a streak before it is
/// over: it only adds to it once a goal is met. A limit day counts when it is over.
StreakResult counterStreak({
  required Map<int, int> totals,
  required int target,
  required TargetIs targetIs,
  required int today,
  required int firstDay,
}) {
  bool meets(int day) {
    final t = totals[day] ?? 0;
    return targetIs == TargetIs.goal ? t >= target : (day >= firstDay && t <= target);
  }

  if (today < firstDay) return const StreakResult(0, 0);
  var best = 0, run = 0;
  for (var d = firstDay; d < today; d = addDays(d, 1)) {
    run = meets(d) ? run + 1 : 0;
    if (run > best) best = run;
  }
  // `run` is the streak ending yesterday. Today adds only when a goal is met.
  var current = run;
  if (targetIs == TargetIs.goal && meets(today)) current = run + 1;
  if (current > best) best = current;
  return StreakResult(current, best);
}

int _weekStart(int day) {
  final wd = dateOfDay(day).weekday; // Monday = 1
  return addDays(day, -(wd - 1));
}

/// Weeks (Monday start) with at least one log in a row. An empty current week
/// does not break it until the week is over.
StreakResult weeklyLoggingStreak(Iterable<int> logDays, int today) {
  final weeks = <int>{for (final d in logDays) _weekStart(d)};
  if (weeks.isEmpty) return const StreakResult(0, 0);
  final sorted = weeks.toList()..sort();
  var best = 1, run = 1;
  for (var i = 1; i < sorted.length; i++) {
    run = daysBetweenDays(sorted[i - 1], sorted[i]) == 7 ? run + 1 : 1;
    if (run > best) best = run;
  }
  final thisWeek = _weekStart(today);
  var cur = 0;
  var w = weeks.contains(thisWeek) ? thisWeek : addDays(thisWeek, -7);
  while (weeks.contains(w)) {
    cur++;
    w = addDays(w, -7);
  }
  return StreakResult(cur, best > cur ? best : cur);
}

class AbstinenceStats {
  const AbstinenceStats(
      {required this.current, required this.best, required this.total, required this.slips, this.lastSlipDay});

  /// Days since the last slip (or the start).
  final int current;
  final int best;

  /// Days since the start.
  final int total;
  final int slips;
  final int? lastSlipDay;
}

AbstinenceStats abstinence({required int startDay, required Iterable<int> slipDays, required int today}) {
  final slips = slipDays.toSet().where((d) => d >= startDay && d <= today).toList()..sort();
  var best = 0, prev = startDay;
  for (final s in slips) {
    final g = daysBetweenDays(prev, s);
    if (g > best) best = g;
    prev = s;
  }
  final current = daysBetweenDays(prev, today);
  if (current > best) best = current;
  return AbstinenceStats(
    current: current,
    best: best,
    total: daysBetweenDays(startDay, today).clamp(0, 1 << 30),
    slips: slips.length,
    lastSlipDay: slips.isEmpty ? null : slips.last,
  );
}
