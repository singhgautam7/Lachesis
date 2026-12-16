import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/motion/motion.dart';
import '../../core/theme/app_theme.dart';
import 'app_button.dart';
import 'app_icon_button.dart';
import 'lachesis_sheet.dart';

/// A month grid in a sheet (Monday first). Returns the picked day as a local
/// date at midnight, or null when cancelled. Days outside [first] and [last]
/// are off. [today] is for tests.
Future<DateTime?> showDatePickerSheet(
  BuildContext context, {
  DateTime? initial,
  DateTime? first,
  DateTime? last,
  String title = 'Date',
  String? note,
  DateTime? today,
}) {
  final DateTime now = today ?? DateTime.now();
  final DateTime t = DateTime(now.year, now.month, now.day);
  return showLachesisSheet<DateTime>(
    context: context,
    title: title,
    showClose: false,
    builder: (BuildContext ctx) => DateGrid(
      initial: initial == null ? t : DateTime(initial.year, initial.month, initial.day),
      first: first == null ? null : DateTime(first.year, first.month, first.day),
      last: last == null ? null : DateTime(last.year, last.month, last.day),
      today: t,
      note: note,
      onCancel: () => Navigator.of(ctx).pop(),
      onPick: (DateTime d) => Navigator.of(ctx).pop(d),
    ),
  );
}

/// The month grid and its Cancel / pick buttons.
class DateGrid extends StatefulWidget {
  const DateGrid({
    required this.initial,
    required this.today,
    required this.onPick,
    required this.onCancel,
    this.first,
    this.last,
    this.note,
    super.key,
  });

  final DateTime initial;
  final DateTime today;
  final DateTime? first;
  final DateTime? last;
  final String? note;
  final ValueChanged<DateTime> onPick;
  final VoidCallback onCancel;

  @override
  State<DateGrid> createState() => _DateGridState();
}

class _DateGridState extends State<DateGrid> {
  late DateTime _sel = widget.initial;
  late DateTime _month = DateTime(widget.initial.year, widget.initial.month);

  bool _ok(DateTime d) => (widget.first == null || !d.isBefore(widget.first!)) && (widget.last == null || !d.isAfter(widget.last!));

  bool get _canPrev =>
      widget.first == null || DateTime(_month.year, _month.month).isAfter(DateTime(widget.first!.year, widget.first!.month));
  bool get _canNext => widget.last == null || DateTime(_month.year, _month.month).isBefore(DateTime(widget.last!.year, widget.last!.month));

  void _go(int by) => setState(() => _month = DateTime(_month.year, _month.month + by));

  @override
  Widget build(BuildContext context) {
    final ColorScheme c = Theme.of(context).colorScheme;
    final int lead = DateTime(_month.year, _month.month).weekday - 1;
    final int days = DateTime(_month.year, _month.month + 1, 0).day;
    final bool off = LachesisMotion.levelOf(context) == MotionLevel.off;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: Semantics(
                liveRegion: true,
                child: Text(DateFormat('MMMM y').format(_month), style: LachesisType.title.copyWith(color: c.onSurface)),
              ),
            ),
            AppIconButton(
              icon: Icons.chevron_left_rounded,
              kind: AppIconButtonKind.plain,
              semanticLabel: 'Previous month',
              onPressed: _canPrev ? () => _go(-1) : null,
            ),
            AppIconButton(
              icon: Icons.chevron_right_rounded,
              kind: AppIconButtonKind.plain,
              semanticLabel: 'Next month',
              onPressed: _canNext ? () => _go(1) : null,
            ),
          ],
        ),
        const SizedBox(height: LachesisSpace.xs),
        Row(
          children: <Widget>[
            for (final String d in const <String>['M', 'T', 'W', 'T', 'F', 'S', 'S'])
              Expanded(
                child: ExcludeSemantics(
                  child: Center(
                    child: Text(
                      d,
                      style: LachesisType.small.copyWith(fontWeight: FontWeight.w500, color: c.onSurfaceVariant),
                    ),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: LachesisSpace.xs),
        for (int row = 0; row < ((lead + days + 6) ~/ 7); row++)
          Row(
            children: <Widget>[for (int col = 0; col < 7; col++) Expanded(child: _cell(context, c, row * 7 + col - lead + 1, days, off))],
          ),
        if (widget.note != null) ...<Widget>[
          const SizedBox(height: LachesisSpace.md),
          Text(widget.note!, style: LachesisType.caption.copyWith(color: c.onSurfaceVariant)),
        ],
        const SizedBox(height: LachesisSpace.lg),
        Row(
          spacing: LachesisSpace.md,
          children: <Widget>[
            Expanded(
              child: AppButton(label: 'Cancel', type: AppButtonType.outline, fullWidth: true, onPressed: widget.onCancel),
            ),
            Expanded(
              child: AppButton(
                label: DateFormat('EEE d MMM').format(_sel),
                fullWidth: true,
                onPressed: _ok(_sel) ? () => widget.onPick(_sel) : null,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _cell(BuildContext context, ColorScheme c, int day, int days, bool off) {
    if (day < 1 || day > days) return const SizedBox(height: 48);
    final DateTime d = DateTime(_month.year, _month.month, day);
    final bool sel = d == _sel, today = d == widget.today, ok = _ok(d);
    final Color fg = sel ? c.onPrimary : (!ok ? c.outline : (today ? c.primary : c.onSurface));
    return Semantics(
      button: true,
      selected: sel,
      enabled: ok,
      label: DateFormat('EEEE d MMMM y').format(d),
      excludeSemantics: true,
      onTap: ok ? () => setState(() => _sel = d) : null,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: ok ? () => setState(() => _sel = d) : null,
        child: SizedBox(
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: off ? Duration.zero : LachesisMotion.fxFast,
              curve: LachesisMotion.curveEffects,
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: sel ? c.primary : c.primary.withValues(alpha: 0),
                borderRadius: BorderRadius.circular(sel ? LachesisShape.medium : 20),
                border: today && !sel ? Border.all(color: c.primary) : null,
              ),
              child: Text(
                '$day',
                style: LachesisType.bodySmall.copyWith(fontWeight: FontWeight.w500, color: fg),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
