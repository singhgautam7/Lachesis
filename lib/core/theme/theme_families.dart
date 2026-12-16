import 'package:flutter/material.dart';

import 'oklch.dart';

/// Kuber's theme families (they come from Mull) with Lachesis' own palette first. Saved by
/// [Enum.name], so the order can change but a name cannot.
enum ThemeFamily {
  lachesis('Lachesis', 'indigo and brass', 280, 1, 280, .52, .11, .04),
  mull('Mull', 'sea blue', 215, 1, 215, .52, .11, .04),
  vellum('Vellum', 'warm', 80, 1.3, 70, .58, .10, .04),
  foxglove('Foxglove', 'soft', 330, 1.05, 325, .55, .12, .04),
  slate('Slate', 'mono', 215, .4, 215, .42, .012, .006),
  clay('Clay', 'greige', 75, 2.2, 45, .50, .055, .02, 1.2),
  perch('Perch', 'violet', 265, 1, 265, .52, .11, .04),
  ember('Ember', 'amber', 55, 1.35, 45, .58, .11, .04),
  fern('Fern', 'cool green', 160, 1.15, 162, .54, .10, .04),
  tide('Tide', 'teal', 189, 1, 189, .50, .09, .04),
  blush('Blush', 'rose', 359, 1.05, 359, .55, .12, .04),
  iris('Iris', 'purple', 290, 1, 290, .55, .12, .04),
  citron('Citron', 'yellow green', 113, 1.2, 113, .55, .10, .04),
  neon('Neon', 'vivid green', 147, .8, 147, .60, .14, .05),
  saffron('Saffron', 'gold', 90, 1.25, 90, .60, .12, .05),
  sky('Sky', 'light blue', 238, 1, 238, .56, .11, .04),
  ruby('Ruby', 'red', 18, 1.15, 18, .50, .16, .05);

  const ThemeFamily(
    this.label,
    this.blurb,
    this.neutralHue,
    this.neutralChroma,
    this.hue,
    this.lightness,
    this.chroma,
    this.containerChroma, [
    this._darkNeutralChroma,
  ]);

  final String label, blurb;
  final double neutralHue, neutralChroma, hue, lightness, chroma, containerChroma;
  final double? _darkNeutralChroma;

  double get darkNeutralChroma => _darkNeutralChroma ?? neutralChroma;

  static ThemeFamily byName(String? n) => values.asNameMap()[n] ?? lachesis;
}

/// Everything the Theme page sets apart from light and dark. [seed] is the wallpaper colour, null
/// when the family is in charge.
typedef ThemeLook = ({ThemeFamily family, bool expressive, bool pureBlack, Color? seed});

const ThemeLook kDefaultLook = (family: ThemeFamily.lachesis, expressive: true, pureBlack: false, seed: null);

/// The scheme of [look]. [own] is Lachesis' hand-made scheme for this brightness: it is the
/// Lachesis family, and it lends every other family its error roles and the brass of the current
/// mark. A family that is itself close to brass marks with indigo instead.
ColorScheme schemeOf(ThemeLook look, ColorScheme own) {
  final bool dark = own.brightness == Brightness.dark;
  final double? seedHue = look.seed == null ? null : Oklch.hueOf(look.seed!);
  final ThemeFamily f = seedHue == null ? look.family : ThemeFamily.mull; // a seed lends Mull its hue, as in Kuber
  ColorScheme cs = seedHue == null && f == ThemeFamily.lachesis ? own : _family(f, own, dark: dark, seedHue: seedHue);
  if (!look.expressive) cs = _surfaces(cs, dark ? _greyDark : _greyLight, dark: dark);
  if (dark && look.pureBlack) {
    Color n(double l, double c) => _c(l, look.expressive ? c : 0, seedHue ?? f.neutralHue);
    cs = cs.copyWith(
      surface: n(0, 0),
      surfaceDim: n(0, 0),
      surfaceContainerLowest: n(0, 0),
      surfaceContainerLow: n(.145, .006),
      surfaceContainer: n(.18, .008),
      surfaceContainerHigh: n(.215, .010),
      surfaceContainerHighest: n(.25, .012),
      surfaceBright: n(.285, .012),
      outlineVariant: n(.33, .014),
    );
  }
  return cs;
}

