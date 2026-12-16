import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/providers.dart';
import '../../core/model/tracker.dart';
import '../../core/motion/motion.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/insets.dart';
import '../../shared/widgets/widgets.dart';
import '../home/widgets/tracker_card.dart';
import '../lock/auth.dart';
import '../lock/lock_host.dart';

/// The Trackers tab: cards by category, filter chips, a long-press menu, reorder.
class TrackersScreen extends ConsumerStatefulWidget {
  const TrackersScreen({super.key});

  @override
  ConsumerState<TrackersScreen> createState() => _TrackersScreenState();
}

class _TrackersScreenState extends ConsumerState<TrackersScreen> {
  String? _cat;
  bool _reorder = false;

  Future<void> _more(BuildContext anchor) async {
    final v = await showLachesisMenu<String>(
      context: context,
      anchorContext: anchor,
      entries: const [
        LachesisMenuEntry(value: 'reorder', label: 'Reorder', icon: Icons.swap_vert_rounded),
        LachesisMenuEntry(value: 'archived', label: 'Archived', icon: Icons.archive_outlined),
      ],
    );
    if (!mounted) return;
    if (v == 'reorder') setState(() => _reorder = true);
    if (v == 'archived') context.push('/archived');
  }

  Future<void> _menu(BuildContext anchor, Tracker t) async {
    final v = await showLachesisMenu<String>(
      context: context,
      anchorContext: anchor,
      entries: [
        LachesisMenuEntry(value: 'pin', label: t.isPinned ? 'Unpin from Home' : 'Pin to Home', icon: t.isPinned ? Icons.push_pin : Icons.push_pin_outlined),
        const LachesisMenuEntry(value: 'reorder', label: 'Reorder', icon: Icons.swap_vert_rounded),
        LachesisMenuEntry(value: 'lock', label: t.isLocked ? 'Unlock' : 'Lock', icon: t.isLocked ? Icons.lock_open_rounded : Icons.lock_outline_rounded),
        const LachesisMenuEntry(value: 'archive', label: 'Archive', icon: Icons.archive_outlined),
        const LachesisMenuEntry(value: 'delete', label: 'Delete', icon: Icons.delete_outline_rounded, danger: true),
      ],
    );
    if (v == null || !mounted) return;
    // Locking asks too: on a phone without a screen lock there would be no way back in.
    if ((v == 'lock' || (v == 'delete' && t.isLocked)) &&
        !await holdLock(() => authenticate('${v == 'delete' ? 'Delete' : t.isLocked ? 'Unlock' : 'Lock'} ${t.name}'))) {
      if (mounted && authFailureMessage != null) showLachesisSnackBar(context, authFailureMessage!, isError: true, aboveNav: true);
      return;
    }
    if (!mounted) return;
    final repo = ref.read(trackerRepositoryProvider);
    switch (v) {
      case 'pin':
        await repo.setPinned(t.id, !t.isPinned);
      case 'reorder':
        setState(() => _reorder = true);
      case 'lock':
        await repo.setLocked(t.id, !t.isLocked);
      case 'archive':
        await repo.setArchived(t.id, true);
        if (mounted) showLachesisSnackBar(context, '${t.name} archived', actionLabel: 'Undo', aboveNav: true, onAction: () => repo.setArchived(t.id, false));
      case 'delete':
        final d = await repo.delete(t.id);
        if (!mounted) {
          await repo.purge(d);
          return;
        }
        final undone = await showLachesisSnackBar(context, '${t.name} deleted', actionLabel: 'Undo', aboveNav: true, onAction: () => repo.restore(d));
        if (!undone) await repo.purge(d);
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(trackersProvider);
    final list = async.valueOrNull;
    final bottom = navBarBottomPadding(context);
    return LachesisScaffold(
      header: LachesisHeader(
        title: 'Trackers',
        actions: [
          AppIconButton(icon: Icons.search_rounded, semanticLabel: 'Search', onPressed: () => context.push('/search')),
          AppIconButton(icon: Icons.add_rounded, semanticLabel: 'New tracker', onPressed: () => context.push('/new')),
          Builder(builder: (c) => AppIconButton(icon: Icons.more_vert_rounded, semanticLabel: 'More', onPressed: () => _more(c))),
        ],
      ),
      body: list == null
          ? const LoadingView()
          : list.isEmpty
              ? EmptyState(
                  title: 'No trackers yet',
                  message: 'Start with a preset, or build your own.',
                  actionLabel: 'New tracker',
                  onAction: () => context.push('/new'),
                  bottomPadding: bottom,
                )
              : _reorder
                  ? _ReorderList(list: list, bottom: bottom, onDone: () => setState(() => _reorder = false))
                  : _Grid(list: list, cat: _cat, bottom: bottom, onCat: (c) => setState(() => _cat = c), onMenu: _menu),
    );
  }
}

class _Grid extends StatelessWidget {
  const _Grid({required this.list, required this.cat, required this.bottom, required this.onCat, required this.onMenu});
  final List<Tracker> list;
  final String? cat;
  final double bottom;
  final ValueChanged<String?> onCat;
  final Future<void> Function(BuildContext, Tracker) onMenu;

