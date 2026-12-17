import 'package:flutter/material.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/app_theme.dart';

/// `DUE SOON` on the left (12 sp, tracked, upper case), an optional count
/// after it, and an action ("See all") or any [trailing] on the right. 24 dp
/// high, 8 below.
class SectionHeader extends StatelessWidget {
  const SectionHeader({required this.label, this.count, this.actionLabel, this.onAction, this.trailing, this.padded = false, super.key});

  final String label;
  final int? count;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Widget? trailing;

  /// 20 dp side padding, for headers placed outside a padded list.
  final bool padded;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final Widget row = Row(
      children: <Widget>[
        Expanded(
          child: Semantics(
            header: true,
            child: Text.rich(
              TextSpan(
                children: <InlineSpan>[
                  TextSpan(text: label.toUpperCase()),
                  if (count != null)
                    TextSpan(
                      text: '   $count',
                      style: TextStyle(color: c.outline),
                    ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: LachesisType.label.copyWith(color: c.onSurfaceVariant),
            ),
          ),
        ),
        ?trailing,
        if (actionLabel != null)
          Pressable(
            kind: PressKind.chip,
            haptic: false,
            child: InkWell(
              onTap: onAction,
              borderRadius: LachesisShape.mediumR,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: LachesisSpace.tapTarget, minWidth: LachesisSpace.tapTarget),
                child: Align(
                  alignment: Alignment.centerRight,
                  widthFactor: 1,
                  child: Padding(
                    padding: const EdgeInsets.only(left: LachesisSpace.md),
                    child: Text(actionLabel!, style: LachesisType.titleSmall.copyWith(color: c.primary)),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(
        padded ? LachesisSpace.screenMargin : 0,
        0,
        padded ? LachesisSpace.screenMargin : 0,
        actionLabel != null || trailing != null ? 0 : LachesisSpace.sm,
      ),
      // 48 dp tall only when it carries a button; the rest is 24.
      child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 24), child: row),
    );
  }
}
