import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/domain/anniversaries.dart';
import 'package:lachesis/core/model/enums.dart';
import 'package:lachesis/core/utils/day.dart';

void main() {
  const all = {Anniversary.yearly, Anniversary.every100, Anniversary.every1000};

  test('start date is day 0, 1,800 days label', () {
    final start = 20220214;
    final h = anniversaryHistory(start, {Anniversary.every100}, addDays(start, 1800));
    expect(h.first.label, '1,800 days');
    expect(h.first.day, addDays(start, 1800));
    expect(h.last.label, '100 days');
    expect(h.length, 18);
  });

  test('yearly labels', () {
    final n = nextAnniversaries(20220214, {Anniversary.yearly}, 20261128, count: 2);
    expect(n.map((e) => e.label), ['5 years', '6 years']);
    expect(n.first.day, 20270214);
    expect(nextAnniversaries(20220214, {Anniversary.yearly}, 20230214, count: 1).single.label, '1 year');
  });

  test('29 February is shown on 28 February in other years', () {
    final y = anniversaryHistory(20200229, {Anniversary.yearly}, 20250301);
    expect(y.map((e) => e.day), [20250228, 20240229, 20230228, 20220228, 20210228]);
  });

  test('next N mixes kinds in date order and includes today', () {
    final start = 20220214;
    final today = addDays(start, 1700);
    final n = nextAnniversaries(start, all, today, count: 3);
    expect(n.length, 3);
    expect(n.first.label, '1,700 days');
    final days = n.map((e) => e.day).toList();
    expect([...days]..sort(), days);
    expect(nextAnniversaries(start, all, addDays(start, 1800), count: 1).first.day, addDays(start, 1800));
  });

  test('1,000 days is not listed twice', () {
    final h = anniversaryHistory(20220101, all, addDays(20220101, 1000));
    expect(h.where((e) => e.day == addDays(20220101, 1000)).length, 1);
    expect(h.where((e) => e.day == addDays(20220101, 1000)).single.label, '1,000 days');
  });

  test('latest reached for the reveal', () {
    final start = 20220214;
    expect(latestReached(start, all, start), isNull);
    expect(latestReached(start, {Anniversary.every100}, addDays(start, 250))!.label, '200 days');
    expect(latestReached(start, {}, 20261128), isNull);
  });

  test('monthly clamps to the end of the month and skips whole years when yearly is on', () {
    final m = anniversaryHistory(20240131, {Anniversary.monthly}, 20240501);
    expect(m.map((e) => e.day), [20240430, 20240331, 20240229]);
    final both = anniversaryHistory(20240131, {Anniversary.monthly, Anniversary.yearly}, 20250131);
    expect(both.where((e) => e.kind == Anniversary.monthly && e.n == 12), isEmpty);
  });
}
