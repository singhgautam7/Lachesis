import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/providers.dart';
import '../../core/data/summary.dart';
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
import 'coming_up_screen.dart';
import 'home_providers.dart';
import 'quick_log_sheet.dart';
import 'widgets/tracker_card.dart';

const _days = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const _months = [
  'January', 'February', 'March', 'April', 'May', 'June',
  'July', 'August', 'September', 'October', 'November', 'December',
];

bool _entered = false;

/// Home: greeting, due soon, pinned trackers, recent entries.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  late final bool _animate = !_entered;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _entered = true);
  }

  @override
  Widget build(BuildContext context) {
    final trackers = ref.watch(trackersProvider);
    final badge = ref.watch(unseenFiredProvider);
    final none = trackers.hasValue && trackers.requireValue.isEmpty;
    final waiting = !trackers.hasValue && !trackers.hasError;
    var i = 0;
    Widget enter(Widget w) => StaggeredEntrance(index: i++, animate: _animate, child: w);
    const pad = EdgeInsets.symmetric(horizontal: LachesisSpace.screenMargin);

    return LachesisScaffold(
      header: LachesisHeader(
        title: '',
        pillTitle: 'Home',
        actions: [
          AppIconButton(icon: Icons.search_rounded, semanticLabel: 'Search', onPressed: () => context.push('/search')),
          AppIconButton(icon: Icons.add_rounded, semanticLabel: 'Quick log', onPressed: () => showQuickLog(context)),
          AppIconButton(
            icon: Icons.notifications_none_rounded,
            semanticLabel: badge > 0 ? 'Coming up, $badge new' : 'Coming up',
            badge: badge > 0 ? badge : null,
            onPressed: () => context.push('/coming-up'),
          ),
        ],
      ),
      body: CustomScrollView(
        slivers: [
          LachesisScaffold.sliverGap(),
          SliverPadding(
            padding: pad,
            sliver: SliverList.list(children: [
              enter(const _Greeting()),
              const SizedBox(height: LachesisSpace.sectionGap),
              if (waiting) ...const [
                Skeleton(height: 168, radius: LachesisShape.card),
                SizedBox(height: LachesisSpace.sectionGap),
                _CardSkeletons(),
              ] else if (none) ...[
                enter(const _HomeActions(canLog: false)),
                const SizedBox(height: LachesisSpace.sectionGap),
                enter(const _EmptyHome()),
              ] else ...[
                enter(const _HomeActions()),
                const SizedBox(height: LachesisSpace.sectionGap),
                enter(const _DueSection()),
                const SizedBox(height: LachesisSpace.sectionGap),
                enter(const _PinnedSection()),
                const SizedBox(height: LachesisSpace.sectionGap),
                enter(const _RecentSection()),
              ],
            ]),
          ),
          SliverToBoxAdapter(child: SizedBox(height: navBarBottomPadding(context))),
        ],
      ),
    );
  }
}

class _Greeting extends ConsumerWidget {
  const _Greeting();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(settingsProvider.select((s) => s.userName.trim()));
    final today = ref.watch(todayProvider);
    final soon = ref.watch(dueSoonProvider.select((v) => v.valueOrNull?.where((d) => d.day >= today && daysBetweenDays(today, d.day) <= 7).length ?? 0));
    final now = DateTime.now();
    final c = context.scheme;
    final date = '${_days[now.weekday - 1]}, ${now.day} ${_months[now.month - 1]}${soon > 0 ? ' · $soon ${soon == 1 ? 'thing' : 'things'} this week' : ''}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name.isEmpty ? greetingFor(now) : '${greetingFor(now)},\n$name', style: LachesisType.pageTitle.copyWith(color: c.onSurface)),
        const SizedBox(height: LachesisSpace.xs),
        Text(date, style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant)),
      ],
    );
  }
}

/// The two things done most, as big as they matter.
class _HomeActions extends StatelessWidget {
  const _HomeActions({this.canLog = true});