  @override
  Widget build(BuildContext context) {
    final cats = <String, List<Tracker>>{};
    for (final t in list) {
      (cats[t.category] ??= []).add(t);
    }
    final selected = cats.containsKey(cat) ? cat : null;
    final shown = selected == null ? cats : {selected: cats[selected]!};
    return ListView(
      padding: EdgeInsets.only(bottom: bottom),
      children: [
        LachesisScaffold.gap(),
        SizedBox(
          height: 48,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.screenMargin),
            children: [
              for (final k in [null, ...cats.keys])
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Center(child: LachesisChip(label: k ?? 'All', selected: selected == k, onTap: () => onCat(k))),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        for (final e in shown.entries)
          Padding(
            padding: const EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, LachesisSpace.sectionGap - 4),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SectionHeader(label: e.key, count: e.value.length),
              LayoutBuilder(
                builder: (_, box) => Wrap(
                  spacing: LachesisSpace.cardGap,
                  runSpacing: LachesisSpace.cardGap,
                  children: [
                    for (final t in e.value)
                      SizedBox(
                        key: ValueKey(t.id),
                        width: (box.maxWidth - LachesisSpace.cardGap) / 2,
                        child: Builder(builder: (c) => TrackerCard(tracker: t, onLongPress: () => onMenu(c, t))),
                      ),
                  ],
                ),
              ),
            ]),
          ),
      ],
    );
  }
}

class _ReorderList extends ConsumerWidget {
  const _ReorderList({required this.list, required this.bottom, required this.onDone});
  final List<Tracker> list;
  final double bottom;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = Theme.of(context).colorScheme;
    return Column(children: [
      Expanded(
        child: ReorderableListView.builder(
          padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, 16),
          header: LachesisScaffold.gap(),
          itemCount: list.length,
          proxyDecorator: (child, _, _) => Material(color: c.surfaceContainerHigh, borderRadius: LachesisShape.largeR, child: child),
          onReorderItem: (a, b) {
            final ids = [for (final t in list) t.id];
            ids.insert(b, ids.removeAt(a));
            ref.read(trackerRepositoryProvider).reorder(ids);
            LachesisHaptics.tick();
          },
          itemBuilder: (_, i) {
            final t = list[i];
            return Padding(
              key: ValueKey(t.id),
              padding: const EdgeInsets.only(bottom: 8),
              child: LachesisCard(
                padding: const EdgeInsets.all(8),
                child: Row(spacing: 12, children: [
                  TrackerTile(icon: t.icon, color: t.color),
                  Expanded(child: Text(t.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: LachesisType.title.copyWith(color: c.onSurface))),
                  ReorderableDragStartListener(index: i, child: SizedBox(width: 48, height: 48, child: Icon(Icons.drag_indicator_rounded, color: c.onSurfaceVariant))),
                ]),
              ),
            );
          },
        ),
      ),
      Padding(
        padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, bottom),
        child: AppButton(label: 'Done', fullWidth: true, onPressed: onDone),
      ),
    ]);
  }
}
