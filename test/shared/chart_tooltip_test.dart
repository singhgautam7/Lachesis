import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/shared/widgets/chart_tooltip.dart';

void main() {
  const tip = Size(100, 50);
  TooltipPlacement place(double x, {double y = 100, double gx = 16, double gy = 300, double vp = 80}) =>
      placeTooltip(anchor: Offset(x, y), tip: tip, chartGlobal: Offset(gx, gy), chartHeight: 120, screenWidth: 360, viewportTop: vp);

  test('centred above the point with a 12 dp gap', () {
    final p = place(150);
    expect(p.left, 100);
    expect(p.top, 100 - 12 - 50);
    expect(p.flipped, isFalse);
    expect(p.pointerX, 50);
  });

  test('clamped 8 dp from both edges, the pointer stays on the point', () {
    final l = place(2);
    expect(l.left, 8 - 16);
    expect(l.pointerX, 18);
    final r = place(330);
    expect(r.left, 360 - 8 - 16 - 100);
    expect(r.pointerX, 82);
  });

  test('flips below the chart when there is no room above', () {
    final p = place(150, y: 10, gy: 100);
    expect(p.flipped, isTrue);
    expect(p.top, 128);
  });
}
