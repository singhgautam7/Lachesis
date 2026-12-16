import 'package:flutter/material.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/icon_mapper.dart';
import 'app_button.dart';
import 'lachesis_sheet.dart';
import 'search_field.dart';
import 'segmented_toggle.dart';
import 'tracker_tile.dart';

enum IconColorTab { icon, colour }

/// The Icon / Colour sheet: a live preview, an Icon | Colour toggle, a search
/// box for icons, the grid and Done. Picks stay local until Done; closing
/// discards them. Returns null when closed without Done.
Future<({String icon, String color})?> showIconColorPicker({
  required BuildContext context,
  required String icon,
  required String color,
  IconColorTab initialTab = IconColorTab.icon,
}) => showLachesisSheet<({String icon, String color})>(
  context: context,
  title: 'Icon and colour',
  builder: (BuildContext ctx) => IconColorPicker(
    icon: icon,
    color: color,
    initialTab: initialTab,
    onDone: (({String icon, String color}) v) => Navigator.of(ctx).pop(v),
  ),
);

/// The body of the sheet, usable on its own.
class IconColorPicker extends StatefulWidget {
  const IconColorPicker({required this.icon, required this.color, required this.onDone, this.initialTab = IconColorTab.icon, super.key});

  final String icon;
  final String color;
  final IconColorTab initialTab;
  final ValueChanged<({String icon, String color})> onDone;

  @override
  State<IconColorPicker> createState() => _IconColorPickerState();
}

class _IconColorPickerState extends State<IconColorPicker> {
  late IconColorTab _tab = widget.initialTab;
  late String _icon = widget.icon;
  late String _color = widget.color;
  final TextEditingController _q = TextEditingController();

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final LachesisColors x = context.colors;
    final List<String> icons = searchTrackerIcons(_q.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Center(
          child: TrackerTile(icon: _icon, color: _color, size: 56),
        ),
        const SizedBox(height: LachesisSpace.lg),
        SegmentedToggle<IconColorTab>(
          options: const <(IconColorTab, String)>[(IconColorTab.icon, 'Icon'), (IconColorTab.colour, 'Colour')],
          selected: _tab,
          onChanged: (IconColorTab t) => setState(() => _tab = t),
        ),
        const SizedBox(height: LachesisSpace.lg),
        if (_tab == IconColorTab.icon) ...<Widget>[
          SearchField(controller: _q, hint: 'Search icons', onChanged: (_) => setState(() {})),
          const SizedBox(height: LachesisSpace.md),
          if (icons.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: LachesisSpace.xl),
              child: Center(
                child: Text('No icon matches', style: LachesisType.body.copyWith(color: c.onSurfaceVariant)),
              ),
            )
          else
            Wrap(
              alignment: WrapAlignment.center,
              children: <Widget>[
                for (final String n in icons) _cell(c, iconFor(n), iconLabel(n), n == _icon, () => setState(() => _icon = n), null),
              ],
            ),
        ] else
          Wrap(
            alignment: WrapAlignment.center,
            children: <Widget>[
              for (final String n in LachesisColors.tileNames)
                _cell(c, null, n, n == _color, () => setState(() => _color = n), x.tile(n).$2, fill: x.tile(n).$1),
            ],
          ),
        const SizedBox(height: LachesisSpace.lg),
        AppButton(label: 'Done', fullWidth: true, onPressed: () => widget.onDone((icon: _icon, color: _color))),
      ],
    );
  }

  /// A 48 dp cell: an icon, or a colour swatch when [icon] is null.
  Widget _cell(ColorScheme c, IconData? icon, String label, bool sel, VoidCallback onTap, Color? glyph, {Color? fill}) {
    final bool off = LachesisMotion.levelOf(context) == MotionLevel.off;
    return Semantics(
      button: true,
      selected: sel,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: 52,
          height: 52,
          child: Center(
            child: AnimatedContainer(
              duration: off ? Duration.zero : LachesisMotion.fxFast,
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: fill ?? (sel ? c.secondaryContainer : c.surfaceContainer),
                borderRadius: BorderRadius.circular(sel ? LachesisShape.medium : 22),
                border: sel ? Border.all(color: c.primary, width: 2) : null,
              ),
              child: icon != null
                  ? Icon(icon, size: 24, color: sel ? c.onSecondaryContainer : c.onSurfaceVariant)
                  : (sel ? Icon(Icons.check_rounded, size: 22, color: glyph) : null),
            ),
          ),
        ),
      ),
    );
  }
}
