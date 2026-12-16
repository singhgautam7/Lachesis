// Frame times in logcat: flutter build apk --profile -t tool/timing_main.dart, then adb logcat -s flutter
import 'dart:async';
import 'dart:ui';

import 'package:flutter/widgets.dart';
import 'package:lachesis/main.dart' as app;

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final frames = <FrameTiming>[];
  Timer? idle;
  WidgetsBinding.instance.addTimingsCallback((t) {
    frames.addAll(t);
    idle?.cancel();
    idle = Timer(const Duration(milliseconds: 700), () {
      String s(List<int> us) {
        us.sort();
        String ms(int i) => (us[i] / 1000).toStringAsFixed(1);
        return 'p50 ${ms(us.length ~/ 2)} p90 ${ms(us.length * 9 ~/ 10)} max ${ms(us.length - 1)} over8 ${us.where((u) => u > 8333).length} over16 ${us.where((u) => u > 16667).length}';
      }

      debugPrint('FRAMES ${frames.length} | build ${s([for (final f in frames) f.buildDuration.inMicroseconds])} | raster ${s([for (final f in frames) f.rasterDuration.inMicroseconds])}');
      frames.clear();
    });
  });
  app.main();
}
