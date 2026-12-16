import 'package:flutter/material.dart';

/// Roles Material does not have: warning, formula alias colours, chart area,
/// tracker tile pairs. Read with `context.colors`.
@immutable
class LachesisColors extends ThemeExtension<LachesisColors> {
  const LachesisColors({
    required this.warning,
    required this.warningContainer,
    required this.onWarningContainer,
    required this.aliasColors,
    required this.chartArea,
    required this.tiles,
    required this.dark,
  });

  final Color warning;
  final Color warningContainer;
  final Color onWarningContainer;

  /// Alias a, b, c, d.
  final List<Color> aliasColors;

  /// Chart area fill: primary at 14 % light, 20 % dark.
  final Color chartArea;

  /// Tile name to (container, glyph).
  final Map<String, (Color, Color)> tiles;
  final bool dark;

  /// Tracker colour names, in picker order.
  static const List<String> tileNames = <String>['red', 'orange', 'amber', 'green', 'teal', 'blue', 'purple', 'pink'];

  /// (container, glyph) for a tracker colour name. Unknown names get blue.
  (Color, Color) tile(String colorName) => tiles[colorName] ?? tiles['blue']!;

  /// Alias chip fill: the colour at 14 % light, 20 % dark.
  Color aliasFill(int i) => aliasColors[i % aliasColors.length].withValues(alpha: dark ? 0.20 : 0.14);

  static const LachesisColors light = LachesisColors(
    warning: Color(0xFF825500),
    warningContainer: Color(0xFFFFDDB2),
    onWarningContainer: Color(0xFF624000),
    aliasColors: <Color>[Color(0xFFB0590E), Color(0xFF00796B), Color(0xFFB03A6F), Color(0xFF0B6FA4)],
    chartArea: Color(0x243A4196),
    dark: false,
    tiles: <String, (Color, Color)>{
      'red': (Color(0xFFFFE2DF), Color(0xFFB91A24)),
      'orange': (Color(0xFFFFE2D5), Color(0xFF9D4300)),
      'green': (Color(0xFFD4F0D2), Color(0xFF006E2F)),
      'blue': (Color(0xFFD8E2FF), Color(0xFF0058BE)),
      'purple': (Color(0xFFEBDDFF), Color(0xFF6B38D4)),
      'teal': (Color(0xFFCCF0EC), Color(0xFF006A62)),
      'pink': (Color(0xFFFFD8EC), Color(0xFF9C2A72)),
      'amber': (Color(0xFFFFDDB2), Color(0xFF825500)),
    },
  );

  static const LachesisColors darkSet = LachesisColors(
    warning: Color(0xFFFFB94E),
    warningContainer: Color(0xFF624000),
    onWarningContainer: Color(0xFFFFDDB2),
    aliasColors: <Color>[Color(0xFFFFB77A), Color(0xFF5ED9C4), Color(0xFFFF9BC8), Color(0xFF7CCBF5)],
    chartArea: Color(0x33BFC2FF),
    dark: true,
    tiles: <String, (Color, Color)>{
      'red': (Color(0xFF73302B), Color(0xFFFFB4AB)),
      'orange': (Color(0xFF6E3A10), Color(0xFFFFB787)),
      'green': (Color(0xFF1F4D22), Color(0xFF91D888)),
      'blue': (Color(0xFF00439B), Color(0xFFADC6FF)),
      'purple': (Color(0xFF4F2C9E), Color(0xFFD0BCFF)),
      'teal': (Color(0xFF00504A), Color(0xFF6FD8CC)),
      'pink': (Color(0xFF702054), Color(0xFFFFADD8)),
      'amber': (Color(0xFF624000), Color(0xFFFFB94E)),
    },
  );

  @override
  LachesisColors copyWith({Color? warning, Color? warningContainer, Color? onWarningContainer, Color? chartArea}) => LachesisColors(
    warning: warning ?? this.warning,
    warningContainer: warningContainer ?? this.warningContainer,
    onWarningContainer: onWarningContainer ?? this.onWarningContainer,
    aliasColors: aliasColors,
    chartArea: chartArea ?? this.chartArea,
    tiles: tiles,
    dark: dark,
  );

  @override
  LachesisColors lerp(ThemeExtension<LachesisColors>? other, double t) => t < 0.5 || other is! LachesisColors ? this : other;
}

extension LachesisThemeContext on BuildContext {
  LachesisColors get colors => Theme.of(this).extension<LachesisColors>()!;
  ColorScheme get scheme => Theme.of(this).colorScheme;
}

/// WCAG contrast ratio of two opaque colours, 1 to 21.
double contrast(Color a, Color b) {
  final double x = a.computeLuminance() + 0.05, y = b.computeLuminance() + 0.05;
  return x > y ? x / y : y / x;
}

/// Fill and text of a calendar day with [level] 0 to 4 trackers. The steps skip the mid-tone where
/// neither light nor dark text reaches 4.5 to 1.
(Color, Color) dayShade(ColorScheme s, int level) {
  final Color bg = Color.alphaBlend(s.primary.withValues(alpha: const <double>[0, 0.12, 0.24, 0.36, 0.6][level]), s.surfaceContainer);
  return (bg, contrast(s.onSurface, bg) >= contrast(s.surface, bg) ? s.onSurface : s.surface);
}
