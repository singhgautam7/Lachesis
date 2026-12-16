import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/providers.dart';
import '../../core/data/reminder_repository.dart';
import '../../core/model/enums.dart';
import '../../core/model/reminder.dart';
import '../../core/services/native_bridge.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/day.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/insets.dart';
import '../../shared/widgets/widgets.dart';
import '../help/guides.dart';
import '../../shared/widgets/lachesis_chip.dart'
    show kSelectedRadius, selectDuration;
import '../lock/lock_host.dart';

const _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _full = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

final _allowedProvider = FutureProvider.autoDispose<bool>(
  (ref) => NativeBridge.notificationsAllowed(),
);

String _ordinal(int n) => n == 31
    ? 'the last day'
    : 'the $n${n % 100 >= 11 && n % 100 <= 13 ? 'th' : const ['th', 'st', 'nd', 'rd', 'th', 'th', 'th', 'th', 'th', 'th'][n % 10]}';

String _timeText(int minute) =>
    formatTime(DateTime(2000, 1, 1, minute ~/ 60, minute % 60));

/// "Saturdays", "Every 14 days", "Monthly on the 5th".
String repeatText(Reminder r) {
  switch (r.repeat) {
    case ReminderRepeat.daily:
      return 'Every day';
    case ReminderRepeat.weekdays:
      return 'Weekdays';
    case ReminderRepeat.weekly:
      final on = [
        for (var i = 0; i < 7; i++)
          if ((r.weekdayMask >> i) & 1 == 1) _dayNames[i],
      ];
      if (on.length == 1) return '${_full[_dayNames.indexOf(on.first)]}s';
      return on.isEmpty ? 'Weekly' : on.join(', ');
    case ReminderRepeat.everyNDays:
      return r.interval == 1 ? 'Every day' : 'Every ${r.interval} days';
    case ReminderRepeat.monthly:
      return 'Monthly on ${_ordinal(r.dayOfMonth)}';
    case ReminderRepeat.once:
      return r.date == null ? 'Once' : 'Once, ${formatDay(r.date!)}';
    case ReminderRepeat.daysBefore:
      return '${r.daysBefore} days before${r.date == null ? '' : ' ${formatDay(r.date!)}'}';
  }
}

bool _on(Reminder r, DateTime d) {
  switch (r.repeat) {
    case ReminderRepeat.daily:
      return true;
    case ReminderRepeat.weekdays:
      return d.weekday <= 5;
    case ReminderRepeat.weekly:
      return (r.weekdayMask >> (d.weekday - 1)) & 1 == 1;
    case ReminderRepeat.everyNDays:
      final gap = daysBetweenDays(r.date ?? dayOf(r.createdAt), dayOf(d));
      return gap >= 0 && gap % (r.interval < 1 ? 1 : r.interval) == 0;
    case ReminderRepeat.monthly:
      return d.day == r.dayOfMonth ||
          (r.dayOfMonth > DateTime(d.year, d.month + 1, 0).day &&
              d.day == DateTime(d.year, d.month + 1, 0).day);
    case ReminderRepeat.once:
      return r.date == dayOf(d);
    case ReminderRepeat.daysBefore:
      return r.date != null && dayOf(d) == addDays(r.date!, -r.daysBefore);
  }
}

/// The next time [r] fires after [now], or null when it never will again.
DateTime? nextFire(Reminder r, DateTime now) {
  for (var i = 0; i < 400; i++) {
    final d = DateTime(
      now.year,
      now.month,
      now.day + i,
      r.minuteOfDay ~/ 60,
      r.minuteOfDay % 60,
    );
    if (d.isAfter(now) && _on(r, d)) return d;
  }
  return null;
}

class RemindersScreen extends ConsumerStatefulWidget {
  const RemindersScreen({required this.trackerId, super.key});

  final int trackerId;

