import 'package:flutter/material.dart';

import '../../core/theme/colors.dart';

/// The app's mark: a thread with knots, the last one brass. Drawn, so no asset is needed.
class AppMark extends StatelessWidget {
  const AppMark({this.size = 48, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _MarkPainter(c.primaryContainer, c.onPrimaryContainer, c.tertiary)),
    );
  }
}

class _MarkPainter extends CustomPainter {
  const _MarkPainter(this.bg, this.thread, this.brass);

  final Color bg, thread, brass;

  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawRRect(RRect.fromRectAndRadius(Offset.zero & s, Radius.circular(s.width * 0.29)), Paint()..color = bg);
    final y = s.height / 2;
    final p = Paint()
      ..color = thread
      ..strokeWidth = s.width * 0.05
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(s.width * 0.18, y), Offset(s.width * 0.82, y), p);
    for (final f in const [0.28, 0.46, 0.64]) {
      canvas.drawCircle(Offset(s.width * f, y), s.width * 0.065, Paint()..color = thread);
    }
    canvas.drawCircle(Offset(s.width * 0.8, y), s.width * 0.1, Paint()..color = brass);
  }

  @override
  bool shouldRepaint(_MarkPainter o) => o.bg != bg || o.thread != thread || o.brass != brass;
}
