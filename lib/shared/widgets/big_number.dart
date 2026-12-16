import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'rolling_number.dart';

/// The hero: a small label, the value at 56 to 72 sp (bold, tabular, rolling
/// when it changes), a unit beside it and a line under it. Detail screens put
/// one at the top.
class BigNumber extends StatelessWidget {
  const BigNumber({
    required this.value,
    this.label,
    this.unit,
    this.sub,
    this.size = 64,
    this.color,
    this.subColor,
    this.locked = false,
    super.key,
  });

  /// Already formatted ("72.4", "1,748").
  final String value;
  final String? label;
  final String? unit;
  final String? sub;
  final double size;
  final Color? color;
  final Color? subColor;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          if (label != null) Text(label!.toUpperCase(), style: LachesisType.label.copyWith(color: c.onSurfaceVariant)),
          if (label != null) const SizedBox(height: LachesisSpace.xs),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: RollingNumber.text(value, style: LachesisType.hero(size).copyWith(color: color ?? c.onSurface)),
                ),
              ),
              if (unit != null) ...<Widget>[
                const SizedBox(width: LachesisSpace.sm),
                Text(unit!, style: LachesisType.title.copyWith(color: c.onSurfaceVariant)),
              ],
            ],
          ),
          if (sub != null) ...<Widget>[
            const SizedBox(height: LachesisSpace.xs),
            Text(sub!, style: LachesisType.bodySmall.copyWith(color: subColor ?? c.onSurfaceVariant)),
          ],
        ],
      ),
    );
  }
}
