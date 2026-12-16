import 'package:flutter/material.dart';

/// Inter (one variable file, wght axis) and JetBrains Mono for formulas.
/// Sizes and line heights are the F() values in the design kit. Every style
/// carries tabular figures.
abstract final class LachesisType {
  static const String sans = 'Inter';
  static const String monoFamily = 'JetBrainsMono';

  static const List<FontFeature> _tab = <FontFeature>[FontFeature.tabularFigures()];

  static TextStyle _s(double size, double line, int w, {double ls = 0}) => TextStyle(
    fontFamily: sans,
    fontSize: size,
    height: line / size,
    fontWeight: FontWeight.values[w ~/ 100 - 1],
    fontVariations: <FontVariation>[FontVariation('wght', w.toDouble())],
    letterSpacing: ls,
    fontFeatures: _tab,
  );

  /// Home greeting, 28/36 bold.
  static final TextStyle pageTitle = _s(28, 36, 700, ls: -0.25);

  /// Header title, sheet title, 22/28 semibold.
  static final TextStyle headerTitle = _s(22, 28, 600, ls: -0.2);

  /// Row and button title, 16/24 semibold.
  static final TextStyle title = _s(16, 24, 600, ls: 0.1);

  /// Card title, 14/20 semibold.
  static final TextStyle titleSmall = _s(14, 20, 600);

  /// Field value, body, 16/24.
  static final TextStyle body = _s(16, 24, 400);

  /// Row subtitle, 14/20.
  static final TextStyle bodySmall = _s(14, 20, 400);

  /// Field error and help, 13/18.
  static final TextStyle caption = _s(13, 18, 400);

  /// Pin subtitle, 12/16.
  static final TextStyle small = _s(12, 16, 400);

  /// Section label, 12/16 semibold, tracked. Callers upper-case the text.
  static final TextStyle label = _s(12, 16, 600, ls: 0.8);

  /// Menu item, 15/20 medium.
  static final TextStyle menu = _s(15, 20, 500);

  /// Tile and card number, 24/32 bold.
  static final TextStyle number = _s(24, 32, 700, ls: -0.25);

  /// Button label: 16 at 56 dp, 14 below.
  static TextStyle button(double height) => _s(height > 48 ? 16 : 14, 20, 600, ls: 0.1);

  /// BigNumber hero, 56 to 72 sp bold.
  static TextStyle hero(double size) => _s(size, size * 1.1, 700, ls: -size * 0.02);

  /// JetBrains Mono, formulas only.
  static TextStyle mono({double size = 15, int w = 400}) =>
      TextStyle(fontFamily: monoFamily, fontSize: size, height: 1.5, fontWeight: FontWeight.values[w ~/ 100 - 1], fontFeatures: _tab);

  static TextTheme textTheme(Color on, Color onVariant) => TextTheme(
    displayLarge: hero(72).copyWith(color: on),
    displayMedium: hero(56).copyWith(color: on),
    displaySmall: pageTitle.copyWith(color: on),
    headlineLarge: pageTitle.copyWith(color: on),
    headlineMedium: headerTitle.copyWith(color: on),
    headlineSmall: headerTitle.copyWith(color: on),
    titleLarge: headerTitle.copyWith(color: on),
    titleMedium: title.copyWith(color: on),
    titleSmall: titleSmall.copyWith(color: on),
    bodyLarge: body.copyWith(color: on),
    bodyMedium: bodySmall.copyWith(color: on),
    bodySmall: small.copyWith(color: onVariant),
    labelLarge: button(48).copyWith(color: on),
    labelMedium: label.copyWith(color: onVariant),
    labelSmall: small.copyWith(color: onVariant),
  );
}
