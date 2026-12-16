import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Stars, 1 to [max]. With [onChanged] it is an input (each star a 48 dp tap
/// target, tapping the current value clears it to 0); without it, a display
/// at [size]. Filled stars are brass-free: `primary`.
class StarRating extends StatelessWidget {
  const StarRating({required this.value, this.onChanged, this.max = 5, this.size = 20, super.key});

  final int value;
  final ValueChanged<int>? onChanged;
  final int max;
  final double size;

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final bool input = onChanged != null;
    final double cell = input ? LachesisSpace.tapTarget : size;
    return Semantics(
      label: 'Rating, $value of $max',
      value: '$value',
      increasedValue: input && value < max ? '${value + 1}' : null,
      decreasedValue: input && value > 0 ? '${value - 1}' : null,
      onIncrease: input && value < max ? () => onChanged!(value + 1) : null,
      onDecrease: input && value > 0 ? () => onChanged!(value - 1) : null,
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (int i = 1; i <= max; i++)
              input
                  ? InkResponse(
                      radius: 24,
                      onTap: () => onChanged!(i == value ? 0 : i),
                      child: SizedBox(
                        width: cell,
                        height: cell,
                        child: Icon(
                          i <= value ? Icons.star_rounded : Icons.star_outline_rounded,
                          size: 28,
                          color: i <= value ? c.primary : c.outline,
                        ),
                      ),
                    )
                  : Icon(
                      i <= value ? Icons.star_rounded : Icons.star_outline_rounded,
                      size: size,
                      color: i <= value ? c.primary : c.outline,
                    ),
          ],
        ),
      ),
    );
  }
}
