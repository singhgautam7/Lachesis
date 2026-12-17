import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/providers.dart';
import '../../core/data/summary.dart';
import '../../core/data/timeline.dart';
import '../../core/model/entry.dart';
import '../../core/model/enums.dart';
import '../../core/model/tracker.dart';
import '../../core/motion/motion.dart';
import '../../core/services/settings.dart';
import '../../core/theme/colors.dart';
import '../../core/theme/tokens.dart';
import '../../core/theme/typography.dart';
import '../../core/utils/day.dart';
import '../../core/utils/entry_note.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/insets.dart';
import '../../shared/widgets/widgets.dart';
import '../help/guides.dart';
import '../home/home_providers.dart';

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];
const _firstYear = 2000;
const _cellH = 44.0;
const _gridH = 20 + 6 * (_cellH + 4);

int _idx(int ym) => (ym ~/ 100 - _firstYear) * 12 + ym % 100 - 1;
int _ym(int i) => (_firstYear + i ~/ 12) * 100 + i % 12 + 1;

/// Open trackers only: a locked tracker never shows up in the calendar's filter or marks.
final _openTrackersProvider = Provider<List<Tracker>>((ref) {
  final list = ref.watch(trackersProvider).valueOrNull ?? const <Tracker>[];
  return [
    for (final t in list)
      if (!t.isLocked) t,
  ];
});

class CalendarScreen extends ConsumerStatefulWidget {
  const CalendarScreen({super.key});

