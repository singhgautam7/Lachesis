// In its own file: every test opens its own Isar, and about 56 of them in one process stall.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/app/router.dart';
import 'package:lachesis/core/model/config.dart';
import 'package:lachesis/core/model/enums.dart';
import 'package:lachesis/core/motion/motion.dart';
import 'package:lachesis/core/theme/app_theme.dart';
import 'package:lachesis/core/utils/day.dart';
import 'package:lachesis/features/detail/tracker_screen.dart';

import '../../kit/kit_helpers.dart' as kit;

import 'harness.dart';

void main() {
  group('actions', () {
    tw('counter +1 and undo', (t) async {
      final id = await make(t, draftOf(TrackerKind.counter, config: const TrackerConfig(target: 6)));
      await showPage(t, env, TrackerScreen(trackerId: id));
      await t.tap(find.text('+1'));
      await settle(t);
      expect(await t.runAsync(() => env.entries.counterToday(id)), 1);
      await t.tap(find.text('Undo'));
      await settle(t);
      expect(await t.runAsync(() => env.entries.counterToday(id)), 0);
      clean(t);
    });

    tw('delete and Undo brings the tracker back', (t) async {
      final c = cases['log']!;
      final id = await make(t, c.draft, fill: c.fill);
      await showPage(t, env, TrackerScreen(trackerId: id));
      await t.tap(find.byIcon(Icons.more_vert_rounded));
      await settle(t, 100);
      await t.tap(find.text('Delete tracker'));
      await settle(t);
      expect(await t.runAsync(() => env.trackers.get(id)), isNull);
      expect(find.byType(TrackerScreen), findsNothing);
      await t.tap(find.text('Undo'));
      await settle(t);
      expect(await t.runAsync(() => env.trackers.get(id)), isNotNull);
      expect(await t.runAsync(() => env.entries.count(id)), 6);
      clean(t);
    });

    tw('a finished countdown shows anniversaries only when it stays a milestone', (t) async {
      for (final keep in [true, false]) {
        final id = await make(t, draftOf(TrackerKind.countdown, config: TrackerConfig(targetDay: dayOf(ago(5)), keepAsMilestone: keep)));
        await showPage(t, env, TrackerScreen(trackerId: id));
        expect(find.text('COMING UP'), keep ? findsOneWidget : findsNothing);
        nav.currentState!.pop();
        await settle(t, 100);
      }
      clean(t);
    });

    tw('a link to another tracker closes the sheet of the first', (t) async {
      final a = await make(t, cases['counter']!.draft), b = await make(t, cases['milestone']!.draft);
      kit.phone(t, bottom: 48, height: 780);
      final router = createRouter(initial: '/tracker/$a');
      await t.pumpWidget(UncontrolledProviderScope(
        container: env.container,
        child: MaterialApp.router(routerConfig: router, theme: AppTheme.light, builder: (_, child) => MotionHost(child: child!)),
      ));
      await settle(t);
      await t.tap(find.byIcon(Icons.more_vert_rounded));
      await settle(t, 100);
      await t.tap(find.text('How to use'));
      await settle(t, 100);
      expect(find.text('How a counter works'), findsOneWidget);
      router.go('/tracker/$b');
      await settle(t);
      expect(find.text('How a counter works'), findsNothing);
      expect(find.text('Milestone'), findsWidgets);
      clean(t);
    });

    tw('a checklist with items can still be edited, a collection can be sorted', (t) async {
      final c = cases['countdown']!;
      await showPage(t, env, TrackerScreen(trackerId: await make(t, c.draft, fill: c.fill)));
      expect(find.text('Edit'), findsOneWidget);
      nav.currentState!.pop();
      await settle(t, 100);
      final b = cases['collection']!;
      final id = await make(t, b.draft, fill: b.fill);
      await showPage(t, env, TrackerScreen(trackerId: id));
      await t.tap(find.byIcon(Icons.more_vert_rounded));
      await settle(t, 100);
      await t.tap(find.text('Sort by'));
      await settle(t, 100);
      await t.tap(find.text('Title'));
      await settle(t);
      expect((await t.runAsync(() => env.trackers.get(id)))!.config.sort, 'title');
      clean(t);
    });
  });
}
