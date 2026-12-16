import 'package:flutter/material.dart';

import '../motion/motion_level.dart';
import '../motion/spring_curve.dart';

/// Spacing, from Kuber (`KuberSpace`).
abstract final class LachesisSpace {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;

  /// Horizontal edge of every screen.
  static const double screenMargin = 20;

  /// Between sections.
  static const double sectionGap = 28;
  static const double sectionHeaderGap = 8;

  /// Between stacked cards and tiles.
  static const double cardGap = 12;
  static const double cardPadding = 16;
  static const double cardPaddingHero = 20;
  static const double listRowPadH = 16;
  static const double listRowPadV = 8;
  static const double tapTarget = 48;

  /// Bottom padding of a scroll view under the nav at gesture navigation.
  static const double navClearance = 108;

  /// Sticky button block: 104 dp of scroll padding clears it.
  static const double stickyClearance = 104;
}

/// Shape scale, from Kuber (`KuberShape`). Rounded, never squircle-cut.
abstract final class LachesisShape {
  static const double none = 0;
  static const double extraSmall = 4;
  static const double small = 8;
  static const double medium = 12;
  static const double large = 16;
  static const double card = 20;
  static const double extraLarge = 28;
  static const double full = 999;

  static const BorderRadius smallR = BorderRadius.all(Radius.circular(small));
  static const BorderRadius mediumR = BorderRadius.all(Radius.circular(medium));
  static const BorderRadius largeR = BorderRadius.all(Radius.circular(large));
  static const BorderRadius cardR = BorderRadius.all(Radius.circular(card));
  static const BorderRadius sheetR = BorderRadius.vertical(top: Radius.circular(extraLarge));
  static const BorderRadius fullR = BorderRadius.all(Radius.circular(full));
}

/// Motion tokens: Kuber's exact values. Spring for anything the finger caused,
/// effects curve for anything the system caused.
abstract final class LachesisMotion {
  static const Duration instant = Duration(milliseconds: 90);
  static const Duration fast = Duration(milliseconds: 150);

  // ---- Effects (opacity, colour: never springs). Kuber v7.0.0. ----
  static const Duration fxInstant = instant;
  static const Duration fxFast = fast;
  static const Duration fxDefault = Duration(milliseconds: 200);

  /// Every opacity and colour change.
  static const Curve curveEffects = Cubic(0.33, 1, 0.68, 1);

  // ---- Springs (mass 1). Interruptible: retarget with `springTo`. ----
  /// Small things: press, chips, radios, switch thumb, chevrons, menus.
  static final SpringDescription springFast = SpringDescription.withDampingRatio(mass: 1, stiffness: 800, ratio: 0.6);

  /// Medium things: enter, expand, list insert, dialogs, release of cards.
  static final SpringDescription springDefault = SpringDescription.withDampingRatio(mass: 1, stiffness: 380, ratio: 0.8);

  /// Large surfaces: sheets opening, container transform.
  static final SpringDescription springSlow = SpringDescription.withDampingRatio(mass: 1, stiffness: 200, ratio: 0.8);

  /// Reflow with no visible bounce: heights, widths, closing.
  static final SpringDescription springStandard = SpringDescription.withDampingRatio(mass: 1, stiffness: 700, ratio: 0.9);

  /// Every spatial motion at the Subtle level (critically damped).
  static final SpringDescription springSubtle = SpringDescription.withDampingRatio(mass: 1, stiffness: 600, ratio: 1.0);

  /// Cached spring curves for implicit animations (use `.settle` as the
  /// duration, `.clamped` for sizes).
  static final SpringCurve fastCurve = SpringCurve(springFast);
  static final SpringCurve defaultCurve = SpringCurve(springDefault);
  static final SpringCurve slowCurve = SpringCurve(springSlow);
  static final SpringCurve standardCurve = SpringCurve(springStandard);
  static final SpringCurve subtleCurve = SpringCurve(springSubtle);

  /// [expressive] at Expressive, [springSubtle] at Subtle. (Off: callers skip.)
  static SpringDescription spatial(MotionLevel l, SpringDescription expressive) => l == MotionLevel.subtle ? springSubtle : expressive;

  /// Curve counterpart of [spatial].
  static SpringCurve spatialCurve(MotionLevel l, SpringCurve expressive) => l == MotionLevel.subtle ? subtleCurve : expressive;

