import '../model/enums.dart';
import '../utils/day.dart';
import '../utils/formatters.dart';

/// The soonest expiry item of an expiry tracker.
class ExpiryItem {
  const ExpiryItem({required this.entryId, required this.title, required this.day, required this.daysLeft});
  final int entryId;
  final String title;
  final int day;

  /// Negative when it has expired.
  final int daysLeft;
}

/// What a tracker card needs, by kind. Locked trackers give [locked] and nothing else.
class TrackerSummary {
  const TrackerSummary({
    required this.trackerId,
    required this.kind,
    this.locked = false,
    this.bigValue,
    this.unit,
    this.label,
    this.subText,
    this.count,
    this.target,
    this.targetIs,
    this.lastDay,
    this.spark = const [],
    this.predictedNextDay,
    this.nextExpiry,
    this.entryCount = 0,
    this.change,
    this.lastText,
    this.gap,
  });

  const TrackerSummary.locked(this.trackerId, this.kind)
      : locked = true,
        bigValue = null,
        unit = null,
        label = null,
        subText = null,
        count = null,
        target = null,
        targetIs = null,
        lastDay = null,
        spark = const [],
        predictedNextDay = null,
        nextExpiry = null,
        entryCount = 0,
        change = null,
        lastText = null,
        gap = null;

  final int trackerId;
  final TrackerKind kind;
  final bool locked;

  /// "72.4", "4" (counter today), "1,748" (days), "12" (days since).
  final String? bigValue;
  final String? unit;

  /// Name of the field the value comes from (log).
  final String? label;
  final String? subText;

  /// Counter: today's total and the daily target.
  final int? count, target;
  final TargetIs? targetIs;

  /// `Entry.day` of the newest mark.
  final int? lastDay;

  /// Up to 30 points, oldest first, in shown units.
  final List<double> spark;
  final int? predictedNextDay;
  final ExpiryItem? nextExpiry;
  final int entryCount;

  /// Log: "−3.1 since 21 Nov", "last 72.9 kg on 21 Nov".
  final String? change, lastText;

  /// Moment log: median gap in days.
  final int? gap;
}

enum DueKind { prediction, expiry, countdown, anniversary }

/// One line of Due soon, Coming up and the widgets.
class DueItem {
  const DueItem({
    required this.trackerId,
    required this.trackerName,
    required this.kind,
    required this.from,
    required this.day,
    required this.label,
    this.entryId,
  });
  final int trackerId;
  final String trackerName;
  final DueKind kind;

  /// Where the wait for [day] began: the last visit, the day the countdown was set.
  final int from;
  final int day;

  /// How much of the wait has passed, 4 to 100 so a new one still shows.
  double percent(int today) {
    final span = daysBetweenDays(from, day);
    return span <= 0 ? 100 : (daysBetweenDays(from, today) / span * 100).clamp(4, 100).toDouble();
  }

  /// The row text, [days] from today: "Passport expires · in 9 days". A label that is only the name is left out.
  String line(int days) {
    final span = formatDaysSpan(days);
    return label == trackerName ? span : '$label · $span';
  }

  /// "Next haircut", "Passport expires", "5 years".
  final String label;
  final int? entryId;
}

class DayMark {
  const DayMark(this.count, this.trackerIds);
  final int count;
  final List<int> trackerIds;
}

/// One month of the calendar. [lockedDays] have an entry of a locked tracker,
/// and nothing else about it.
class MonthData {
  const MonthData(this.marks, this.lockedDays);
  final Map<int, DayMark> marks;
  final Set<int> lockedDays;
}

enum InsightsRange {
  week(7),
  month(30),
  quarter(90),
  year(365);

  const InsightsRange(this.days);
  final int days;
}

class ConsistencyDay {
  const ConsistencyDay(this.day, this.logged, this.eligible);
  final int day, logged, eligible;
  double get value => eligible == 0 ? 0 : logged / eligible;
}

class BiggestChange {
  const BiggestChange({
    required this.trackerId,
    required this.trackerName,
    required this.label,
    required this.from,
    required this.to,
    required this.pct,
    this.unit,
    this.isDuration = false,
  });
  final int trackerId;
  final String trackerName, label;
  final double from, to, pct;
  final String? unit;
  final bool isDuration;
}

class StreakInfo {
  const StreakInfo({
    required this.trackerId,
    required this.trackerName,
    required this.kind,
    required this.current,
    required this.best,
    required this.unit,
  });
  final int trackerId;
  final String trackerName;
  final TrackerKind kind;
  final int current, best;

  /// "days" or "weeks".
  final String unit;
}

class Insights {
  const Insights({
    required this.consistency,
    required this.biggestChanges,
    required this.streaks,
    required this.upcoming,
    required this.entryCount,
    required this.activeDays,
  });
  final List<ConsistencyDay> consistency;
  final List<BiggestChange> biggestChanges;
  final List<StreakInfo> streaks;
  final List<DueItem> upcoming;
  final int entryCount, activeDays;
}
