import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lachesis/core/data/drafts.dart';
import 'package:lachesis/core/data/providers.dart';
import 'package:lachesis/core/model/config.dart';
import 'package:lachesis/core/model/entry.dart';
import 'package:lachesis/core/model/enums.dart';
import 'package:lachesis/core/model/reminder.dart';
import 'package:lachesis/core/motion/motion.dart';
import 'package:lachesis/core/theme/app_theme.dart';
import 'package:lachesis/shared/widgets/widgets.dart';
import 'package:lachesis/features/calendar/calendar_screen.dart';
import 'package:lachesis/features/insights/insights_screen.dart';
import 'package:lachesis/features/reminders/reminders_screen.dart';
import 'package:lachesis/features/widgets/widget_config_screen.dart';
import 'package:lachesis/features/widgets/widgets_screen.dart';

import '../../core/data/support.dart';
import '../../kit/kit_helpers.dart' as kit;

final _nav = GlobalKey<NavigatorState>();

Future<void> _wait(WidgetTester t, [int ms = 250]) async {
  for (var i = 0; i < ms ~/ 10; i++) {
    await t.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await t.pump(const Duration(milliseconds: 30));
  }
  await t.pump(const Duration(milliseconds: 500));
}

/// 360 x 780, status bar 24, gesture bar 48.
Future<void> _show(
  WidgetTester t,
  Env env,
  Widget screen, {
  double scale = 1,
  bool dark = false,
}) async {
  kit.phone(t, bottom: 48, height: 780);
  await t.pumpWidget(
    UncontrolledProviderScope(
      container: env.container,
      child: MaterialApp(
        navigatorKey: _nav,
        theme: dark ? AppTheme.dark : AppTheme.light,
        debugShowCheckedModeBanner: false,
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
          child: MotionHost(child: child!),
        ),
        home: const SizedBox(),
      ),
    ),
  );
  _nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => screen));
  await _wait(t);
}

void _clean(WidgetTester t) => expect(t.takeException(), isNull);

