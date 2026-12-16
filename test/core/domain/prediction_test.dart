import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/domain/prediction.dart';
import 'package:lachesis/core/utils/day.dart';

void main() {
  int d(int off) => addDays(20260101, off);

  test('needs 3 marks', () {
    expect(predictNext([d(0), d(30)]), isNull);
    expect(predictNext([d(0), d(0), d(30)]), isNull, reason: 'same-day marks count once');
    expect(predictNext([d(0), d(30), d(60)]), isNotNull);
  });

  test('median ignores one very late visit, mean does not', () {
    final marks = [for (final o in [0, 28, 56, 84, 112, 200]) d(o)]; // gaps 28 x4, 88
    final s = predictNext(marks)!;
    expect(s.median, 28);
    expect(s.mean, closeTo((28 * 4 + 88) / 5, 1e-9));
    expect(s.shortest, 28);
    expect(s.nextDay, d(228));
  });

  test('an early visit does not move the median either', () {
    final s = predictNext([for (final o in [0, 30, 60, 62, 92, 122]) d(o)])!;
    expect(s.median, 30);
  });

  test('same-day marks count once and order does not matter', () {
    final s = predictNext([d(60), d(0), d(30), d(30), d(60)])!;
    expect(s.gaps, [30, 30]);
    expect(s.lastDay, d(60));
    expect(s.nextDay, d(90));
  });

  test('only the last 12 gaps are used', () {
    final days = <int>[d(0)];
    for (var i = 0; i < 8; i++) {
      days.add(addDays(days.last, 100));
    }
    for (var i = 0; i < 12; i++) {
      days.add(addDays(days.last, 10));
    }
    final s = predictNext(days)!;
    expect(s.gaps.length, 12);
    expect(s.median, 10);
  });

  test('even count gives the middle pair average, next day is rounded', () {
    final s = predictNext([d(0), d(10), d(21)])!; // gaps 10, 11
    expect(s.median, 10.5);
    expect(s.nextDay, d(21 + 11));
  });

  test('crosses a DST month without losing a day', () {
    final s = predictNext([20260301, 20260401, 20260501])!;
    expect(s.gaps, [31, 30]);
  });
}
