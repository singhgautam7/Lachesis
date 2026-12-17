import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/data/providers.dart';
import '../../core/data/summary.dart';
import '../../core/model/tracker.dart';
import '../../core/services/native_bridge.dart';
import '../../core/services/settings.dart';
import '../../core/theme/tokens.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/day.dart';
import '../../core/utils/insets.dart';
import '../../shared/widgets/widgets.dart';
import '../help/guides.dart';
import 'home_providers.dart';

/// Reminders that fired today, from the native side.
final firedTodayProvider = FutureProvider.autoDispose<List<Map<String, Object?>>>((ref) => NativeBridge.firedToday());

const _kSeen = 'lachesis_coming_up_seen';
final _seenTick = StateProvider<int>((_) => 0);

/// Reminders that fired today and were not looked at yet: the badge on the Home bell.
/// ponytail: seen count is "day:count" in prefs, so a reminder deleted after firing can hide a new one.
final unseenFiredProvider = Provider.autoDispose<int>((ref) {
  ref.watch(_seenTick);
  final fired = ref.watch(firedTodayProvider).valueOrNull?.length ?? 0;
  final today = ref.watch(todayProvider);
  final raw = ref.read(sharedPreferencesProvider).getString(_kSeen)?.split(':');
  final seen = raw != null && raw.length == 2 && raw[0] == '$today' ? int.tryParse(raw[1]) ?? 0 : 0;
  return fired > seen ? fired - seen : 0;
});

/// Due soon in full, then today's reminders.
class ComingUpScreen extends ConsumerStatefulWidget {
  const ComingUpScreen({super.key});

  @override
  ConsumerState<ComingUpScreen> createState() => _ComingUpScreenState();
}

class _ComingUpScreenState extends ConsumerState<ComingUpScreen> {
  @override
  Widget build(BuildContext context) {
    final due = ref.watch(dueSoonProvider);
    final fired = ref.watch(firedTodayProvider).valueOrNull ?? const <Map<String, Object?>>[];
    final map = ref.watch(trackerMapProvider);
    final today = ref.watch(todayProvider);
    ref.listen(firedTodayProvider, (_, next) {
      final n = next.valueOrNull?.length;
      if (n == null) return;
      ref.read(sharedPreferencesProvider).setString(_kSeen, '$today:$n');
      ref.read(_seenTick.notifier).state++;
    });
    final items = due.valueOrNull ?? const <DueItem>[];
    final waiting = due.isLoading && !due.hasValue;

    return LachesisScaffold(
      header: LachesisHeader(title: 'Coming up', actions: const [OverflowButton(help: comingUpGuide)], onBack: () => context.pop()),
      body: CustomScrollView(
        slivers: [
          LachesisScaffold.sliverGap(),
          if (waiting)
            const SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: LachesisSpace.screenMargin),
              sliver: SliverToBoxAdapter(child: Skeleton(height: 168, radius: LachesisShape.card)),
            )
          else if (items.isEmpty && fired.isEmpty)
            const SliverFillRemaining(
              hasScrollBody: false,
              child: EmptyState(title: 'Nothing coming up', message: 'Predictions, expiries and countdowns show up here.'),
            )
          else ...[
            if (items.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.symmetric(horizontal: LachesisSpace.screenMargin),
                sliver: SliverList.list(children: [
                  const SectionHeader(label: 'Due soon'),
                  LachesisGroup(children: [
                    for (final d in items)
                      LachesisRow(
                        tile: map[d.trackerId] == null ? null : (icon: map[d.trackerId]!.icon, color: map[d.trackerId]!.color),
                        title: d.trackerName,
                        subtitle: d.line(daysBetweenDays(today, d.day)),
                        chevron: true,
                        onTap: () => context.push('/tracker/${d.trackerId}'),
                      ),
                  ]),
                ]),
              ),
            if (fired.isNotEmpty)
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(LachesisSpace.screenMargin, LachesisSpace.sectionGap, LachesisSpace.screenMargin, 0),
                sliver: SliverList.list(children: [
                  const SectionHeader(label: 'Reminders today'),
                  LachesisGroup(children: [
                    for (final f in fired)
                      _FiredRow(
                        tracker: map[f['trackerId']],
                        time: DateTime.fromMillisecondsSinceEpoch((f['timeMs'] as num?)?.toInt() ?? 0),
                      ),
                  ]),
                ]),
              ),
          ],
          SliverToBoxAdapter(child: SizedBox(height: navBarBottomPadding(context))),
        ],
      ),
    );
  }
}

class _FiredRow extends StatelessWidget {
  const _FiredRow({required this.tracker, required this.time});

  final Tracker? tracker;
  final DateTime time;

  @override
  Widget build(BuildContext context) {
    final locked = tracker == null || tracker!.isLocked;
    return LachesisRow(
      tile: locked ? null : (icon: tracker!.icon, color: tracker!.color),
      leading: locked ? const Icon(Icons.lock_rounded, size: 20) : null,
      title: locked ? 'Reminder' : tracker!.name,
      subtitle: formatTime(time),
      chevron: !locked,
      onTap: locked ? null : () => context.push('/tracker/${tracker!.id}'),
    );
  }
}