  /// False with no trackers yet: Log entry shows, greyed, with nothing to log into.
  final bool canLog;

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: LachesisSpace.cardGap,
        children: [
          Expanded(
            child: _ActionTile(
              icon: Icons.edit_note_rounded,
              label: 'Log entry',
              fill: canLog ? c.primary : c.surfaceContainerHighest,
              ink: canLog ? c.onPrimary : c.onSurface.withValues(alpha: 0.38),
              enabled: canLog,
              onTap: canLog ? () => showQuickLog(context) : () => showLachesisSnackBar(context, 'Add a tracker first, then log to it.', icon: Icons.info_rounded, actionLabel: 'New tracker', onAction: () => context.push('/new')),
            ),
          ),
          Expanded(
            child: _ActionTile(
              icon: Icons.add_rounded,
              label: 'New tracker',
              fill: c.secondaryContainer,
              ink: c.onSecondaryContainer,
              onTap: () => context.push('/new'),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({required this.icon, required this.label, required this.fill, required this.ink, required this.onTap, this.enabled = true});

  final IconData icon;
  final String label;
  final Color fill, ink;
  final VoidCallback onTap;

  /// False: greyed and no press shape, but a tap still says why.
  final bool enabled;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: enabled,
    child: Pressable(
      kind: PressKind.button,
      enabled: enabled,
      restRadius: LachesisShape.extraLarge,
      pressedRadius: LachesisShape.medium,
      builder: (context, radius, _) => Material(
        color: fill,
        animationDuration: Duration.zero,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Stack(
            children: [
              // The same glyph, huge and faint, running off the corner. It stays clear of the real icon at 360 dp.
              Positioned(
                right: -24,
                top: -24,
                child: Transform.rotate(angle: -0.2, child: Icon(icon, size: 112, color: ink.withValues(alpha: 0.1))),
              ),
              Container(
                constraints: const BoxConstraints(minHeight: 136),
                padding: const EdgeInsets.all(LachesisSpace.lg),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(color: ink.withValues(alpha: 0.14), borderRadius: LachesisShape.largeR),
                      child: Icon(icon, size: 28, color: ink),
                    ),
                    const SizedBox(height: LachesisSpace.xl),
                    Text(label, style: LachesisType.headerTitle.copyWith(fontSize: 20, height: 1.2, color: ink)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _CardSkeletons extends StatelessWidget {
  const _CardSkeletons();

  @override
  Widget build(BuildContext context) => const Row(children: [
    Expanded(child: Skeleton(height: 148, radius: LachesisShape.card)),
    SizedBox(width: LachesisSpace.cardGap),
    Expanded(child: Skeleton(height: 148, radius: LachesisShape.card)),
  ]);
}

class _DueSection extends ConsumerWidget {
  const _DueSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(dueSoonProvider).valueOrNull ?? const <DueItem>[];
    if (items.isEmpty) return const SizedBox.shrink();
    final map = ref.watch(trackerMapProvider);
    final today = ref.watch(todayProvider);
    final c = context.scheme;
    final shown = items.take(3).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(label: 'Due soon', actionLabel: 'See all', onAction: () => context.push('/coming-up')),
        LachesisCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < shown.length; i++) ...[
                if (i > 0) Divider(height: 1, thickness: 1, color: c.outlineVariant),
                _DueRow(item: shown[i], tracker: map[shown[i].trackerId], today: today),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _DueRow extends StatelessWidget {
  const _DueRow({required this.item, required this.tracker, required this.today});

  final DueItem item;
  final Tracker? tracker;
  final int today;

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    final days = daysBetweenDays(today, item.day);
    return Pressable(
      kind: PressKind.row,
      onTap: () => context.push('/tracker/${item.trackerId}'),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Column(
          children: [
            Row(
              children: [
                if (tracker != null) ...[TrackerTile(icon: tracker!.icon, color: tracker!.color), const SizedBox(width: LachesisSpace.lg)],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.trackerName, maxLines: 1, overflow: TextOverflow.ellipsis, style: LachesisType.title.copyWith(color: c.onSurface)),
                      Text(
                        item.line(days),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            LachesisProgress(percent: item.percent(today), color: days < 0 ? c.error : null),
          ],
        ),
      ),
    );
  }
}

class _PinnedSection extends ConsumerWidget {
  const _PinnedSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(trackersProvider).valueOrNull ?? const <Tracker>[];
    final pinned = all.where((t) => t.isPinned).toList()..sort((a, b) => a.pinOrder.compareTo(b.pinOrder));
    final shown = pinned.isNotEmpty ? pinned : all.take(4).toList();
    if (shown.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(label: pinned.isNotEmpty ? 'Pinned' : 'Trackers', actionLabel: 'See all', onAction: () => context.go('/trackers')),
        TrackerCardGrid(trackers: shown),
      ],
    );
  }
}

class _RecentSection extends ConsumerWidget {
  const _RecentSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(recentEntriesProvider(3)).valueOrNull ?? const <Entry>[];
    if (list.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SectionHeader(label: 'Recent logged entries'),
        LachesisGroup(children: [for (final e in list) _RecentRow(key: ValueKey(e.id), entry: e)]),
      ],
    );
  }
}

class _RecentRow extends ConsumerWidget {
  const _RecentRow({required this.entry, super.key});

  final Entry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(trackerMapProvider.select((m) => m[entry.trackerId]));
    if (t == null) return const SizedBox.shrink();
    final fields = ref.watch(fieldsProvider(t.id)).valueOrNull;
    final sys = ref.watch(unitSystemProvider);
    final today = ref.watch(todayProvider);
    final parts = <String>[];
    if (fields != null) {
      for (final v in entry.values) {
        if (v.isEmpty || parts.length == 2) continue;
        final f = fields.where((f) => f.fieldNo == v.fieldNo && f.type != FieldType.calculated).firstOrNull;
        if (f != null) parts.add('${f.label} ${formatFieldValue(f, v, sys)}');
      }
    }
    final photos = ref.watch(photoCountsProvider.select((a) => a.valueOrNull?[entry.id] ?? 0));
    final when = '${relativeDay(entry.day, today)}, ${formatTime(entry.timestamp)}';
    return LachesisRow(
      tile: (icon: t.icon, color: t.color),
      title: t.name,
      subtitle: parts.isEmpty ? when : '${parts.join(' · ')} · $when',
      trailing: ref.watch(trackerUnlockedProvider(t.id)) ? entryMarks(context, photos: photos, note: fields != null && hasNote(fields, entry)) : null,
      onTap: () => context.push('/tracker/${t.id}/entry/${entry.id}'),
    );
  }
}

class _EmptyHome extends StatelessWidget {
  const _EmptyHome();

  static const _popular = [
    ('monitor_weight', 'green', 'Body measurements'),
    ('content_cut', 'purple', 'Haircut'),
    ('water_drop', 'blue', 'Water'),
    ('smoking_rooms', 'red', 'Cigarettes'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = context.scheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        LachesisCard(
          padding: const EdgeInsets.all(LachesisSpace.cardPaddingHero),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(vertical: LachesisSpace.lg),
                child: ThreadProgress(percent: 15, knots: [15, 50, 85], endKnot: false),
              ),
              Text('Nothing measured yet', style: LachesisType.title.copyWith(fontSize: 18, color: c.onSurface)),
              const SizedBox(height: LachesisSpace.xs),
              Text(
                'Start with a preset, or load sample data to see how Lachesis looks with a few months of entries.',
                style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant),
              ),
              const SizedBox(height: LachesisSpace.lg),
              AppButton(label: 'Browse presets', medium: true, fullWidth: true, onPressed: () => context.push('/new')),
              const SizedBox(height: LachesisSpace.sm),
              AppButton(
                label: 'Load sample data',
                type: AppButtonType.tonal,
                medium: true,
                fullWidth: true,
                onPressed: () => context.push('/sample'),
              ),
            ],
          ),
        ),
        const SizedBox(height: LachesisSpace.sectionGap),
        const SectionHeader(label: 'Popular presets'),
        for (var i = 0; i < _popular.length; i += 2) ...[
          if (i > 0) const SizedBox(height: LachesisSpace.cardGap),
          Row(
            children: [
              for (var j = i; j < i + 2; j++) ...[
                if (j > i) const SizedBox(width: LachesisSpace.cardGap),
                Expanded(
                  child: LachesisCard(
                    padding: const EdgeInsets.all(14),
                    onTap: () => context.push('/new'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TrackerTile(icon: _popular[j].$1, color: _popular[j].$2),
                        const SizedBox(height: LachesisSpace.md),
                        Text(_popular[j].$3, maxLines: 1, overflow: TextOverflow.ellipsis, style: LachesisType.titleSmall.copyWith(color: c.onSurface)),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ],
      ],
    );
  }
}
