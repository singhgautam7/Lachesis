import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/domain/streaks.dart';
import 'package:lachesis/core/model/enums.dart';
import 'package:lachesis/core/utils/day.dart';

void main() {
  const today = 20261128;
  int d(int off) => addDays(today, off);

  group('counter goal', () {
    test('counts met days, today adds only once met', () {
      final totals = {d(-3): 8, d(-2): 9, d(-1): 8};
      final notYet = counterStreak(totals: totals, target: 8, targetIs: TargetIs.goal, today: today, firstDay: d(-10));
      expect(notYet.current, 3, reason: 'today is not over, so it cannot break the streak');
      final met = counterStreak(totals: {...totals, today: 8}, target: 8, targetIs: TargetIs.goal, today: today, firstDay: d(-10));
      expect(met.current, 4);
    });

    test('a missed day resets, best keeps the old run', () {
      final totals = {d(-9): 8, d(-8): 8, d(-7): 8, d(-6): 8, d(-4): 8, d(-3): 8};
      final r = counterStreak(totals: totals, target: 8, targetIs: TargetIs.goal, today: today, firstDay: d(-10));
      expect(r.current, 0);
      expect(r.best, 4);
    });
  });

  group('counter limit', () {
    test('empty days under the limit count once the tracker existed', () {
      final r = counterStreak(totals: {d(-2): 7, d(-1): 3}, target: 6, targetIs: TargetIs.limit, today: today, firstDay: d(-5));
      expect(r.current, 1);
      expect(r.best, 3, reason: 'days -5, -4, -3 are empty and under the limit, then -2 breaks it');
    });

    test('today over the limit does not break it, and today under it is not counted yet', () {
      final r = counterStreak(totals: {today: 9}, target: 6, targetIs: TargetIs.limit, today: today, firstDay: d(-3));
      expect(r.current, 3);
    });

    test('days before the tracker existed are not counted', () {
      final r = counterStreak(totals: {}, target: 6, targetIs: TargetIs.limit, today: today, firstDay: d(-1));
      expect(r.current, 1);
    });
  });

  test('weekly logging streak', () {
    // 2026-11-28 is a Saturday. Weeks start on Monday.
    final days = [d(-1), d(-8), d(-15), d(-30)];
    final r = weeklyLoggingStreak(days, today);
    expect(r.current, 3);
    expect(r.best, 3);
    expect(weeklyLoggingStreak([], today).current, 0);
    // an empty current week does not break it
    expect(weeklyLoggingStreak([d(-8), d(-15)], d(0)).current >= 2, isTrue);
    expect(weeklyLoggingStreak([d(-30)], today).current, 0);
  });

  group('abstinence', () {
    test('no slips counts from the start day', () {
      final s = abstinence(startDay: d(-58), slipDays: [], today: today);
      expect(s.current, 58);
      expect(s.best, 58);
      expect(s.total, 58);
      expect(s.slips, 0);
      expect(s.lastSlipDay, isNull);
    });

    test('slips reset the current streak, best and total are kept', () {
      final s = abstinence(startDay: d(-58), slipDays: [d(-41), d(-12), d(-12)], today: today);
      expect(s.slips, 2, reason: 'same-day slips count once');
      expect(s.current, 12);
      expect(s.best, 29, reason: '-41 to -12');
      expect(s.total, 58);
      expect(s.lastSlipDay, d(-12));
    });

    test('a slip today makes the streak 0', () {
      expect(abstinence(startDay: d(-5), slipDays: [today], today: today).current, 0);
    });
  });
}
