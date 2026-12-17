import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/data/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/day.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/insets.dart';
import '../../shared/widgets/widgets.dart';
import '../help/guides.dart';

/// Archived trackers, each with Restore.
class ArchivedScreen extends ConsumerWidget {
  const ArchivedScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(archivedTrackersProvider).valueOrNull;
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: c.surface,
      body: LachesisScaffold(
        header: LachesisHeader(title: 'Archived', actions: const [OverflowButton(help: archivedGuide)], onBack: () => Navigator.of(context).maybePop()),
        body: list == null
            ? const LoadingView()
            : list.isEmpty
                ? const EmptyState(title: 'Nothing archived', message: 'Archived trackers keep their entries and photos.')
                : ListView(
                    padding: EdgeInsets.fromLTRB(LachesisSpace.screenMargin, 0, LachesisSpace.screenMargin, systemNavBarInset(context) + 24),
                    children: [
                      LachesisScaffold.gap(),
                      Text('Archived trackers keep their entries and photos. They do not show on Home, Calendar or Insights.', style: LachesisType.bodySmall.copyWith(color: c.onSurfaceVariant)),
                      const SizedBox(height: 16),
                      LachesisGroup(children: [
                        for (final t in list)
                          LachesisRow(
                            key: ValueKey(t.id),
                            tile: (icon: t.icon, color: t.color),
                            title: t.name,
                            subtitle: '${t.kind.label} · archived ${t.archivedAt == null ? '' : formatDay(dayOf(t.archivedAt!), year: false)}',
                            trailing: AppButton(label: 'Restore', type: AppButtonType.tonal, compact: true, onPressed: () => ref.read(trackerRepositoryProvider).setArchived(t.id, false)),
                          ),
                      ]),
                    ],
                  ),
      ),
    );
  }
}