/// 8-bit colour from OKLCh.
Color _c(double l, double c, double h) => Color(Oklch(l, c, h).toColor().toARGB32());

// Surface, lowest, low, container, high, highest, outlineVariant, outline, onSurfaceVariant,
// onSurface, inverseSurface, onInverseSurface.
List<Color> _greys(List<double> l) => <Color>[for (final double v in l) _c(v, 0, 0)];
final List<Color> _greyLight = _greys(<double>[1, 1, .982, .965, .935, .91, .885, .60, .48, .20, .22, .97]);
final List<Color> _greyDark = _greys(<double>[.205, .17, .23, .255, .30, .33, .36, .60, .74, .96, .93, .20]);

ColorScheme _surfaces(ColorScheme cs, List<Color> n, {required bool dark}) => cs.copyWith(
  surface: n[0],
  surfaceContainerLowest: n[1],
  surfaceContainerLow: n[2],
  surfaceContainer: n[3],
  surfaceContainerHigh: n[4],
  surfaceContainerHighest: n[5],
  outlineVariant: n[6],
  outline: n[7],
  onSurfaceVariant: n[8],
  onSurface: n[9],
  inverseSurface: n[10],
  onInverseSurface: n[11],
  surfaceDim: dark ? n[0] : n[4],
  surfaceBright: dark ? n[4] : n[0],
);

double _ratio(Color a, Color b) {
  final double x = a.computeLuminance() + .05, y = b.computeLuminance() + .05;
  return x > y ? x / y : y / x;
}

ColorScheme _family(ThemeFamily f, ColorScheme own, {required bool dark, double? seedHue}) {
  final double hue = seedHue ?? f.hue;
  final double nChroma = dark ? f.darkNeutralChroma : f.neutralChroma;
  Color n(double l, double c) => _c(l, c * nChroma, seedHue ?? f.neutralHue);
  Color p(double l, double c) => _c(l, c, hue);
  final double pc = dark ? f.chroma * .81 : f.chroma;

  // Light primary steps down until it reads on the deepest card and under white.
  double light = f.lightness;
  if (!dark) {
    bool fails(double l) => <Color>[n(.93, .017), _c(.935, 0, 0), own.onPrimary].any((Color w) => _ratio(p(l, pc), w) < 4.5);
    while (light > .3 && fails(light)) {
      light -= .005;
    }
  }
  final Color container = dark ? p(.33, pc * .55) : p(.92, f.containerChroma);
  final Color onContainer = dark ? p(.90, pc * .46) : p(.38, pc);
  final bool brassy = hue > 30 && hue < 120;
  return _surfaces(
    own.copyWith(
      primary: dark ? p(.74, pc) : p(light, pc),
      onPrimary: dark ? n(.14, .01) : own.onPrimary,
      primaryContainer: container,
      onPrimaryContainer: onContainer,
      inversePrimary: dark ? p(f.lightness, f.chroma) : p(.74, pc * .81),
      secondary: dark ? p(.85, pc * .69) : p(.45, pc),
      onSecondary: dark ? n(.14, .01) : own.onPrimary,
      secondaryContainer: container,
      onSecondaryContainer: onContainer,
      tertiary: brassy ? own.primary : null,
      onTertiary: brassy ? own.onPrimary : null,
      tertiaryContainer: brassy ? own.primaryContainer : null,
      onTertiaryContainer: brassy ? own.onPrimaryContainer : null,
      surfaceTint: dark ? p(.74, pc) : p(light, pc),
    ),
    dark
        ? <Color>[n(.205, .012), n(.17, .01), n(.23, .013), n(.255, .014), n(.30, .016), n(.33, .016), n(.36, .016), n(.60, .012), n(.74, .012), n(.96, .005), n(.93, .008), n(.20, .02)]
        : <Color>[n(.985, .008), n(1, 0), n(.97, .011), n(.955, .014), n(.93, .017), n(.90, .018), n(.875, .02), n(.60, .02), n(.48, .02), n(.20, .02), n(.22, .02), n(.97, .004)],
    dark: dark,
  );
}
