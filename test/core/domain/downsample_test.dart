import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/domain/downsample.dart';
import 'package:lachesis/core/domain/insights_math.dart';

void main() {
  test('keeps first, last and the spike, at most the threshold', () {
    final xs = [for (var i = 0; i < 1000; i++) i.toDouble()];
    final ys = [for (var i = 0; i < 1000; i++) i == 437 ? 500.0 : (i % 7).toDouble()];
    final idx = lttbIndexes(xs, ys, 100);
    expect(idx.length, 100);
    expect(idx.first, 0);
    expect(idx.last, 999);
    expect(idx, contains(437));
    expect([...idx]..sort(), idx);
  });

  test('small input is returned whole', () {
    expect(lttbIndexes([1, 2, 3], [1, 2, 3], 200), [0, 1, 2]);
    final pts = lttb([for (var i = 0; i < 500; i++) (x: i.toDouble(), y: (i * 7 % 13).toDouble())], 200);
    expect(pts.length, 200);
  });

  test('insight maths', () {
    expect(heatLevel(0, 10), 0);
    expect(heatLevel(1, 10), 1);
    expect(heatLevel(10, 10), 4);
    expect(pctChange(0, 5), isNull);
    expect(pctChange(80, 72), closeTo(-10, 1e-9));
    expect(consistency(2, 4), 0.5);
    expect(consistency(0, 0), 0);
  });
}