  @override
  ConsumerState<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends ConsumerState<RemindersScreen> {
  ReminderRepository get _repo => ref.read(reminderRepositoryProvider);

  Future<void> _edit([Reminder? existing]) async {
    await showLachesisSheet<void>(
      context: context,
      title: existing == null ? 'New reminder' : 'Edit reminder',
      builder: (sheet) => _ReminderSheet(
        existing: existing,
        trackerId: widget.trackerId,
        onSave: (r) {
          Navigator.of(sheet).pop();
          _save(r);
        },
        onDelete: existing == null
            ? null
            : () {
                Navigator.of(sheet).pop();
                _delete(existing);
              },
      ),
    );
  }

  Future<void> _save(Reminder r) async {
    await _repo.save(r);
    // The first saved reminder is the only moment Lachesis asks.
    if (!mounted ||
        await _repo.count() != 1 ||
        await NativeBridge.notificationsAllowed() ||
        !mounted) {
      return;
    }
    final go = await showLachesisDialog<bool>(
      context: context,
      title: 'Allow notifications?',
      message:
          'Android needs your permission to show the reminders you add. Lachesis sends nothing else: no tips, no streak nags.',
      actions: (d) => [
        AppButton(
          label: 'Not now',
          type: AppButtonType.text,
          compact: true,
          onPressed: () => Navigator.of(d).pop(false),
        ),
        AppButton(
          label: 'Continue',
          compact: true,
          onPressed: () => Navigator.of(d).pop(true),
        ),
      ],
    );
    if (go == true) await holdLock(NativeBridge.requestNotifications);
    ref.invalidate(_allowedProvider);
  }

  Future<void> _delete(Reminder r) async {
    final repo = _repo; // the page may be closed before Undo is tapped
    await repo.delete(r.id);
    if (!mounted) return;
    final undo = await showLachesisSnackBar(
      context,
      'Reminder deleted',
      actionLabel: 'Undo',
      onAction: () {},
    );
    if (!undo) return;
    await repo.save(
      Reminder()
        ..trackerId = r.trackerId
        ..entryId = r.entryId
        ..minuteOfDay = r.minuteOfDay
        ..repeat = r.repeat
        ..weekdayMask = r.weekdayMask
        ..interval = r.interval
        ..dayOfMonth = r.dayOfMonth
        ..date = r.date
        ..daysBefore = r.daysBefore
        ..message = r.message
        ..isEnabled = r.isEnabled,
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final id = widget.trackerId;
    final list = ref.watch(remindersProvider(id)).valueOrNull;
    final unlocked = ref.watch(trackerUnlockedProvider(id));
    final name = unlocked
        ? ref.watch(trackerProvider(id).select((t) => t.valueOrNull?.name))
        : null;
    final allowed = ref.watch(_allowedProvider).valueOrNull ?? true;
    final now = DateTime.now();
    return LachesisScaffold(
      header: LachesisHeader(
        title: 'Reminders',
        subtitle: name,
        onBack: () => Navigator.of(context).maybePop(),
        actions: [
          AppIconButton(
            icon: Icons.add_rounded,
            semanticLabel: 'Add reminder',
            onPressed: _edit,
          ),
          const OverflowButton(help: remindersGuide),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          LachesisScaffold.sliverGap(),
          if (list == null)
            const SliverPadding(
              padding: EdgeInsets.symmetric(
                horizontal: LachesisSpace.screenMargin,
              ),
              sliver: SliverToBoxAdapter(
                child: Skeleton(height: 72, radius: LachesisShape.card),
              ),
            )
          else if (list.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(
                icon: Icons.notifications_off_outlined,
                title: 'No reminders',
                message:
                    'Lachesis never schedules anything by itself. “Due in 3 days” is a prediction you see in the app; add a reminder if you want a notification.',
                actionLabel: 'Add reminder',
                onAction: _edit,
                bottomPadding: navBarBottomPadding(context),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.symmetric(
                horizontal: LachesisSpace.screenMargin,
              ),
              sliver: SliverList.list(
                children: [
                  if (!allowed) ...[
                    LachesisCard(
                      color: s.surfaceContainerHigh,
                      child: Row(
                        children: [
                          Icon(
                            Icons.notifications_off_outlined,
                            color: s.onSurfaceVariant,
                          ),
                          const SizedBox(width: LachesisSpace.md),
                          Expanded(
                            child: Text(
                              'Notifications are off, so these will not show.',
                              style: LachesisType.bodySmall.copyWith(
                                color: s.onSurface,
                              ),
                            ),
                          ),
                          AppButton(
                            label: 'Settings',
                            compact: true,
                            type: AppButtonType.tonal,
                            onPressed: () async {
                              await holdLock(NativeBridge.openReminderSound);
                              ref.invalidate(_allowedProvider);
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: LachesisSpace.cardGap),
                  ],
                  LachesisGroup(
                    children: [
                      for (final r in list)
                        _ReminderRow(
                          r: r,
                          now: now,
                          onTap: () => _edit(r),
                          onToggle: (v) => _repo.setEnabled(r.id, v),
                        ),
                    ],
                  ),
                  const SizedBox(height: LachesisSpace.cardGap),
                  Text(
                    'Only the reminders you add here are scheduled. Predictions stay in the app.',
                    style: LachesisType.caption.copyWith(
                      color: s.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          SliverToBoxAdapter(
            child: SizedBox(
              height: list == null || list.isNotEmpty
                  ? navBarBottomPadding(context)
                  : 0,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReminderRow extends StatelessWidget {
  const _ReminderRow({
    required this.r,
    required this.now,
    required this.onTap,
    required this.onToggle,
  });

  final Reminder r;
  final DateTime now;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final next = r.isEnabled ? nextFire(r, now) : null;
    // Already fired: shown off, and switching it on asks for a new date.
    final done = r.isEnabled && r.repeat == ReminderRepeat.once && next == null;
    final on = r.isEnabled && !done;
    final msg = r.message.isEmpty ? '' : ' · “${r.message}”';
    return LachesisRow(
      title: _timeText(r.minuteOfDay),
      titleColor: on ? null : s.onSurfaceVariant,
      subtitle:
          '${repeatText(r)}$msg${next == null ? (done ? '\nDone' : '') : '\nNext ${formatDay(dayOf(next), weekday: true, year: false)}, ${formatTime(next)}'}',
      trailing: Switch(value: on, onChanged: done ? (_) => onTap() : onToggle),
      onTap: onTap,
    );
  }
}

class _ReminderSheet extends StatefulWidget {
  const _ReminderSheet({
    required this.existing,
    required this.trackerId,
    required this.onSave,
    required this.onDelete,
  });

  final Reminder? existing;
  final int trackerId;
  final ValueChanged<Reminder> onSave;
  final VoidCallback? onDelete;

  @override
  State<_ReminderSheet> createState() => _ReminderSheetState();
}

class _ReminderSheetState extends State<_ReminderSheet> {
  late int _minute = widget.existing?.minuteOfDay ?? 9 * 60;
  late ReminderRepeat _repeat = widget.existing?.repeat ?? ReminderRepeat.daily;
  late int _mask =
      widget.existing?.weekdayMask ?? 1 << (DateTime.now().weekday - 1);
  late int? _date = widget.existing?.date;
  late final _interval = TextEditingController(
    text: '${widget.existing?.interval ?? 2}',
  );
  late final _dom = TextEditingController(
    text: '${widget.existing?.dayOfMonth ?? DateTime.now().day}',
  );
  late final _before = TextEditingController(
    text: '${widget.existing?.daysBefore ?? 30}',
  );
  late final _message = TextEditingController(
    text: widget.existing?.message ?? '',
  );

  @override
  void dispose() {
    for (final c in [_interval, _dom, _before, _message]) {
      c.dispose();
    }
    super.dispose();
  }

  int _num(TextEditingController c, int lo, int hi, int fallback) =>
      (int.tryParse(c.text) ?? fallback).clamp(lo, hi);

  Future<void> _pickTime() async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _minute ~/ 60, minute: _minute % 60),
    );
    if (t != null) setState(() => _minute = t.hour * 60 + t.minute);
  }

  Future<void> _pickDate() async {
    final d = await showDatePickerSheet(
      context,
      initial: _date == null
          ? DateTime.now().add(const Duration(days: 1))
          : dateOfDay(_date!),
    );
    if (d != null) setState(() => _date = dayOf(d));
  }

  bool get _needsDate =>
      _repeat == ReminderRepeat.once || _repeat == ReminderRepeat.daysBefore;
  bool get _valid => !(_repeat == ReminderRepeat.weekly && _mask == 0);

  void _save() {
    final r = widget.existing ?? Reminder();
    r
      ..trackerId = widget.trackerId
      ..minuteOfDay = _minute
      ..repeat = _repeat
      ..weekdayMask = _repeat == ReminderRepeat.weekly ? _mask : 0
      ..interval = _num(_interval, 1, 365, 2)
      ..dayOfMonth = _num(_dom, 1, 31, 1)
      ..daysBefore = _num(_before, 0, 365, 30)
      ..date = _repeat == ReminderRepeat.everyNDays
          ? (r.date ?? dayOf(DateTime.now()))
          : _needsDate
          ? (_date ?? dayOf(DateTime.now().add(const Duration(days: 1))))
          : null
      ..message = _message.text.trim();
    widget.onSave(r);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PickerField(
          label: 'Time',
          value: _timeText(_minute),
          icon: Icons.schedule_rounded,
          onTap: _pickTime,
        ),
        const SizedBox(height: LachesisSpace.lg),
        const SectionHeader(label: 'Repeat'),
        _Clamped(
          child: Wrap(
            spacing: LachesisSpace.sm,
            runSpacing: LachesisSpace.sm,
            children: [
              for (final v in ReminderRepeat.values)
                LachesisChip(
                  label: v == ReminderRepeat.daysBefore
                      ? 'Days before'
                      : v.label,
                  selected: v == _repeat,
                  onTap: () => setState(() => _repeat = v),
                ),
            ],
          ),
        ),
        const SizedBox(height: LachesisSpace.lg),
        if (_repeat == ReminderRepeat.weekly) ...[
          const SectionHeader(label: 'On'),
          Row(
            children: [
              for (var i = 0; i < 7; i++) ...[
                if (i > 0) const SizedBox(width: LachesisSpace.xs),
                Expanded(
                  child: _DayPill(
                    letter: _dayNames[i][0],
                    label: _dayNames[i],
                    on: (_mask >> i) & 1 == 1,
                    onTap: () => setState(() => _mask ^= 1 << i),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: LachesisSpace.lg),
        ],
        if (_repeat == ReminderRepeat.everyNDays) ...[
          LachesisField(
            label: 'Every',
            unit: 'days',
            controller: _interval,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
          const SizedBox(height: LachesisSpace.lg),
        ],
        if (_repeat == ReminderRepeat.monthly) ...[
          LachesisField(
            label: 'Day of the month',
            controller: _dom,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
          const SizedBox(height: LachesisSpace.lg),
        ],
        if (_repeat == ReminderRepeat.daysBefore) ...[
          LachesisField(
            label: 'Days before',
            unit: 'days',
            controller: _before,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          ),
          const SizedBox(height: LachesisSpace.lg),
        ],
        if (_needsDate) ...[
          PickerField(
            label: _repeat == ReminderRepeat.once
                ? 'Date'
                : 'Date it counts down to',
            value: _date == null ? null : formatDay(_date!),
            placeholder: 'Pick a date',
            icon: Icons.event_rounded,
            onTap: _pickDate,
          ),
          const SizedBox(height: LachesisSpace.lg),
        ],
        LachesisField(
          label: 'Message',
          hint: 'Optional',
          controller: _message,
          textInputAction: TextInputAction.done,
        ),
        const SizedBox(height: LachesisSpace.xl),
        AppButton(
          label: 'Save reminder',
          fullWidth: true,
          onPressed: _valid ? _save : null,
        ),
        if (widget.onDelete != null) ...[
          const SizedBox(height: LachesisSpace.sm),
          AppButton(
            label: 'Delete',
            type: AppButtonType.text,
            fullWidth: true,
            onPressed: widget.onDelete,
          ),
        ],
        SizedBox(height: systemNavBarInset(context) + LachesisSpace.lg),
      ],
    );
  }
}

class _DayPill extends StatelessWidget {
  const _DayPill({
    required this.letter,
    required this.label,
    required this.on,
    required this.onTap,
  });

  final String letter, label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: on,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: AnimatedContainer(
          duration: selectDuration(LachesisMotion.levelOf(context)),
          height: 40,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: on ? s.primary : s.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(
              on ? kSelectedRadius : LachesisShape.full,
            ),
          ),
          child: Text(
            letter,
            style: LachesisType.titleSmall.copyWith(
              color: on ? s.onPrimary : s.onSurfaceVariant,
            ),
          ),
        ),
      ),
    );
  }
}

/// Chips at the largest text size would be wider than the screen: cap their scaling.
class _Clamped extends StatelessWidget {
  const _Clamped({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.withClampedTextScaling(maxScaleFactor: 1.4, child: child);
}
