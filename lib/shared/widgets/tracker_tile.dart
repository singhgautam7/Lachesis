import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/icon_mapper.dart';

/// The tracker's icon on its colour: a 12 dp rounded square, filled glyph at
/// 55 % of [size]. [icon] and [color] are the stored names (`water_drop`,
/// `blue`); see `kTrackerIcons` and `LachesisColors.tileNames`.
class TrackerTile extends StatelessWidget {
  const TrackerTile({required this.icon, required this.color, this.size = 40, super.key});

  final String icon;
  final String color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final (Color bg, Color fg) = context.colors.tile(color);
    // Decoration: the tracker's name is always next to it.
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(size >= 56 ? 16 : LachesisShape.medium)),
        child: Icon(iconFor(icon), size: (size * 0.55).roundToDouble(), color: fg),
      ),
    );
  }
}

/// The quiet 40 dp tile of settings rows and "How to use" steps (Kuber's `KuberIconTile`).
/// [IconTile.text] shows a short sign instead: kg, lb.
class IconTile extends StatelessWidget {
  const IconTile(IconData this.icon, {super.key}) : text = null;
  const IconTile.text(String this.text, {super.key}) : icon = null;
  final IconData? icon;
  final String? text;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(color: c.secondaryContainer, borderRadius: LachesisShape.mediumR),
      alignment: Alignment.center,
      child: text == null
          ? Icon(icon, size: 22, color: c.onSecondaryContainer)
          : Text(text!, textScaler: TextScaler.noScaling, style: LachesisType.titleSmall.copyWith(color: c.onSecondaryContainer)),
    );
  }
}
