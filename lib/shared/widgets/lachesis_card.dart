import 'package:flutter/material.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/app_theme.dart';
import 'tracker_tile.dart';

/// Card: radius 20, 1 dp `outlineVariant`, `surfaceContainer`, padding 16.
/// With [onTap] it presses (scale .98) and shows ink.
class LachesisCard extends StatelessWidget {
  const LachesisCard({
    required this.child,
    this.padding = const EdgeInsets.all(LachesisSpace.cardPadding),
    this.onTap,
    this.onLongPress,
    this.color,
    this.selected = false,
    this.semanticLabel,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final Color? color;

  /// A 2 dp primary outline: the chosen card of a set.
  final bool selected;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final RoundedRectangleBorder shape = RoundedRectangleBorder(
      borderRadius: LachesisShape.cardR,
      side: BorderSide(color: selected ? c.primary : c.outlineVariant, width: selected ? 2 : 1),
    );
    final Widget body = Material(
      color: color ?? c.surfaceContainer,
      animationDuration: Duration.zero,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: onTap == null && onLongPress == null
          ? Padding(padding: padding, child: child)
          : InkWell(
              onTap: onTap,
              onLongPress: onLongPress,
              splashFactory: InkSparkle.splashFactory,
              child: Padding(padding: padding, child: child),
            ),
    );
    if (onTap == null && onLongPress == null) return semanticLabel == null ? body : Semantics(label: semanticLabel, child: body);
    return Semantics(
      button: true,
      selected: selected ? true : null,
      label: semanticLabel,
      child: Pressable(kind: PressKind.card, haptic: false, child: body),
    );
  }
}

/// Rows in one card, 1 dp rules between them, no outer padding. Children are
/// [LachesisRow]s, [SwitchRow]s or anything else that is a full row.
class LachesisGroup extends StatelessWidget {
  const LachesisGroup({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final Color rule = Theme.of(context).colorScheme.outlineVariant;
    return LachesisCard(
      padding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          for (int i = 0; i < children.length; i++) ...<Widget>[if (i > 0) Divider(height: 1, thickness: 1, color: rule), children[i]],
        ],
      ),
    );
  }
}

/// One row: optional [tile] (a [TrackerTile] or any 40 dp leading), title,
/// subtitle, [trailing] and a chevron. At least 48 dp, padding 12 by 16, 16 dp
/// gap. Tapping shows ink; [onTap] null makes it a plain row.
class LachesisRow extends StatelessWidget {
  const LachesisRow({
    required this.title,
    this.subtitle,
    this.tile,
    this.leading,
    this.trailing,
    this.chevron = false,
    this.onTap,
    this.onLongPress,
    this.titleColor,
    super.key,
  });

  final String title;
  final String? subtitle;

  /// Icon and colour names, drawn as a [TrackerTile].
  final ({String icon, String color})? tile;

  /// Any leading widget, used when [tile] is null.
  final Widget? leading;
  final Widget? trailing;
  final bool chevron;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// Overrides the title colour (danger rows pass `scheme.error`).
  final Color? titleColor;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final Widget content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: LachesisSpace.tapTarget),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.lg, vertical: LachesisSpace.md),
        child: Row(
          children: <Widget>[
            if (tile != null) ...<Widget>[
              TrackerTile(icon: tile!.icon, color: tile!.color),
              const SizedBox(width: LachesisSpace.lg),
            ] else if (leading != null) ...<Widget>[leading!, const SizedBox(width: LachesisSpace.lg)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: MediaQuery.textScalerOf(context).scale(10) > 15 ? 3 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: LachesisType.title.copyWith(color: titleColor ?? c.onSurface),
                  ),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      maxLines: MediaQuery.textScalerOf(context).scale(10) > 15 ? 5 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant),
                    ),
                ],
              ),
            ),
            if (trailing != null) ...<Widget>[const SizedBox(width: LachesisSpace.md), trailing!],
            if (chevron) ...<Widget>[
              const SizedBox(width: LachesisSpace.sm),
              Icon(Icons.chevron_right_rounded, size: 20, color: c.onSurfaceVariant),
            ],
          ],
        ),
      ),
    );
    if (onTap == null && onLongPress == null) return content;
    return Semantics(
      button: true,
      container: true,
      child: InkWell(onTap: onTap, onLongPress: onLongPress, child: content),
    );
  }
}

/// A [LachesisRow] with a switch. The whole row toggles. The switch look
/// (check in the thumb) comes from the theme.
class SwitchRow extends StatelessWidget {
  const SwitchRow({required this.title, required this.value, required this.onChanged, this.subtitle, this.tile, this.leading, super.key});

  final String title;
  final String? subtitle;
  final bool value;

  /// Null disables the row.
  final ValueChanged<bool>? onChanged;
  final ({String icon, String color})? tile;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final Widget row = LachesisRow(
      title: title,
      subtitle: subtitle,
      tile: tile,
      leading: leading,
      trailing: ExcludeSemantics(
        child: Switch(value: value, onChanged: onChanged),
      ),
      onTap: onChanged == null ? null : () => onChanged!(!value),
    );
    return Semantics(toggled: value, child: row);
  }
}

/// A label with its value on the right: "Average", "72.4 kg". Tabular.
class StatRow extends StatelessWidget {
  const StatRow({required this.label, required this.value, this.valueColor, super.key});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: LachesisSpace.tapTarget),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: <Widget>[
            Flexible(
              child: Text(label, style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant)),
            ),
            const SizedBox(width: LachesisSpace.md),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.end,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: LachesisType.title.copyWith(color: valueColor ?? c.onSurface),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cards two to a row, both as tall as the taller one.
class CardPairs extends StatelessWidget {
  const CardPairs({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    Widget cell(int i) => Expanded(
      key: i < children.length ? children[i].key : null,
      child: i < children.length ? children[i] : const SizedBox.shrink(),
    );
    return Column(
      spacing: LachesisSpace.cardGap,
      children: <Widget>[
        for (int i = 0; i < children.length; i += 2)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: LachesisSpace.cardGap,
              children: <Widget>[cell(i), cell(i + 1)],
            ),
          ),
      ],
    );
  }
}
