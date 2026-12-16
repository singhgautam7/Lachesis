import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

/// Draws icon 4a "Tape, round case" (HANDOFF.md, `icon/src/*.svg`) as PNGs: the legacy launcher
/// icons for Android before 8 and the Play Store 512. The adaptive icon, splash and notification
/// glyph are vector drawables in `android/app/src/main/res/drawable`.
///
///     flutter test tool/generate_icons_test.dart
void main() {
  const ground = ui.Color(0xFFE0E0FF);
  const ink = ui.Color(0xFF262C78);

  /// The mark on a 108 dp canvas, drawn like the SVG: strokes, then the cut ticks and gap in the ground colour.
  void mark(ui.Canvas c) {
    final stroke = ui.Paint()
      ..color = ink
      ..style = ui.PaintingStyle.stroke
      ..strokeWidth = 8.5
      ..strokeCap = ui.StrokeCap.round
      ..strokeJoin = ui.StrokeJoin.round;
    final fill = ui.Paint()..color = ink;
    final cut = ui.Paint()
      ..color = ground
      ..style = ui.PaintingStyle.stroke;
    c.drawCircle(const ui.Offset(40, 50), 14, stroke);
    c.drawCircle(const ui.Offset(40, 50), 4.5, fill);
    c.drawLine(const ui.Offset(40, 64), const ui.Offset(73, 64), stroke);
    cut.strokeWidth = 2.6;
    for (final x in <double>[50, 58, 66]) {
      c.drawLine(ui.Offset(x, 59.75), ui.Offset(x, 63.2), cut);
    }
    cut.strokeWidth = 2.5;
    c.drawLine(const ui.Offset(74, 54), const ui.Offset(74, 73), cut);
    c.drawLine(const ui.Offset(78, 57), const ui.Offset(78, 70), stroke);
  }

  /// The 72 dp window (18..90) of the 108 canvas, scaled to [size] px; [circle] clips it round.
  Future<Uint8List> render(int size, {required bool circle}) async {
    final rec = ui.PictureRecorder();
    final c = ui.Canvas(rec);
    final k = size / 72;
    if (circle) c.clipPath(ui.Path()..addOval(ui.Rect.fromLTWH(0, 0, size.toDouble(), size.toDouble())));
    c.scale(k);
    c.translate(-18, -18);
    c.drawRect(const ui.Rect.fromLTWH(0, 0, 108, 108), ui.Paint()..color = ground);
    mark(c);
    final image = await rec.endRecording().toImage(size, size);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return bytes!.buffer.asUint8List();
  }

  void write(String path, Uint8List bytes) {
    final f = File(path);
    f.parent.createSync(recursive: true);
    f.writeAsBytesSync(bytes);
  }

  testWidgets('draws the launcher PNGs and the Play Store icon', (tester) async {
    const res = 'android/app/src/main/res';
    const densities = <String, int>{'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192};
    await tester.runAsync(() async {
      for (final e in densities.entries) {
        write('$res/mipmap-${e.key}/ic_launcher.png', await render(e.value, circle: true));
      }
      write('specs/store/play_store_512.png', await render(512, circle: false));
    });
  });
}
