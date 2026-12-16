import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// The OS navigation-bar inset (gesture pill or 3-button bar), read from the
/// root view. A `Scaffold` body zeroes `padding.bottom`, the root view never
/// is, so sticky bars use this. Where a test overrides MediaQuery's view
/// padding, the larger of the two wins.
double systemNavBarInset(BuildContext context) {
  final view = View.of(context);
  final root = view.viewPadding.bottom / view.devicePixelRatio;
  final media = MediaQuery.maybeViewPaddingOf(context)?.bottom ?? 0;
  return math.max(root, media);
}

/// Above this inset the bar is a 3-button bar (gesture handles are 32 dp at
/// most) and the nav pill lifts to clear it.
const double _threeButtonAbove = 32;

/// How much higher the nav pill sits than its 22 dp rest, on a 3-button bar.
/// The pill then stands 8 dp above the bar.
double navBarLift(BuildContext context) {
  final inset = systemNavBarInset(context);
  return inset > _threeButtonAbove ? inset + 8 - 22 : 0;
}

/// Pill distance from the screen bottom: 22, or inset + 8 on a 3-button bar.
double navBarBottom(BuildContext context) => 22 + navBarLift(context);

/// Bottom padding every tab scroll view ends with: max(inset, 22) + 86 (108
/// with gestures), plus 8 on a 3-button bar where the pill is lifted.
double navBarBottomPadding(BuildContext context) {
  final inset = systemNavBarInset(context);
  return math.max(inset, 22) + 86 + (inset > _threeButtonAbove ? 8 : 0);
}
