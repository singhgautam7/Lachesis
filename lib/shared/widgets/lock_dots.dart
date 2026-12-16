import 'package:flutter/material.dart';

/// Four dots where a locked tracker's value would be. Never shows the name or
/// a number.
class LockDots extends StatelessWidget {
  const LockDots({this.size = 10, super.key});

  final double size;

  @override
  Widget build(BuildContext context) {
    final Color c = Theme.of(context).colorScheme.outline;
    return Semantics(
      label: 'Locked',
      child: ExcludeSemantics(
        child: SizedBox(
          height: 32,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (int i = 0; i < 4; i++) ...<Widget>[
                if (i > 0) const SizedBox(width: 6),
                Container(
                  width: size,
                  height: size,
                  decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
