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
              Builder(builder: (ctx) => AppIconButton(icon: Icons.more_vert_rounded, semanticLabel: 'More', onPressed: () => _menu(context, ctx, ref, t))),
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

  Future<void> _menu(BuildContext context, BuildContext anchor, WidgetRef ref, Tracker t) async {
    final id = t.id;
    final v = await showLachesisMenu<String>(context: context, anchorContext: anchor, entries: [
      const LachesisMenuEntry(value: 'edit', label: 'Edit form', icon: Icons.edit_rounded),
      const LachesisMenuEntry(value: 'reminders', label: 'Reminders', icon: Icons.notifications_rounded),
      const LachesisMenuEntry(value: 'share', label: 'Share', icon: Icons.ios_share_rounded),
      LachesisMenuEntry(value: 'lock', label: t.isLocked ? 'Remove lock' : 'Lock', icon: t.isLocked ? Icons.lock_open_rounded : Icons.lock_rounded),
      const LachesisMenuEntry(value: 'csv', label: 'Export CSV', icon: Icons.download_rounded),
      const LachesisMenuEntry.divider(),
      const LachesisMenuEntry(value: 'archive', label: 'Archive', icon: Icons.archive_rounded),
      const LachesisMenuEntry(value: 'delete', label: 'Delete tracker', icon: Icons.delete_rounded, danger: true),
    ]);
    if (v == null || !context.mounted) return;
    final repo = ref.read(trackerRepositoryProvider);
    switch (v) {
      case 'edit' || 'reminders' || 'share':
        context.push('/tracker/$id/$v');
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
