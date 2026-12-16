import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/providers.dart';
import '../../core/model/enums.dart';
import '../../core/model/tracker.dart';
import '../../core/services/service_providers.dart';
import '../../core/services/settings.dart';
import '../../core/theme/colors.dart';
import '../../shared/widgets/widgets.dart';
import '../help/guides.dart';
import '../lock/auth.dart';
import '../lock/lock_host.dart';
import 'detail_common.dart';
import 'locked_view.dart';
import 'views/abstinence_view.dart';
import 'views/collection_view.dart';
import 'views/counter_view.dart';
import 'views/countdown_view.dart';
import 'views/expiry_view.dart';
import 'views/log_view.dart';
import 'views/milestone_view.dart';
import 'views/moment_view.dart';

/// A tracker: the view of its kind, or the lock. The menu holds edit, reminders, share, lock,
/// export, archive and delete.
class TrackerScreen extends ConsumerWidget {
  const TrackerScreen({required this.trackerId, super.key});
  final int trackerId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(trackerProvider(trackerId)).valueOrNull;
    final locked = lockedFor(ref, trackerId);
    final id = trackerId;
    final adds = t != null && locked == null && (t.kind == TrackerKind.collection || t.kind == TrackerKind.expiry);
    return Scaffold(
      backgroundColor: context.scheme.surface,
      body: LachesisScaffold(
        header: LachesisHeader(
          title: locked != null ? '' : (t?.name ?? ''),
          onBack: () => Navigator.of(context).maybePop(),
          actions: [
            if (adds) AppIconButton(icon: Icons.add_rounded, semanticLabel: 'Add item', onPressed: () => context.push('/tracker/$id/log')),
            if (t != null && locked == null)
              OverflowButton(help: kindGuides[t.kind], items: [
                for (final (v, label, icon) in [
                  ('edit', 'Edit tracker', Icons.edit_rounded),
                  if (t.kind == TrackerKind.abstinence) ('log', 'Add a slip or note', Icons.edit_note_rounded),
                  if (t.kind == TrackerKind.collection) ('sort', 'Sort by', Icons.swap_vert_rounded),
                  ('reminders', 'Reminders', Icons.notifications_rounded),
                  ('share', 'Share', Icons.ios_share_rounded),
                  ('lock', t.isLocked ? 'Remove lock' : 'Lock', t.isLocked ? Icons.lock_open_rounded : Icons.lock_rounded),
                  ('csv', 'Export CSV', Icons.download_rounded),
                  ('archive', 'Archive', Icons.archive_rounded),
                  ('delete', 'Delete tracker', Icons.delete_rounded),
                ])
                  LachesisMenuEntry(value: () => _run(context, ref, t, v), label: label, icon: icon, danger: v == 'delete'),
              ]),
          ],
        ),
        body: t == null
            ? const SizedBox()
            : locked ??
                switch (t.kind) {
                  TrackerKind.log => LogView(trackerId: id),
                  TrackerKind.momentLog => MomentView(trackerId: id),
                  TrackerKind.milestone => MilestoneView(trackerId: id),
                  TrackerKind.counter => CounterView(trackerId: id),
                  TrackerKind.abstinence => AbstinenceView(trackerId: id),
                  TrackerKind.countdown => CountdownView(trackerId: id),
                  TrackerKind.collection => CollectionView(trackerId: id),
                  TrackerKind.expiry => ExpiryView(trackerId: id),
                },
      ),
    );
  }

  Future<void> _run(BuildContext context, WidgetRef ref, Tracker t, String v) async {
    final id = t.id;
    final repo = ref.read(trackerRepositoryProvider);
    switch (v) {
      case 'edit' || 'log' || 'reminders' || 'share':
        context.push('/tracker/$id/$v');
      case 'sort':
        final sort = await showLachesisSheet<String>(
          context: context,
          title: 'Sort by',
          builder: (c) => LachesisGroup(children: [
            for (final (k, label) in const [('newest', 'Newest'), ('title', 'Title'), ('rating', 'Rating'), ('status', 'Status')])
              LachesisRow(
                title: label,
                trailing: k == (t.config.sort ?? 'newest') ? Icon(Icons.check_rounded, color: c.scheme.primary) : null,
                onTap: () => Navigator.of(c).pop(k),
              ),
          ]),
        );
        if (sort != null) await repo.saveConfig(id, t.config.patch({'sort': sort}));
      case 'lock':
        // Asked both ways: locking on a phone without a screen lock would leave no way back in.
        if (!await holdLock(() => authenticate(t.isLocked ? 'Remove the lock from ${t.name}' : 'Lock ${t.name}'))) {
          if (context.mounted && authFailureMessage != null) showLachesisSnackBar(context, authFailureMessage!, isError: true);
          return;
        }
        await repo.setLocked(id, !t.isLocked);
      case 'csv':
        try {
          final text = await ref.read(csvServiceProvider).build(id, ref.read(unitSystemProvider));
          final name = '${t.name.replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '').trim().replaceAll(' ', '-')}.csv';
          final ok = await holdLock(() => ref.read(saveFileServiceProvider).saveBytes(name.length > 4 ? name : 'Lachesis.csv', utf8.encode(text), mimeType: 'text/csv'));
          if (ok && context.mounted) showLachesisSnackBar(context, 'CSV saved');
        } catch (_) {
          if (context.mounted) showLachesisSnackBar(context, "Couldn't make the CSV.", isError: true);
        }
      case 'archive':
        await repo.setArchived(id, true);
        if (!context.mounted) return;
        showLachesisSnackBar(context, '${t.name} archived', actionLabel: 'Undo', onAction: () => repo.setArchived(id, false));
        Navigator.of(context).maybePop();
      case 'delete':
        final gone = await repo.delete(id);
        if (!context.mounted) return;
        undoBar(context, '${t.name} deleted', restore: () => repo.restore(gone), purge: () => repo.purge(gone));
        Navigator.of(context).maybePop();
    }
  }
}