void main() {
  late Env env;
  final calls = <MethodCall>[];

  Future<void> open(WidgetTester t) async {
    rootBundle.clear();
    env = (await t.runAsync(Env.open))!;
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('com.grs.lachesis/native'),
          (c) async {
            calls.add(c);
            return c.method == 'widgetConfig'
                ? '{"kind":"counter","trackerId":null,"style":"surface","thread":true}'
                : null;
          },
        );
    addTearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
            const MethodChannel('com.grs.lachesis/native'),
            null,
          );
      await t.pumpWidget(const SizedBox());
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 200)),
      );
      env.container.dispose();
    });
  }

  /// Body (log), Water (counter) and a locked tracker called Secret, all with an entry today.
  Future<int> fill(WidgetTester t) async {
    return (await t.runAsync(() async {
      final body = await env.trackers.create(logDraft());
      final water = await env.trackers.create(
        TrackerDraft(
          name: 'Water',
          kind: TrackerKind.counter,
          config: const TrackerConfig(target: 6),
          fields: const [],
        ),
      );
      final secret = await env.trackers.create(logDraft(name: 'Secret'));
      final now = DateTime.now();
      for (var i = 0; i < 3; i++) {
        final at = now.subtract(Duration(days: i));
        await env.entries.save(
          trackerId: body.id,
          timestamp: at,
          values: [EntryValue(fieldNo: 1, num: 72.0 + i)],
        );
        await env.entries.save(
          trackerId: secret.id,
          timestamp: at,
          values: [EntryValue(fieldNo: 1, num: 50.0 + i)],
        );
      }
      await env.entries.addAmount(water.id);
      await env.trackers.setLocked(secret.id, true);
      return body.id;
    }))!;
  }

  final screens = <String, Widget Function(int)>{
    'calendar': (_) => const CalendarScreen(),
    'insights': (_) => const InsightsScreen(),
    'reminders': (id) => RemindersScreen(trackerId: id),
    'widgets': (_) => const WidgetsScreen(),
    'widget options': (_) => const WidgetConfigurator(kind: 'since'),
  };

  for (final e in screens.entries) {
    for (final scale in [1.0, 2.0]) {
      for (final dark in [false, true]) {
        for (final filled in [false, true]) {
          testWidgets(
            '${e.key} ${filled ? 'filled' : 'empty'} x$scale ${dark ? 'dark' : 'light'}',
            (t) async {
              await open(t);
              final id = filled ? await fill(t) : 1;
              await _show(t, env, e.value(id), scale: scale, dark: dark);
              _clean(t);
              if (filled) expect(find.textContaining('Secret'), findsNothing);
            },
          );
        }
      }
    }
  }

  testWidgets('insights leaves locked trackers out', (t) async {
    await open(t);
    await fill(t);
    await _show(t, env, const InsightsScreen());
    expect(find.text('LOGGING CONSISTENCY'), findsOneWidget);
    expect(find.textContaining('Secret'), findsNothing);
    _clean(t);
  });

  testWidgets('a heatmap day shows its date and a streak or change opens its tracker', (t) async {
    await open(t);
    await fill(t);
    await _show(t, env, const InsightsScreen());
    final r = t.getRect(find.byType(ChartTouch));
    await t.tapAt(Offset(r.left + 41, r.top + 3));
    await _wait(t, 100);
    expect(find.byWidgetPredicate((w) => w is ChartTooltipCard), findsOneWidget);
    final streak = find.ancestor(of: find.textContaining('best '), matching: find.byType(LachesisCard)).first;
    expect(t.widget<LachesisCard>(streak).onTap, isNotNull);
    _clean(t);
  });

  testWidgets('picking a day shows its entries', (t) async {
    await open(t);
    final id = await fill(t);
    await t.runAsync(() async {
      final now = DateTime.now();
      final d = now.day <= 10 ? 25 : 5;
      await env.entries.save(
        trackerId: id,
        timestamp: DateTime(now.year, now.month, d, 8),
        values: [EntryValue(fieldNo: 1, num: 70)],
        note: 'after a long walk',
      );
    });
    await _show(t, env, const CalendarScreen());
    await t.tap(find.text(DateTime.now().day <= 10 ? '25' : '5').first);
    await _wait(t);
    expect(find.text('1 entry'), findsOneWidget);
    expect(find.text('Log for this day'), findsOneWidget);
    expect(find.text('Body'), findsWidgets);
    expect(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Has a note'), findsOneWidget);
    _clean(t);
  });

  testWidgets('a reminder is only created when saved', (t) async {
    await open(t);
    final id = await fill(t);
    await _show(t, env, RemindersScreen(trackerId: id));
    expect(
      await t.runAsync(
        () => env.container.read(reminderRepositoryProvider).count(),
      ),
      0,
    );
    expect(find.text('No reminders'), findsOneWidget);
    await t.tap(find.text('Add reminder'));
    await _wait(t);
    await t.ensureVisible(find.text('Save reminder'));
    await t.tap(find.text('Save reminder'));
    await _wait(t, 400);
    expect(find.text('Allow notifications?'), findsOneWidget);
    await t.tap(find.text('Not now'));
    await _wait(t);
    final saved = await t.runAsync(
      () => env.container.read(reminderRepositoryProvider).forTracker(id),
    );
    expect(saved!.length, 1);
    expect(saved.first.repeat, ReminderRepeat.daily);
    _clean(t);
  });

  testWidgets('a one-time reminder that has fired shows as done, not on', (t) async {
    await open(t);
    final id = await fill(t);
    final gone = DateTime.now().subtract(const Duration(days: 1));
    await t.runAsync(() => env.container.read(reminderRepositoryProvider).save(Reminder()
      ..trackerId = id
      ..repeat = ReminderRepeat.once
      ..date = gone.year * 10000 + gone.month * 100 + gone.day));
    await _show(t, env, RemindersScreen(trackerId: id));
    expect(find.textContaining('Done'), findsOneWidget);
    expect(t.widget<Switch>(find.byType(Switch)).value, isFalse);
    await t.tap(find.byType(Switch));
    await _wait(t);
    expect(find.text('Edit reminder'), findsOneWidget);
    _clean(t);
  });

  testWidgets('widget config saves the chosen options', (t) async {
    await open(t);
    await fill(t);
    await _show(t, env, const WidgetConfigScreen(widgetId: 7));
    await t.tap(find.byType(PickerField).first);
    await _wait(t);
    await t.tap(find.text('Water').last);
    await _wait(t);
    await t.tap(find.text('Accent'));
    await _wait(t);
    await t.tap(find.text('Save'));
    await _wait(t);
    final save = calls.firstWhere((c) => c.method == 'saveWidgetConfig');
    expect(
      save.arguments.toString(),
      allOf(contains('7'), contains('accent'), contains('"kind":"counter"')),
    );
    expect(
      calls.any((c) => c.method == 'finishWidgetConfig' && c.arguments == true),
      isTrue,
    );
    _clean(t);
  });

  for (final scale in [1.0, 2.0]) {
    testWidgets('timeline x$scale', (t) async {
      await open(t);
      await fill(t);
      await _show(t, env, const CalendarScreen(), scale: scale);
      expect(t.getTopLeft(find.text('Timeline')).dy, greaterThan(t.getBottomLeft(find.text('Calendar')).dy), reason: 'the switch sits below the header, not under it');
      await t.tap(find.text('Timeline'));
      await _wait(t);
      expect(find.textContaining('TODAY'), findsOneWidget);
      // The month grid is gone, not drawn underneath.
      final hidden = find.ancestor(of: find.bySemanticsLabel('Next month', skipOffstage: false).first, matching: find.byType(FadeTransition));
      expect(t.widgetList<FadeTransition>(hidden).any((w) => w.opacity.value == 0), isTrue);
      expect(find.textContaining('Secret'), findsNothing);
      await t.drag(find.byType(ListView).last, const Offset(0, -300));
      await t.pump();
      _clean(t);
    });
  }

  testWidgets('undo of a deleted reminder works after the page is popped', (
    t,
  ) async {
    await open(t);
    final id = await fill(t);
    await t.runAsync(
      () => env.container
          .read(reminderRepositoryProvider)
          .save(Reminder()..trackerId = id),
    );
    await _show(t, env, RemindersScreen(trackerId: id));
    await t.tap(find.text('9:00 am'));
    await _wait(t);
    await t.ensureVisible(find.text('Delete'));
    await t.tap(find.text('Delete'));
    await _wait(t);
    expect(
      await t.runAsync(
        () => env.container.read(reminderRepositoryProvider).count(),
      ),
      0,
    );
    _nav.currentState!.pop();
    await _wait(t);
    await t.tap(find.text('Undo'));
    await _wait(t);
    expect(
      await t.runAsync(
        () => env.container.read(reminderRepositoryProvider).count(),
      ),
      1,
    );
    _clean(t);
  });
}
