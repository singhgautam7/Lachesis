import 'package:flutter/material.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/app_theme.dart';
import 'app_button.dart';

/// The one dialog: 28 dp radius, `surfaceContainerHigh`, title, optional
/// message or [content], and [actions] (right aligned, 8 dp apart). Returns
/// what the actions pop.
Future<T?> showLachesisDialog<T>({
  required BuildContext context,
  required String title,
  String? message,
  Widget? content,
  required List<Widget> Function(BuildContext dialogContext) actions,
}) {
  final ColorScheme c = Theme.of(context).colorScheme;
  return showDialog<T>(
    context: context,
    useRootNavigator: true,
    animationStyle: dialogStyle(context),
    barrierColor: c.scrim.withValues(alpha: 0.32),
    builder: (BuildContext ctx) => Dialog(
      backgroundColor: c.surfaceContainerHigh,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(LachesisShape.extraLarge),
        side: BorderSide(color: c.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(LachesisSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(title, style: LachesisType.headerTitle.copyWith(color: c.onSurface)),
            ),
            if (message != null) ...<Widget>[
              const SizedBox(height: LachesisSpace.md),
              Text(message, style: LachesisType.body.copyWith(color: c.onSurfaceVariant)),
            ],
            if (content != null) ...<Widget>[const SizedBox(height: LachesisSpace.md), content],
            const SizedBox(height: LachesisSpace.xl),
            Align(
              alignment: Alignment.centerRight,
              child: Wrap(spacing: LachesisSpace.sm, runSpacing: LachesisSpace.sm, alignment: WrapAlignment.end, children: actions(ctx)),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A confirmation that names what will be lost. Returns true on confirm.
Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  bool danger = true,
}) async {
  final bool? ok = await showLachesisDialog<bool>(
    context: context,
    title: title,
    message: message,
    actions: (BuildContext ctx) => <Widget>[
      AppButton(label: cancelLabel, type: AppButtonType.text, medium: true, onPressed: () => Navigator.of(ctx).pop(false)),
      AppButton(
        label: confirmLabel,
        type: danger ? AppButtonType.danger : AppButtonType.primary,
        filled: danger,
        medium: true,
        onPressed: () => Navigator.of(ctx).pop(true),
      ),
    ],
  );
  return ok ?? false;
}