  @override
  ConsumerState<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends ConsumerState<CalendarScreen> {
  late final PageController _page = PageController(
    initialPage: _idx(ref.read(todayProvider) ~/ 100),
  );
  late int _cur = _idx(ref.read(todayProvider) ~/ 100);
  late int _sel = ref.read(todayProvider);
  int _view = 0;
  bool _timelineSeen = false;
  String? _cat;
  Timer? _settle;

  @override
  void dispose() {
    _settle?.cancel();
    _page.dispose();
    super.dispose();
  }

  void _changed(int i) {
    final ym = _ym(i), today = ref.read(todayProvider);
    setState(() {
      _cur = i;
      _sel = ym == today ~/ 100 ? today : ym * 100 + 1;
    });
    _settle?.cancel();
    // Neighbours load once the page has stopped moving.
    _settle = Timer(const Duration(milliseconds: 250), () {
      if (!mounted) return;
      ref.read(monthProvider(_ym(i - 1)));
      ref.read(monthProvider(_ym(i + 1)));
    });
  }

  void _go(int i) {
    if (!_page.hasClients) return;
    if (LachesisMotion.levelOf(context) == MotionLevel.off) {
      _page.jumpToPage(i);
    } else {
      _page.animateToPage(
        i,
        duration: LachesisMotion.of(context, const Duration(milliseconds: 300)),
        curve: LachesisMotion.decelerate,
      );
    }
  }

  void _today() {
    final today = ref.read(todayProvider);
    setState(() => _sel = today);
    _go(_idx(today ~/ 100));
  }

  Future<void> _jump() async {
    final d = await showDatePickerSheet(
      context,
      initial: dateOfDay(_sel),
      title: 'Jump to',
    );
    if (d == null || !mounted) return;
    final day = dayOf(d);
    setState(() {
      _sel = day;
      _view = 0;
    });
    _go(_idx(day ~/ 100));
  }

  void _openDay(int day, Set<int>? ids, List<Tracker> candidates) {
    setState(() => _sel = day);
    final d = dateOfDay(day);
    showLachesisSheet<void>(
      context: context,
      title: '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}',
      builder: (sheet) => _DaySheet(
        day: day,
        ids: ids,
        candidates: candidates,
        onLog: (id) {
          Navigator.of(sheet).pop();
          context.push('/tracker/$id/log?day=$day');
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final today = ref.watch(todayProvider);
    final ym = _ym(_cur);
    final trackers = ref.watch(_openTrackersProvider);
    final cats = <String>{for (final t in trackers) t.category}.toList();
    final cat = cats.contains(_cat) ? _cat : null;
    final inCat = [
      for (final t in trackers)
        if (cat == null || t.category == cat) t,
    ];
    final ids = cat == null ? null : {for (final t in inCat) t.id};

    // TickerMode goes inside: outside, it would freeze the fade itself half way.
    Widget fade(bool visible, int dir, Widget child) => IgnorePointer(
      ignoring: !visible,
      child: AnimatedOpacity(
        opacity: visible ? 1 : 0,
        duration: LachesisMotion.of(context, LachesisMotion.fxDefault),
        curve: LachesisMotion.curveEffects,
        child: AnimatedSlide(
          offset: visible ? Offset.zero : Offset(.04 * dir, 0),
          duration: LachesisMotion.of(context, LachesisMotion.fxDefault),
          curve: LachesisMotion.curveEffects,
          child: TickerMode(enabled: visible, child: child),
        ),
      ),
    );

    final month = CustomScrollView(
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            LachesisSpace.screenMargin,
            LachesisSpace.xs,
            LachesisSpace.screenMargin,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    '${_months[ym % 100 - 1]} ${ym ~/ 100}',
                    style: LachesisType.title.copyWith(
                      fontSize: 18,
                      color: s.onSurface,
                    ),
                  ),
                ),
                AppIconButton(
                  icon: Icons.chevron_left_rounded,
                  semanticLabel: 'Previous month',
                  kind: AppIconButtonKind.plain,
                  onPressed: () => _go(_cur - 1),
                ),
                AppIconButton(
                  icon: Icons.chevron_right_rounded,
                  semanticLabel: 'Next month',
                  kind: AppIconButtonKind.plain,
                  onPressed: () => _go(_cur + 1),
                ),
              ],
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: RepaintBoundary(
            child: SizedBox(
              height: _gridH,
              child: PageView.builder(
                controller: _page,
                onPageChanged: _changed,
                itemBuilder: (_, i) => _MonthGrid(
                  ym: _ym(i),
                  ids: ids,
                  selected: _sel,
                  today: today,
                  onPick: (d) => _openDay(d, ids, inCat),
                ),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            LachesisSpace.screenMargin,
            LachesisSpace.lg,
            LachesisSpace.screenMargin,
            0,
          ),
          sliver: SliverToBoxAdapter(
            child: StaggeredEntrance(
              index: 1,
              child: _Legend(ym: ym, ids: ids, onToday: _today),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: SizedBox(height: navBarBottomPadding(context)),
        ),
      ],
    );

    return LachesisScaffold(
      header: LachesisHeader(
        title: 'Calendar',
        actions: [
          AppIconButton(
            icon: Icons.today_rounded,
            semanticLabel: 'Today',
            onPressed: () {
              setState(() => _view = 0);
              _today();
            },
          ),
          OverflowButton(help: calendarGuide, items: [
            LachesisMenuEntry(value: _jump, label: 'Jump to a month', icon: Icons.calendar_month_rounded),
          ]),
        ],
      ),
      body: Column(
          children: [
            LachesisScaffold.gap(),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: LachesisSpace.screenMargin,
              ),
              child: SegmentedToggle<int>(
                options: const [(0, 'Month'), (1, 'Timeline')],
                selected: _view,
                onChanged: (v) => setState(() {
                  _view = v;
                  _timelineSeen |= v == 1;
                }),
              ),
            ),
            if (cats.length > 1)
              Padding(
                padding: const EdgeInsets.only(top: LachesisSpace.md),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(
                    horizontal: LachesisSpace.screenMargin,
                  ),
                  child: Row(
                    children: [
                      LachesisChip(
                        label: 'All trackers',
                        selected: cat == null,
                        onTap: () => setState(() => _cat = null),
                      ),
                      for (final c in cats) ...[
                        const SizedBox(width: LachesisSpace.sm),
                        LachesisChip(
                          label: c,
                          selected: cat == c,
                          onTap: () => setState(() => _cat = c),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            Expanded(
              child: Stack(
                children: [
                  fade(_view == 0, -1, month),
                  if (_timelineSeen)
                    fade(_view == 1, 1, _Timeline(ids: ids, today: today)),
                ],
              ),
            ),
          ],
      ),
    );
  }
}

class _MonthGrid extends ConsumerWidget {
  const _MonthGrid({
    required this.ym,
    required this.ids,
    required this.selected,
    required this.today,
    required this.onPick,
  });

  final int ym, today, selected;
  final Set<int>? ids;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Theme.of(context).colorScheme;
    final data = ref.watch(monthProvider(ym)).valueOrNull;
    final map = ref.watch(trackerMapProvider);
    final colors = context.colors;
    final ts = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.3);
    final y = ym ~/ 100, m = ym % 100;
    final lead = DateTime(y, m, 1).weekday - 1;
    final count = DateTime(y, m + 1, 0).day;
    final label = LachesisType.small.copyWith(
      fontWeight: FontWeight.w500,
      color: s.onSurfaceVariant,
    );

    Widget cell(int d) {
      final day = ym * 100 + d;
      final marked = [
        for (final id in data?.marks[day]?.trackerIds ?? const <int>[])
          if (ids == null || ids!.contains(id)) id,
      ];
      final h = marked.length.clamp(0, 4);
      final (bg, on) = dayShade(s, h);
      final locked = ids == null && (data?.lockedDays.contains(day) ?? false);
      return Semantics(
        button: true,
        selected: day == selected,
        label: '$d ${_months[m - 1]}${h > 0 ? ', $h entries' : ''}',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onPick(day),
          child: Container(
            height: _cellH,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: LachesisShape.smallR,
              border: day == selected
                  ? Border.all(color: s.onSurface, width: 2)
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$d',
                  textScaler: ts,
                  style: LachesisType.caption.copyWith(
                    fontWeight: day == today
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: on,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                SizedBox(
                  height: 8,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      for (final id in marked.take(3))
                        Container(
                          width: 4,
                          height: 4,
                          margin: const EdgeInsets.symmetric(horizontal: 1),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: h >= 3
                                ? on
                                : colors.tile(map[id]?.color ?? 'blue').$2,
                          ),
                        ),
                      if (locked) Icon(Icons.lock_rounded, size: 8, color: on),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        LachesisSpace.screenMargin,
        LachesisSpace.sm,
        LachesisSpace.screenMargin,
        0,
      ),
      child: Column(
        children: [
          SizedBox(
            height: 12,
            child: Row(
              children: [
                for (final d in 'MTWTFSS'.split(''))
                  Expanded(
                    child: Center(child: Text(d, style: label)),
                  ),
              ],
            ),
          ),
          for (var r = 0; r < 6; r++)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  for (var c = 0; c < 7; c++) ...[
                    if (c > 0) const SizedBox(width: 4),
                    Expanded(
                      child: () {
                        final d = r * 7 + c - lead + 1;
                        return d < 1 || d > count
                            ? const SizedBox(height: _cellH)
                            : cell(d);
                      }(),
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Under the grid: who is on it and the heat scale, or a line when the month is empty.
class _Legend extends ConsumerWidget {
  const _Legend({required this.ym, required this.ids, required this.onToday});

  final int ym;
  final Set<int>? ids;
  final VoidCallback onToday;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Theme.of(context).colorScheme;
    final data = ref.watch(monthProvider(ym)).valueOrNull;
    final map = ref.watch(trackerMapProvider);
    final present = <int>{
      for (final m in data?.marks.values ?? const <DayMark>[])
        for (final id in m.trackerIds)
          if (ids == null || ids!.contains(id)) id,
    }.where((id) => map[id] != null).take(4).toList();
    final small = LachesisType.small.copyWith(color: s.onSurfaceVariant);
    if (present.isEmpty) {
      return Column(
        children: [
          Text(
            'Nothing logged this month yet.',
            textAlign: TextAlign.center,
            style: LachesisType.bodySmall.copyWith(color: s.onSurfaceVariant),
          ),
          AppButton(
            label: 'Go to today',
            type: AppButtonType.text,
            compact: true,
            onPressed: onToday,
          ),
        ],
      );
    }
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: LachesisSpace.lg,
          runSpacing: LachesisSpace.xs,
          children: [
            for (final id in present)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colors.tile(map[id]!.color).$2,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(map[id]!.name, style: small),
                ],
              ),
          ],
        ),
        const SizedBox(height: LachesisSpace.md),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text('Fewer', style: small),
            for (var h = 1; h <= 4; h++)
              Container(
                width: 16,
                height: 16,
                margin: const EdgeInsets.only(left: LachesisSpace.sm),
                decoration: BoxDecoration(
                  color: dayShade(s, h).$1,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            const SizedBox(width: LachesisSpace.sm),
            Text('More entries', style: small),
          ],
        ),
      ],
    );
  }
}

class _DaySheet extends ConsumerWidget {
  const _DaySheet({
    required this.day,
    required this.ids,
    required this.candidates,
    required this.onLog,
  });

  final int day;
  final Set<int>? ids;
  final List<Tracker> candidates;
  final ValueChanged<int> onLog;

  Future<void> _log(BuildContext context) async {
    if (candidates.length == 1) return onLog(candidates.first.id);
    final id = await showLachesisSheet<int>(
      context: context,
      title: 'Log for ${formatDay(day, weekday: true, year: false)}',
      builder: (sheet) => LachesisGroup(
        children: [
          for (final t in candidates)
            LachesisRow(
              tile: (icon: t.icon, color: t.color),
              title: t.name,
              subtitle: t.kind.label,
              onTap: () => Navigator.of(sheet).pop(t.id),
            ),
        ],
      ),
    );
    if (id != null) onLog(id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Theme.of(context).colorScheme;
    final all =
        ref.watch(dayEntriesProvider(day)).valueOrNull ?? const <Entry>[];
    final map = ref.watch(trackerMapProvider);
    final lockedHere =
        ids == null &&
        (ref.watch(
              monthProvider(
                day ~/ 100,
              ).select((m) => m.valueOrNull?.lockedDays.contains(day)),
            ) ??
            false);
    final entries = [
      for (final e in all)
        if ((ids == null || ids!.contains(e.trackerId)) &&
            map[e.trackerId] != null)
          e,
    ];
    // Counter taps of one tracker become one row.
    final rows = <Widget>[];
    final seen = <int>{};
    for (final e in entries) {
      final t = map[e.trackerId]!;
      if (t.kind == TrackerKind.counter) {
        if (!seen.add(t.id)) continue;
        final sum = entries
            .where((x) => x.trackerId == t.id)
            .fold<int>(0, (a, x) => a + (x.amount ?? 1));
        rows.add(
          LachesisRow(
            tile: (icon: t.icon, color: t.color),
            title: t.name,
            subtitle: '$sum through the day',
            chevron: true,
            onTap: () => context.push('/tracker/${t.id}'),
          ),
        );
      } else {
        rows.add(_EntryRow(entry: e, tracker: t));
      }
    }
    if (lockedHere) {
      rows.add(
        const LachesisRow(
          leading: Icon(Icons.lock_rounded, size: 20),
          title: 'Locked',
          subtitle: 'A locked tracker has an entry',
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          rows.isEmpty
              ? 'Nothing logged'
              : '${rows.length} ${rows.length == 1 ? 'entry' : 'entries'}',
          style: LachesisType.bodySmall.copyWith(color: s.onSurfaceVariant),
        ),
        const SizedBox(height: LachesisSpace.md),
        if (rows.isNotEmpty) ...[
          LachesisGroup(children: rows),
          const SizedBox(height: LachesisSpace.md),
        ],
        if (candidates.isNotEmpty)
          AppButton(
            label: 'Log for this day',
            icon: Icons.add_rounded,
            type: AppButtonType.tonal,
            medium: true,
            fullWidth: true,
            onPressed: () => _log(context),
          ),
        SizedBox(height: systemNavBarInset(context) + LachesisSpace.lg),
      ],
    );
  }
}

/// Up to two non-empty values, not the notes: a note icon says it is there.
String _summary(Entry entry, List<dynamic> fields, dynamic sys) {
  final parts = <String>[];
  for (final v in entry.values) {
    if (v.isEmpty || parts.length > 1) continue;
    for (final f in fields) {
      if (f.fieldNo == v.fieldNo && f.type != FieldType.longNote) {
        final t = formatFieldValue(f, v, sys);
        if (t.isNotEmpty) parts.add(t);
      }
    }
  }
  return parts.join(' · ');
}

class _EntryRow extends ConsumerWidget {
  const _EntryRow({required this.entry, required this.tracker});

  final Entry entry;
  final Tracker tracker;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fields =
        ref.watch(fieldsProvider(tracker.id)).valueOrNull ?? const [];
    final text = _summary(entry, fields, ref.watch(unitSystemProvider));
    final photos = ref.watch(photoCountsProvider.select((a) => a.valueOrNull?[entry.id] ?? 0));
    return LachesisRow(
      tile: (icon: tracker.icon, color: tracker.color),
      title: tracker.name,
      subtitle: [
        formatTime(entry.timestamp),
        if (text.isNotEmpty) text,
      ].join(' · '),
      trailing: entryMarks(context, photos: photos, note: hasNote(fields.cast(), entry)),
      chevron: true,
      onTap: () => context.push('/tracker/${tracker.id}/entry/${entry.id}'),
    );
  }
}

/// Newest first, a thread per day, paged 40 entries at a time. Brass only on the latest knot.
class _Timeline extends ConsumerStatefulWidget {
  const _Timeline({required this.ids, required this.today});

  final Set<int>? ids;
  final int today;

  @override
  ConsumerState<_Timeline> createState() => _TimelineState();
}

class _TimelineState extends ConsumerState<_Timeline> {
  final _raw = <Entry>[];
  var _pages = 0;
  var _loading = false;
  var _done = false;

  @override
  void initState() {
    super.initState();
    _more();
  }

  Future<void> _more() async {
    if (_loading || _done) return;
    _loading = true;
    final page = await ref.read(timelinePageProvider(_pages).future);
    if (!mounted) return;
    setState(() {
      _raw.addAll(page);
      _pages++;
      _done = page.length < timelinePageSize;
      _loading = false;
    });
  }

  /// An entry changed somewhere: refetch what is loaded.
  Future<void> _reload() async {
    final n = _pages == 0 ? 1 : _pages;
    final fresh = <Entry>[];
    for (var p = 0; p < n; p++) {
      fresh.addAll(await ref.read(timelinePageProvider(p).future));
    }
    if (!mounted) return;
    setState(() {
      _raw
        ..clear()
        ..addAll(fresh);
      _pages = n;
      _done = fresh.length < n * timelinePageSize;
    });
  }

  String _heading(int day) {
    final base = formatDay(
      day,
      weekday: true,
      year: day ~/ 10000 != widget.today ~/ 10000,
    );
    return day == widget.today
        ? 'Today · $base'
        : day == addDays(widget.today, -1)
        ? 'Yesterday · $base'
        : base;
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    ref.listen(dayEntriesProvider(widget.today), (_, _) => _reload());
    final map = ref.watch(trackerMapProvider);
    final groups = <List<Entry>>[];
    for (final e in _raw) {
      if ((widget.ids != null && !widget.ids!.contains(e.trackerId)) ||
          map[e.trackerId] == null) {
        continue;
      }
      if (groups.isNotEmpty && groups.last.first.day == e.day) {
        groups.last.add(e);
      } else {
        groups.add([e]);
      }
    }
    if (groups.isEmpty) {
      return _done
          ? EmptyState(
              title: 'Nothing logged yet',
              message: 'Entries show up here, newest first.',
              bottomPadding: navBarBottomPadding(context),
            )
          : const SizedBox.shrink();
    }
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(
        LachesisSpace.screenMargin,
        LachesisSpace.lg,
        LachesisSpace.screenMargin,
        navBarBottomPadding(context),
      ),
      itemCount: groups.length + (_done ? 0 : 1),
      itemBuilder: (context, i) {
        if (i >= groups.length) {
          _more();
          return const Padding(
            padding: EdgeInsets.all(LachesisSpace.lg),
            child: Skeleton(height: 48),
          );
        }
        if (i >= groups.length - 2) {
          _more();
        }
        final g = groups[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: LachesisSpace.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(label: _heading(g.first.day)),
              for (var k = 0; k < g.length; k++)
                ThreadTimelineItem(
                  first: k == 0,
                  last: k == g.length - 1,
                  current: i == 0 && k == 0,
                  color: s.outlineVariant,
                  child: _TimelineItem(
                    entry: g[k],
                    tracker: map[g[k].trackerId]!,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _TimelineItem extends ConsumerWidget {
  const _TimelineItem({required this.entry, required this.tracker});

  final Entry entry;
  final Tracker tracker;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Theme.of(context).colorScheme;
    final fields =
        ref.watch(fieldsProvider(tracker.id)).valueOrNull ?? const [];
    final isCounter = tracker.kind == TrackerKind.counter;
    final text = isCounter
        ? ''
        : _summary(entry, fields, ref.watch(unitSystemProvider));
    final photos = isCounter ? 0 : ref.watch(photoCountsProvider.select((a) => a.valueOrNull?[entry.id] ?? 0));
    final marks = isCounter ? null : entryMarks(context, photos: photos, note: hasNote(fields.cast(), entry));
    return InkWell(
      onTap: () => context.push(
        isCounter
            ? '/tracker/${tracker.id}'
            : '/tracker/${tracker.id}/entry/${entry.id}',
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: LachesisSpace.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              formatTime(entry.timestamp),
              style: LachesisType.small.copyWith(
                color: s.onSurfaceVariant,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            Row(children: [
              Expanded(
                child: Text(
                  isCounter ? '${tracker.name} +${entry.amount ?? 1}' : tracker.name,
                  style: LachesisType.title.copyWith(color: s.onSurface),
                ),
              ),
              if (marks != null) ...[const SizedBox(width: LachesisSpace.sm), marks],
            ]),
            if (text.isNotEmpty)
              Text(
                text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: LachesisType.bodySmall.copyWith(
                  color: s.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
