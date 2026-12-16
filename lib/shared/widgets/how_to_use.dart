import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'app_button.dart';
import 'app_icon_button.dart';
import 'lachesis_menu.dart';
import 'lachesis_sheet.dart';
import 'tracker_tile.dart';

/// What a "How to use" sheet says: one line about the screen, then a few steps.
class HowToUse {
  const HowToUse(this.title, this.intro, this.steps);
  final String title;
  final String intro;

  /// Icon, title, one or two sentences.
  final List<(IconData, String, String)> steps;
}

/// The sheet behind every "How to use" (Kuber's `KuberInfoBottomSheet`).
Future<void> showHowToUse(BuildContext context, HowToUse guide) => showLachesisSheet<void>(
      context: context,
      title: guide.title,
      actions: Builder(builder: (c) => AppButton(label: 'Got it', fullWidth: true, onPressed: () => Navigator.of(c).pop())),
      builder: (context) {
        final c = Theme.of(context).colorScheme;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(guide.intro, style: LachesisType.body.copyWith(color: c.onSurfaceVariant)),
          const SizedBox(height: LachesisSpace.xl),
          for (final (i, (icon, title, text)) in guide.steps.indexed) ...[
            if (i > 0) const SizedBox(height: LachesisSpace.lg),
            MergeSemantics(
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                IconTile(icon),
                const SizedBox(width: LachesisSpace.lg),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(title, style: LachesisType.title.copyWith(color: c.onSurface)),
                    Text(text, style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant)),
                  ]),
                ),
              ]),
            ),
          ],
          const SizedBox(height: LachesisSpace.sm),
        ]);
      },
    );

/// The last button of a header: three dots, tonal while its menu is open.
/// "How to use" comes first, a rule sits above the first danger row.
class OverflowButton extends StatefulWidget {
  const OverflowButton({this.help, this.items = const [], super.key});
  final HowToUse? help;

  /// Each entry's value is what it does.
  final List<LachesisMenuEntry<VoidCallback>> items;

  @override
  State<OverflowButton> createState() => _OverflowButtonState();
}

class _OverflowButtonState extends State<OverflowButton> {
  bool _open = false;

  Future<void> _show() async {
    final help = widget.help;
    final items = widget.items;
    final danger = items.indexWhere((e) => e.danger);
    setState(() => _open = true);
    final run = await showLachesisMenu<VoidCallback>(
      context: context,
      anchorContext: context,
      entries: [
        if (help != null) LachesisMenuEntry(value: () => showHowToUse(context, help), label: 'How to use', icon: Icons.help_outline_rounded),
        for (final (i, e) in items.indexed) ...[
          if (i == danger && (i > 0 || help != null)) const LachesisMenuEntry.divider(),
          e,
        ],
      ],
    );
    if (!mounted) return;
    setState(() => _open = false);
    run?.call();
  }

  @override
  Widget build(BuildContext context) => AppIconButton(
        icon: Icons.more_vert_rounded,
        semanticLabel: 'More options',
        kind: _open ? AppIconButtonKind.tonal : AppIconButtonKind.standard,
        onPressed: _show,
      );
}
