import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/theme/app_theme.dart';

void main() {
  test('text reads at 4.5 to 1 in every family, brightness and surface setting', () {
    final bad = <String>[];
    for (final f in ThemeFamily.values) {
      for (final seed in [null, if (f == ThemeFamily.mull) const Color(0xFF8E4585)]) {
        for (final b in Brightness.values) {
          for (final expressive in [true, false]) {
            for (final black in [false, if (b == Brightness.dark) true]) {
              final s = AppTheme.scheme((family: f, expressive: expressive, pureBlack: black, seed: seed), b);
              final pairs = {
                'onSurface on high': (s.onSurface, s.surfaceContainerHigh),
                'onSurfaceVariant on card': (s.onSurfaceVariant, s.surfaceContainer),
                'primary on card': (s.primary, s.surfaceContainer),
                'onPrimary': (s.onPrimary, s.primary),
                'onSecondaryContainer': (s.onSecondaryContainer, s.secondaryContainer),
                'onPrimaryContainer': (s.onPrimaryContainer, s.primaryContainer),
                'mark on card': (s.tertiary, s.surfaceContainer),
              };
              for (final e in pairs.entries) {
                final r = contrast(e.value.$1, e.value.$2);
                if (r < 4.5) bad.add('${f.name} ${b.name} expressive $expressive black $black ${e.key} ${r.toStringAsFixed(2)}');
              }
            }
          }
        }
      }
    }
    expect(bad, isEmpty);
  });

  test('the Lachesis family is the palette of the handoff', () {
    expect(AppTheme.light.colorScheme.primary, const Color(0xFF3A4196));
    expect(AppTheme.dark.colorScheme.surface, const Color(0xFF0E0E16));
    expect(ThemeFamily.byName('gone'), ThemeFamily.lachesis);
  });
}
