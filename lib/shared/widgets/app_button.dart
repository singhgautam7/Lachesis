import 'package:flutter/material.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/app_theme.dart';

/// The five button types.
enum AppButtonType {
  /// Filled: `primary` / `onPrimary`. One per screen.
  primary,

  /// Tonal: the secondary container pair.
  tonal,

  /// 1 dp outline, `primary` label.
  outline,

  /// Solid error fill for a confirm, or the error container when not [AppButton.filled].
  danger,

  /// No fill, no border, `primary` label.
  text,
}

/// The one button: a stadium 56 high (padding 24, label 16), [medium] 48 high,
/// or [compact] 40 high (padding 16, label 14), icon 20 with an 8 gap. Disabled is `onSurface` at 12% / 38%.
/// Pressed, the corners morph from the pill to 12dp (56) / 8dp (40) on the
/// fast spring at Expressive; Material's own shape tween is off so the spring
/// drives it frame by frame. The fill fades on `fxFast`.
class AppButton extends StatelessWidget {
  const AppButton({
    required this.label,
    required this.onPressed,
    this.type = AppButtonType.primary,
    this.icon,
    this.iconAfterLabel = false,
    this.fullWidth = false,
    this.compact = false,
    this.medium = false,
    this.width,
    this.padding,
    this.isLoading = false,
    this.filled = false,
    super.key,
  });

  final String label;

  /// Null disables the button.
  final VoidCallback? onPressed;
  final AppButtonType type;
  final IconData? icon;
  final bool iconAfterLabel;
  final bool fullWidth;

  /// The 40 dp size; the default is 56.
  final bool compact;

  /// The 48 dp size.
  final bool medium;

  /// A fixed width. Below 120 a 56dp button takes the 16dp side padding.
  final double? width;

  /// Overrides the side padding (24 on a 56dp button, 16 otherwise).
  final EdgeInsetsGeometry? padding;

  /// A shape loader in place of the icon; the button is inert meanwhile.
  final bool isLoading;

  /// For [AppButtonType.danger] only: a solid danger fill.
  final bool filled;

  static const double _large = 56;
  static const double _mid = 48;
  static const double _small = 40;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final double h = compact ? _small : (medium ? _mid : _large);
    final Color clear = c.surface.withValues(alpha: 0);
    final bool disabled = onPressed == null || isLoading;

    var (Color bg, Color fg, BorderSide side) = switch (type) {
      AppButtonType.primary => (c.primary, c.onPrimary, BorderSide.none),
      AppButtonType.tonal => (c.secondaryContainer, c.onSecondaryContainer, BorderSide.none),
      AppButtonType.outline => (clear, c.primary, BorderSide(color: c.outline)),
      AppButtonType.danger => filled ? (c.error, c.onError, BorderSide.none) : (c.errorContainer, c.onErrorContainer, BorderSide.none),
      AppButtonType.text => (clear, c.primary, BorderSide.none),
    };
    if (disabled && !isLoading) {
      final bool hollow = type == AppButtonType.outline || type == AppButtonType.text;
      bg = hollow ? clear : c.onSurface.withValues(alpha: 0.12);
      fg = c.onSurface.withValues(alpha: 0.38);
      if (type == AppButtonType.outline) side = BorderSide(color: c.onSurface.withValues(alpha: 0.12));
    }

    final TextStyle textStyle = LachesisType.button(h).copyWith(color: fg);
    final Widget iconWidget = Icon(icon, size: 20, color: fg);
    final Widget content = Row(
      mainAxisAlignment: MainAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (isLoading)
          SizedBox(width: 20, height: 20, child: ShapeLoader(size: 20, color: fg))
        else if (icon != null && !iconAfterLabel) ...<Widget>[iconWidget, const SizedBox(width: 8)],
        if (isLoading) const SizedBox(width: 8),
        // Shrinks to fit at a large font scale.
        Flexible(
          child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: textStyle, maxLines: 1)),
        ),
        if (!isLoading && icon != null && iconAfterLabel) ...<Widget>[const SizedBox(width: 8), iconWidget],
      ],
    );

    final Duration fade = LachesisMotion.levelOf(context) == MotionLevel.off ? LachesisMotion.fxInstant : LachesisMotion.fxFast;
    final double hPad = !compact && (width == null || width! >= 120) ? 24 : 16;
    final EdgeInsetsGeometry pad = padding ?? EdgeInsets.symmetric(horizontal: hPad);

    final Widget button = Pressable(
      kind: PressKind.button,
      enabled: !disabled,
      restRadius: h / 2,
      pressedRadius: compact ? 8 : 12,
      builder: (BuildContext context, double radius, double _) {
        final RoundedRectangleBorder shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius), side: side);
        return ConstrainedBox(
          constraints: BoxConstraints(minHeight: h),
          child: TweenAnimationBuilder<Color?>(
            tween: ColorTween(end: bg),
            duration: fade,
            curve: LachesisMotion.curveEffects,
            builder: (BuildContext context, Color? color, Widget? child) => Material(
              color: color,
              animationDuration: Duration.zero,
              shape: shape,
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: disabled ? null : onPressed,
                splashFactory: InkSparkle.splashFactory,
                splashColor: fg.withValues(alpha: 0.18),
                highlightColor: fg.withValues(alpha: 0.08),
                child: Padding(padding: pad, child: child),
              ),
            ),
            child: Center(widthFactor: 1, heightFactor: 1, child: content),
          ),
        );
      },
    );

    // A minimum height, not Kuber's fixed one: at the largest font scale a
    // 40dp button's label would be clipped.
    return Semantics(
      container: true,
      button: true,
      enabled: !disabled,
      label: isLoading ? '$label, loading' : null,
      child: SizedBox(
        width: fullWidth ? double.infinity : width,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: h),
          child: button,
        ),
      ),
    );
  }
}
