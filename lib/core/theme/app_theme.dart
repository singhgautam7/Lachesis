import 'package:flutter/material.dart';

import 'colors.dart';
import 'theme_families.dart';
import 'tokens.dart';
import 'typography.dart';

export 'colors.dart';
export 'theme_families.dart';
export 'tokens.dart';
export 'typography.dart';

/// Lachesis' own palette is the handoff's Indigo and brass, the other families come from
/// [schemeOf]. Themes are built when first asked for. No shadows.
abstract final class AppTheme {
  static final Map<(ThemeLook, Brightness), ThemeData> _built = <(ThemeLook, Brightness), ThemeData>{};

  static ThemeData of(ThemeLook look, Brightness b) => _built[(look, b)] ??= _build(
    scheme(look, b),
    b == Brightness.dark ? LachesisColors.darkSet : LachesisColors.light,
  );

  static ColorScheme scheme(ThemeLook look, Brightness b) => schemeOf(look, b == Brightness.dark ? _darkScheme : _lightScheme);

  static ThemeData get light => of(kDefaultLook, Brightness.light);
  static ThemeData get dark => of(kDefaultLook, Brightness.dark);
  static ThemeData get pureBlack =>
      of((family: ThemeFamily.lachesis, expressive: true, pureBlack: true, seed: null), Brightness.dark);

  static const ColorScheme _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF3A4196),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFE0E0FF),
    onPrimaryContainer: Color(0xFF0D1260),
    secondary: Color(0xFF5A5D72),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFE0E0FF),
    onSecondaryContainer: Color(0xFF2E3478),
    tertiary: Color(0xFF7A5A10),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFFFDEA6),
    onTertiaryContainer: Color(0xFF5C4200),
    error: Color(0xFFBA1A1A),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFFDAD6),
    onErrorContainer: Color(0xFF93000A),
    surface: Color(0xFFFBF8FD),
    onSurface: Color(0xFF1B1B21),
    onSurfaceVariant: Color(0xFF46464F),
    outline: Color(0xFF777680),
    outlineVariant: Color(0xFFC7C5D0),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF5F2F8),
    surfaceContainer: Color(0xFFEFEDF3),
    surfaceContainerHigh: Color(0xFFE9E7ED),
    surfaceContainerHighest: Color(0xFFE4E1E8),
    inverseSurface: Color(0xFF303036),
    onInverseSurface: Color(0xFFF2EFF4),
    inversePrimary: Color(0xFFBFC2FF),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    surfaceTint: Color(0xFF3A4196),
  );

  static const ColorScheme _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFFBFC2FF),
    onPrimary: Color(0xFF1F2678),
    primaryContainer: Color(0xFF393E7C),
    onPrimaryContainer: Color(0xFFE0E0FF),
    secondary: Color(0xFFC3C5DD),
    onSecondary: Color(0xFF2C2F42),
    secondaryContainer: Color(0xFF393E7C),
    onSecondaryContainer: Color(0xFFDFE0FF),
    tertiary: Color(0xFFE9C16C),
    onTertiary: Color(0xFF3F2E00),
    tertiaryContainer: Color(0xFF5C4200),
    onTertiaryContainer: Color(0xFFFFDEA6),
    error: Color(0xFFFFB4AB),
    onError: Color(0xFF690005),
    errorContainer: Color(0xFF93000A),
    onErrorContainer: Color(0xFFFFDAD6),
    surface: Color(0xFF0E0E16),
    onSurface: Color(0xFFE4E1E8),
    onSurfaceVariant: Color(0xFFC7C5D0),
    outline: Color(0xFF918F9A),
    outlineVariant: Color(0xFF46464F),
    surfaceContainerLowest: Color(0xFF09090F),
    surfaceContainerLow: Color(0xFF1B1B22),
    surfaceContainer: Color(0xFF1F1F26),
    surfaceContainerHigh: Color(0xFF2A2930),
    surfaceContainerHighest: Color(0xFF35343B),
    inverseSurface: Color(0xFFE4E1E8),
    onInverseSurface: Color(0xFF303036),
    inversePrimary: Color(0xFF3A4196),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    surfaceTint: Color(0xFFBFC2FF),
  );

  static ThemeData _build(ColorScheme cs, LachesisColors extra) {
    final TextTheme text = LachesisType.textTheme(cs.onSurface, cs.onSurfaceVariant);
    WidgetStateProperty<Color?> sw(Color on, Color off) => WidgetStateProperty.resolveWith(
      (Set<WidgetState> s) => s.contains(WidgetState.disabled) ? null : (s.contains(WidgetState.selected) ? on : off),
    );
    return ThemeData(
      useMaterial3: true,
      colorScheme: cs,
      brightness: cs.brightness,
      scaffoldBackgroundColor: cs.surface,
      canvasColor: cs.surface,
      textTheme: text,
      fontFamily: LachesisType.sans,
      splashFactory: InkSparkle.splashFactory,
      splashColor: cs.onSurface.withValues(alpha: 0.1),
      highlightColor: cs.onSurface.withValues(alpha: 0.1),
      extensions: <ThemeExtension<dynamic>>[
        extra.copyWith(chartArea: cs.primary.withValues(alpha: extra.dark ? 0.20 : 0.14)),
      ],
      // Depth is a 1 dp outline. No shadows, no tonal elevation.
      cardTheme: CardThemeData(
        elevation: 0,
        color: cs.surfaceContainer,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: LachesisShape.cardR,
          side: BorderSide(color: cs.outlineVariant),
        ),
      ),
      dividerTheme: DividerThemeData(color: cs.outlineVariant, thickness: 1, space: 1),
      appBarTheme: AppBarTheme(
        backgroundColor: cs.surface,
        surfaceTintColor: cs.surface.withValues(alpha: 0),
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.headlineSmall,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: cs.surfaceContainerLow,
        surfaceTintColor: cs.surface.withValues(alpha: 0),
        elevation: 0,
        shape: const RoundedRectangleBorder(borderRadius: LachesisShape.sheetR),
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: cs.primary,
        selectionColor: cs.primaryContainer,
        selectionHandleColor: cs.primary,
      ),
      // Android's own clock dial. am and pm would be brass, which is only for the current mark.
      timePickerTheme: TimePickerThemeData(
        dayPeriodColor: WidgetStateColor.resolveWith(
          (Set<WidgetState> s) => s.contains(WidgetState.selected) ? cs.secondaryContainer : cs.surfaceContainerHigh,
        ),
        dayPeriodTextColor: WidgetStateColor.resolveWith(
          (Set<WidgetState> s) => s.contains(WidgetState.selected) ? cs.onSecondaryContainer : cs.onSurfaceVariant,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(color: cs.primary),
      // L4: a check in the thumb when on, 2 dp outline when off.
      switchTheme: SwitchThemeData(
        thumbColor: sw(cs.onPrimary, cs.outline),
        trackColor: sw(cs.primary, cs.surfaceContainerHighest),
        trackOutlineColor: sw(cs.primary, cs.outline),
        thumbIcon: WidgetStateProperty.resolveWith(
          (Set<WidgetState> s) => s.contains(WidgetState.selected) ? Icon(Icons.check_rounded, size: 16, color: cs.primary) : null,
        ),
      ),
    );
  }
}
