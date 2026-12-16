import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// The one tooltip: a surface chip with a 1 dp outline. Long-pressing an icon
/// button shows what it does. The label is left out of semantics because the
/// caller already named the control.
class AppTooltip extends StatelessWidget {
  const AppTooltip({required this.message, required this.child, super.key});

  final String message;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (message.isEmpty) return child;
    final ColorScheme c = Theme.of(context).colorScheme;
    return Tooltip(
      message: message,
      excludeFromSemantics: true,
      decoration: BoxDecoration(
        color: c.surfaceContainer,
        borderRadius: LachesisShape.smallR,
        border: Border.all(color: c.outlineVariant),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      textStyle: LachesisType.small.copyWith(color: c.onSurface),
      child: child,
    );
  }
}
