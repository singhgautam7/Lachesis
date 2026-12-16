
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/motion/motion.dart';
import 'package:lachesis/core/theme/app_theme.dart';

/// The three themes by name.
final Map<String, ThemeData> kThemes = <String, ThemeData>{'light': AppTheme.light, 'dark': AppTheme.dark, 'pureBlack': AppTheme.pureBlack};

/// A 360 dp wide phone with a status bar and a gesture bar of [bottom] dp.
void phone(WidgetTester t, {double bottom = 24, double top = 24, double height = 740}) {
  t.view.devicePixelRatio = 1;
  t.view.physicalSize = Size(360, height);
  t.view.padding = FakeViewPadding(top: top, bottom: bottom);
  t.view.viewPadding = FakeViewPadding(top: top, bottom: bottom);
  addTearDown(t.view.reset);
}

Widget host(Widget child, {ThemeData? theme, double textScale = 1, bool disableAnimations = false}) {
  return ProviderScope(
    child: MaterialApp(
      theme: theme ?? AppTheme.light,
      debugShowCheckedModeBanner: false,
      builder: (BuildContext context, Widget? c) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale), disableAnimations: disableAnimations),
        child: MotionHost(child: c!),
      ),
      home: child,
    ),
  );
}

/// Loads the bundled Inter so text measures like the app (the test font is
/// a fixed-width box). Call in setUpAll.
Future<void> loadFonts() async {
  final FontLoader inter = FontLoader('Inter')..addFont(rootBundle.load('assets/fonts/InterVariable.ttf'));
  await inter.load();
}
