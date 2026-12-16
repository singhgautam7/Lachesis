import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import 'app_button.dart';
import 'app_icon_button.dart';
import 'lachesis_sheet.dart';

/// Hour and minute boxes (96 by 72) with an am / pm toggle, in a sheet.
/// Tap a box, then a value; the arrows step minutes by one. Returns the time
/// or null when cancelled. 24 hour phones get 0 to 23 and no am / pm.
Future<TimeOfDay?> showTimePickerSheet(BuildContext context, {TimeOfDay? initial, String title = 'Time', String confirmLabel = 'Done'}) {
  return showLachesisSheet<TimeOfDay>(
    context: context,
    title: title,
    showClose: false,
    builder: (BuildContext ctx) => TimeEditor(
      initial: initial ?? TimeOfDay.now(),
      use24: MediaQuery.alwaysUse24HourFormatOf(ctx),
      confirmLabel: confirmLabel,
      onCancel: () => Navigator.of(ctx).pop(),
      onDone: (TimeOfDay t) => Navigator.of(ctx).pop(t),
    ),
  );
}

class TimeEditor extends StatefulWidget {
  const TimeEditor({
    required this.initial,
    required this.use24,
    required this.onDone,
    required this.onCancel,
    this.confirmLabel = 'Done',
    super.key,
  });

  final TimeOfDay initial;
  final bool use24;
  final String confirmLabel;
  final ValueChanged<TimeOfDay> onDone;
  final VoidCallback onCancel;

  @override
  State<TimeEditor> createState() => _TimeEditorState();
}

class _TimeEditorState extends State<TimeEditor> {
  late int _h = widget.initial.hour; // 0..23
  late int _m = widget.initial.minute;
  bool _editHour = true;

  String _two(int v) => v.toString().padLeft(2, '0');
  int get _h12 => _h % 12 == 0 ? 12 : _h % 12;
  bool get _pm => _h >= 12;

  Widget _box(ColorScheme c, String text, bool active, String label, VoidCallback onTap) => Semantics(
    button: true,
    selected: active,
    label: label,
    excludeSemantics: true,
    child: Material(
      color: active ? c.secondaryContainer : c.surfaceContainerHigh,
      borderRadius: LachesisShape.largeR,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          width: 96,
          height: 72,
          child: Center(
            child: Text(
              text,
              style: LachesisType.hero(
                40,
              ).copyWith(fontWeight: FontWeight.w600, letterSpacing: 0, color: active ? c.onSecondaryContainer : c.onSurface),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _ampm(ColorScheme c, String label, bool sel, VoidCallback onTap) => Semantics(
    button: true,
    selected: sel,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 56,
        height: 48,
        child: Center(
          child: AnimatedContainer(
            duration: LachesisMotion.of(context, LachesisMotion.fxFast),
            width: 48,
            height: 34,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: sel ? c.tertiaryContainer : c.surfaceContainerLow.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(sel ? 10 : 999),
              border: sel ? null : Border.all(color: c.outlineVariant),
            ),
            child: Text(label, style: LachesisType.titleSmall.copyWith(color: sel ? c.onTertiaryContainer : c.onSurfaceVariant)),
          ),
        ),
      ),
    ),
  );

  Widget _chip(ColorScheme c, String text, bool sel, VoidCallback onTap) => Semantics(
    button: true,
    selected: sel,
    label: text,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        height: 48,
        child: Center(
          child: Container(
            width: 44,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: sel ? c.primary : c.surfaceContainer, borderRadius: BorderRadius.circular(sel ? 12 : 999)),
            child: Text(text, style: LachesisType.titleSmall.copyWith(color: sel ? c.onPrimary : c.onSurfaceVariant)),
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final List<int> hours = widget.use24 ? List<int>.generate(24, (int i) => i) : List<int>.generate(12, (int i) => i + 1);
    final List<int> minutes = List<int>.generate(12, (int i) => i * 5);
    final List<int> values = _editHour ? hours : minutes;
    final int current = _editHour ? (widget.use24 ? _h : _h12) : _m;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            _box(
              c,
              _two(widget.use24 ? _h : _h12),
              _editHour,
              'Hour ${_two(widget.use24 ? _h : _h12)}',
              () => setState(() => _editHour = true),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.sm),
              child: Text(
                ':',
                style: LachesisType.hero(40).copyWith(fontWeight: FontWeight.w600, color: c.onSurface),
              ),
            ),
            _box(c, _two(_m), !_editHour, 'Minute ${_two(_m)}', () => setState(() => _editHour = false)),
            if (!widget.use24)
              Padding(
                padding: const EdgeInsets.only(left: LachesisSpace.sm),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    _ampm(c, 'am', !_pm, () => setState(() => _h = _h % 12)),
                    _ampm(c, 'pm', _pm, () => setState(() => _h = _h % 12 + 12)),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: LachesisSpace.lg),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: LachesisSpace.xs,
          children: <Widget>[
            for (final int v in values)
              _chip(c, _two(v), v == current, () {
                setState(() {
                  if (_editHour) {
                    _h = widget.use24 ? v : (v % 12) + (_pm ? 12 : 0);
                  } else {
                    _m = v;
                  }
                });
              }),
          ],
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            AppIconButton(
              icon: Icons.remove_rounded,
              semanticLabel: _editHour ? 'One hour earlier' : 'One minute earlier',
              onPressed: () => setState(() => _editHour ? _h = (_h + 23) % 24 : _m = (_m + 59) % 60),
            ),
            const SizedBox(width: LachesisSpace.lg),
            AppIconButton(
              icon: Icons.add_rounded,
              semanticLabel: _editHour ? 'One hour later' : 'One minute later',
              onPressed: () => setState(() => _editHour ? _h = (_h + 1) % 24 : _m = (_m + 1) % 60),
            ),
          ],
        ),
        const SizedBox(height: LachesisSpace.md),
        Row(
          spacing: LachesisSpace.md,
          children: <Widget>[
            Expanded(
              child: AppButton(label: 'Cancel', type: AppButtonType.outline, fullWidth: true, onPressed: widget.onCancel),
            ),
            Expanded(
              child: AppButton(
                label: widget.confirmLabel,
                fullWidth: true,
                onPressed: () => widget.onDone(TimeOfDay(hour: _h, minute: _m)),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
