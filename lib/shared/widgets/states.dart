import 'package:flutter/material.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/app_theme.dart';
import 'app_button.dart';
import 'thread_progress.dart';

/// Nothing here yet: a short thread, a title, one or two sentences, one
/// optional action. Centred; scrolls when the screen is small.
class EmptyState extends StatelessWidget {
  const EmptyState({
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.icon,
    this.bottomPadding = 0,
    super.key,
  });

  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  /// A glyph in place of the thread.
  final IconData? icon;

  /// Extra space under it (a tab page passes `navBarBottomPadding`).
  final double bottomPadding;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(32, 32, 32, 32 + bottomPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (icon != null)
              Icon(icon, size: 48, color: c.onSurfaceVariant)
            else
              const ExcludeSemantics(
                child: SizedBox(width: 160, child: ThreadProgress(percent: 62, knots: <double>[0, 28], animate: false)),
              ),
            const SizedBox(height: LachesisSpace.xl),
            Semantics(
              header: true,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: LachesisType.headerTitle.copyWith(color: c.onSurface),
              ),
            ),
            const SizedBox(height: LachesisSpace.sm),
            Text(
              message,
              textAlign: TextAlign.center,
              style: LachesisType.body.copyWith(color: c.onSurfaceVariant),
            ),
            if (actionLabel != null) ...<Widget>[
              const SizedBox(height: LachesisSpace.xl),
              AppButton(label: actionLabel!, onPressed: onAction, type: AppButtonType.tonal, medium: true),
            ],
          ],
        ),
      ),
    );
  }
}

/// A placeholder bar that shimmers at Expressive and sits still otherwise.
class Skeleton extends StatelessWidget {
  const Skeleton({this.width, this.height = 16, this.radius = 8, super.key});

  final double? width;
  final double height;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    return ExcludeSemantics(
      child: ShimmerBox(width: width, height: height, radius: radius, base: c.surfaceContainerHigh, highlight: c.surfaceContainerHighest),
    );
  }
}

/// A skeleton of a [LachesisRow]: tile, two lines.
class SkeletonRow extends StatelessWidget {
  const SkeletonRow({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(horizontal: LachesisSpace.lg, vertical: LachesisSpace.md),
    child: Row(
      children: <Widget>[
        Skeleton(width: 40, height: 40, radius: 12),
        SizedBox(width: LachesisSpace.lg),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[Skeleton(width: 140, height: 16), SizedBox(height: 6), Skeleton(width: 90, height: 12)],
          ),
        ),
      ],
    ),
  );
}

/// Centred shape loader with a spoken label. Use it only after a delay: a
/// loader that flashes is worse than none.
class LoadingView extends StatelessWidget {
  const LoadingView({this.size = 48, this.label = 'Loading', super.key});

  final double size;
  final String label;

  @override
  Widget build(BuildContext context) => Center(
    child: Semantics(
      label: label,
      liveRegion: true,
      child: ExcludeSemantics(child: ShapeLoader(size: size)),
    ),
  );
}