  // ---- Stagger (first load only, never while scrolling) ----
  static const Duration staggerStep = Duration(milliseconds: 30);
  static const int staggerLimit = 6;

  /// Delay of item [index]: 30 ms steps, items past the 6th share the 6th's.
  static Duration staggerDelay(int index) => staggerStep * (index < 0 ? 0 : (index < staggerLimit ? index : staggerLimit - 1));

  // ---- Caps ----
  static const Duration reflow = Duration(milliseconds: 230);
  static const Duration digitRoll = Duration(milliseconds: 300);

  /// Theme change ripple: a timed reveal on an even ease-in-out so the circle
  /// visibly sweeps across the screen. Subtle is shorter.
  static const Duration themeReveal = Duration(milliseconds: 800);
  static const Duration themeRevealSubtle = Duration(milliseconds: 500);
  static const Curve themeRevealCurve = Curves.easeInOutSine;
  static const Curve themeRevealSubtleCurve = Curves.easeInOutSine;

  // ---- Press amounts ----
  static const double pressScaleCard = 0.98; // cards and list rows
  static const double pressScaleSubtle = 0.99;
  static const double pressScaleFab = 0.96;
  static const double pressScaleChip = 0.96;
  static const double buttonGroupWiden = 0.15;

  // ---- Header pill (floating header) ----
  /// The header turns into the pill at this scroll offset (dp)...
  static const double pillAt = 32;

  /// ...and comes back at or under this one: the 24 dp between never flickers.
  static const double headerAt = 8;

  /// Pill hides after this much continuous downward scroll (When scrolling up
  /// / When scrolling stops), and shows again after [pillShowAfter] upward.
  static const double pillHideAfter = 16;
  static const double pillShowAfter = 8;

  /// When scrolling stops: the pill returns this long after the scroll ends.
  static const Duration pillStopDelay = Duration(milliseconds: 300);

  /// Effective level here: preference + device, and the phone's Remove
  /// animations wins (Off). Cheap: reads one InheritedWidget. Without a
  /// [MotionScope] (tests, the define sheet before it mounts one) it is
  /// Expressive unless the phone asks for no animation.
  static MotionLevel levelOf(BuildContext context) {
    final MotionScope? s = MotionScope.maybeOf(context);
    if (s != null) return s.level;
    return systemMotionOff(context) ? MotionLevel.off : MotionLevel.expressive;
  }

  /// [base] at variable weight [wght] (FontVariation 'wght').
  static TextStyle weightStyle(TextStyle base, double wght) => base.copyWith(
    fontWeight: FontWeight.lerp(FontWeight.w100, FontWeight.w900, ((wght - 100) / 800).clamp(0.0, 1.0)),
    fontVariations: <FontVariation>[FontVariation('wght', wght)],
  );
  static const Duration navIndicator = Duration(milliseconds: 220);

  /// Kuber's tab pager.
  static const Duration tabSlide = Duration(milliseconds: 300);
  static const Duration containerTransform = Duration(milliseconds: 240);
  static const Duration sheet = Duration(milliseconds: 260);
  static const Duration cardSwipe = Duration(milliseconds: 260);

  static const Duration navHide = Duration(milliseconds: 160);
  static const Duration snackEnter = Duration(milliseconds: 180);
  static const Duration snackExit = Duration(milliseconds: 140);

  /// Anything the finger caused.
  static const Curve spring = Curves.easeOutBack;

  /// Anything the system caused.
  static const Curve decelerate = Cubic(0.33, 1, 0.68, 1);
  static const Curve standard = Curves.easeInOut;

  /// Below Expressive: transforms become cross-fades, springs go linear.
  static const Duration reducedFade = Duration(milliseconds: 90);
  static const Duration reducedSpring = Duration(milliseconds: 120);

  /// Not Expressive: callers that only know "reduced" keep working (Subtle
  /// and Off both take the short fade).
  static bool reduced(BuildContext context) => levelOf(context) != MotionLevel.expressive;

  /// Duration to actually use, honouring reduced motion.
  static Duration of(BuildContext context, Duration full) => reduced(context) ? reducedFade : full;

  static Curve curveOf(BuildContext context, Curve full) => reduced(context) ? Curves.linear : full;
}
