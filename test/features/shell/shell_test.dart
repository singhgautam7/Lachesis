import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lachesis/app/router.dart';
import 'package:lachesis/core/data/drafts.dart';
import 'package:lachesis/core/database/isar_service.dart';
import 'package:lachesis/core/model/config.dart';
import 'package:lachesis/core/model/enums.dart';
import 'package:lachesis/core/motion/motion.dart';
import 'package:lachesis/core/services/settings.dart';
import 'package:lachesis/core/theme/app_theme.dart';
import 'package:lachesis/features/backup/backup_screen.dart';
import 'package:lachesis/features/home/home_screen.dart';
import 'package:lachesis/features/lock/auth.dart';
import 'package:lachesis/features/lock/lock_host.dart';
import 'package:lachesis/features/more/more_screen.dart';
import 'package:lachesis/features/onboarding/onboarding_screen.dart';
import 'package:lachesis/features/sample/sample_screen.dart';
import 'package:lachesis/shared/widgets/widgets.dart';
import 'package:lachesis/features/settings/photo_storage_screen.dart';
import 'package:lachesis/core/services/sample_data_service.dart';
import 'package:lachesis/features/settings/settings_pages.dart';
import 'package:lachesis/features/settings/settings_screen.dart';
import 'package:lachesis/features/settings/theme_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/data/support.dart';
import '../../helpers/isar_test_helper.dart';
import '../../kit/kit_helpers.dart';

Widget app(Env env, Widget home, {ThemeData? theme, double scale = 1, Map<String, Object> prefs = const {}}) {
  return ProviderScope(
    overrides: [
      isarProvider.overrideWithValue(env.isar),
      sharedPreferencesProvider.overrideWithValue(env.read(sharedPreferencesProvider)),
      // Plain Isar queries started in the fake-async zone never complete, so these one-shot
      // counts are stubbed. The streams the screens watch run against the real database.
      sampleCountsProvider.overrideWith((_) async => const SampleCounts()),
      photoStatsProvider.overrideWith((_) async => const PhotoStats(0, 0, 0, 0, [])),
      backupStatsProvider.overrideWith((_) async => (trackers: 0, entries: 0)),
      csvRowsProvider.overrideWith((_, id) async => 12),
    ],
    child: MaterialApp(
      theme: theme ?? AppTheme.light,
      debugShowCheckedModeBanner: false,
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
        child: MotionHost(child: c!),
      ),
      home: home,
    ),
  );
}

/// Lets real Isar queries deliver. Each query a provider awaits needs one real turn and one
/// frame in the fake-async zone, so this alternates the two many times.
Future<void> settle(WidgetTester t) async {
  for (var i = 0; i < 40; i++) {
    await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
    await t.pump(const Duration(milliseconds: 100));
  }
}

const water = TrackerDraft(
  name: 'Water',
  kind: TrackerKind.counter,
  icon: 'water_drop',
  color: 'blue',
  config: TrackerConfig(target: 8, targetIs: TargetIs.goal),
);

void main() {
  setUpAll(loadFonts);

  for (final scale in [1.0, 2.0]) {
    for (final dark in [false, true]) {
      final tag = 'x$scale ${dark ? 'dark' : 'light'}';
      testWidgets('screens fit without overflow, $tag', (t) async {
        phone(t, bottom: 48, height: 780);
        final env = (await t.runAsync(Env.open))!;
        addTearDown(() => t.runAsync(env.close));
        final theme = dark ? AppTheme.dark : AppTheme.light;

        Future<void> show(Widget w) async {
          await t.pumpWidget(app(env, w, theme: theme, scale: scale));
          await settle(t);
          expect(t.takeException(), isNull, reason: '$w');
        }

        await show(const OnboardingScreen());
        for (final next in ['Next', 'Next', 'Next', 'Next']) {
          await t.tap(find.text(next));
          await settle(t);
          await t.pump(const Duration(seconds: 3)); // the scene plays out
          expect(t.takeException(), isNull);
        }
        await show(const HomeScreen()); // empty
        // No trackers yet: New tracker works, Log entry shows but is off.
        expect(find.text('New tracker'), findsOneWidget);
        expect(t.widget<Pressable>(find.ancestor(of: find.text('Log entry'), matching: find.byType(Pressable)).first).enabled, isFalse);
        await t.tap(find.text('Log entry')); // greyed, but a tap says why
        await t.pump(const Duration(milliseconds: 400));
        expect(find.text('Add a tracker first, then log to it.'), findsOneWidget);
        dismissLachesisSnackBar();
        await t.pump(const Duration(milliseconds: 400));
        await t.runAsync(() async {
          await env.trackers.create(water);
          await env.trackers.create(logDraft());
          await env.trackers.create(const TrackerDraft(name: 'Trip', kind: TrackerKind.countdown, config: TrackerConfig()));
        });
        await show(const HomeScreen());
        expect(find.text('Water'), findsOneWidget);
        await show(const MoreScreen());
        await show(const SettingsScreen());
        await show(const LookScreen());
        await show(const ThemeScreen());
        await show(const PreferencesScreen());
        await show(const ReminderSettingsScreen());
        await show(const SecurityScreen());
        await show(const BackupScreen());
        await show(const SampleScreen());
        await t.pumpWidget(const SizedBox());
      });
    }
  }

  for (final (link, back) in [('/tracker/1', 'Back'), ('/new', 'Close'), ('/coming-up', 'Back')]) {
    testWidgets('$link opened by a widget or notification goes back to Home', (t) async {
      phone(t, bottom: 48, height: 780);
      final env = (await t.runAsync(Env.open))!;
      addTearDown(() => t.runAsync(env.close));
      SharedPreferences.setMockInitialValues({});
      final prefs = (await t.runAsync(SharedPreferences.getInstance))!;
      await t.runAsync(() => env.trackers.create(water));
      final router = createRouter(initial: link);
      await t.pumpWidget(ProviderScope(
        overrides: [isarProvider.overrideWithValue(env.isar), sharedPreferencesProvider.overrideWithValue(prefs)],
        child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
      ));
      await settle(t);
      expect(find.text('Log entry').hitTestable(), findsNothing);
      await t.tap(find.bySemanticsLabel(back).hitTestable().first);
      await settle(t);
      expect(find.text('Log entry').hitTestable(), findsOneWidget);
      // The faint drawing on each button stays clear of its icon.
      for (final icon in [Icons.edit_note_rounded, Icons.add_rounded]) {
        final tile = find.ancestor(of: find.text(icon == Icons.add_rounded ? 'New tracker' : 'Log entry'), matching: find.byType(Stack)).first;
        final glyphs = find.descendant(of: tile, matching: find.byIcon(icon));
        // Inside the tinted box around the icon: 10 dp of it on each side.
        expect(t.getCenter(glyphs.first).dx - t.getSize(glyphs.first).width / 2, greaterThan(t.getRect(glyphs.last).right + 1));
      }
      await t.pumpWidget(const SizedBox());
      await settle(t); // queries in flight would stall closing the database
    });
  }

  testWidgets('a link that arrives while the app starts wins over the old one', (t) async {
    final early = EarlyLink();
    t.binding.addObserver(early);
    await t.binding.defaultBinaryMessenger.handlePlatformMessage(
      'flutter/navigation',
      const JSONMethodCodec().encodeMethodCall(const MethodCall('pushRouteInformation', {'location': '/tracker/3?day=1', 'state': null})),
      (_) {},
    );
    t.binding.removeObserver(early);
    expect(early.route, '/tracker/3?day=1');

    t.platformDispatcher.defaultRouteNameTestValue = '/tracker/2';
    addTearDown(t.platformDispatcher.clearDefaultRouteNameTestValue);
    final router = createRouter(initial: early.route);
    expect(router.routeInformationProvider.value.uri.toString(), '/tracker/3?day=1');
  });

  testWidgets('units are picked in a sheet', (t) async {
    phone(t, bottom: 48, height: 780);
    final env = (await t.runAsync(Env.open))!;
    addTearDown(() => t.runAsync(env.close));
    await t.pumpWidget(app(env, const PreferencesScreen()));
    await settle(t);
    expect(find.text('Metric'), findsOneWidget);
    await t.tap(find.text('Metric'));
    await settle(t);
    await t.tap(find.text('Imperial'));
    await settle(t);
    expect(find.text('Metric'), findsNothing);
    expect(find.text('Imperial'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
  });

  testWidgets('a theme family is remembered and leaves the wallpaper colours', (t) async {
    SharedPreferences.setMockInitialValues({'lachesis_wallpaper': true, 'lachesis_wallpaper_seed': 0xFF8E4585});
    final prefs = (await t.runAsync(SharedPreferences.getInstance))!;
    final c = ProviderContainer(overrides: [sharedPreferencesProvider.overrideWithValue(prefs)]);
    addTearDown(c.dispose);
    expect(c.read(settingsProvider).look.seed, const Color(0xFF8E4585));
    await c.read(settingsProvider.notifier).setFamily(ThemeFamily.fern);
    expect(c.read(settingsProvider).look, (family: ThemeFamily.fern, expressive: true, pureBlack: false, seed: null));
    expect(SettingsState.fromPrefs(prefs).family, ThemeFamily.fern);
  });

  testWidgets('+1 changes the count and Undo reverts it', (t) async {
    phone(t, bottom: 48, height: 780);
    final env = (await t.runAsync(Env.open))!;
    addTearDown(() => t.runAsync(env.close));
    final sem = t.ensureSemantics();
    await t.runAsync(() => env.trackers.create(water));
    await t.pumpWidget(app(env, const HomeScreen()));
    await settle(t);

    Future<int> today() async => (await t.runAsync(() async {
      final id = (await env.trackers.active()).first.id;
      return env.entries.counterToday(id);
    }))!;

    expect(await today(), 0);
    await t.tap(find.bySemanticsLabel('Add one to Water'));
    await drainIsarWrites(t, env.isar);
    await settle(t);
    expect(await today(), 1);
    expect(find.text('Undo'), findsOneWidget);
    await t.tap(find.text('Undo'));
    await drainIsarWrites(t, env.isar);
    await settle(t);
    expect(await today(), 0);
    await t.pumpWidget(const SizedBox());
    sem.dispose();
  });

  testWidgets('lock cover shows after 30 s in the background, not after 5 s', (t) async {
    phone(t);
    final env = (await t.runAsync(Env.open))!;
    addTearDown(() => t.runAsync(env.close));
    SharedPreferences.setMockInitialValues({'lachesis_app_lock': true});
    final prefs = await t.runAsync(SharedPreferences.getInstance);
    var now = DateTime(2026, 1, 1, 9);
    authOverride = (_) async => false;
    addTearDown(() => authOverride = null);
    await t.pumpWidget(ProviderScope(
      overrides: [
        isarProvider.overrideWithValue(env.isar),
        sharedPreferencesProvider.overrideWithValue(prefs!),
        lockClockProvider.overrideWithValue(() => now),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        home: const LockHost(child: Scaffold(body: Text('content'))),
      ),
    ));
    await t.pump();
    // Starts locked.
    expect(find.text('Lachesis is locked'), findsOneWidget);
    final c = ProviderScope.containerOf(t.element(find.byType(LockHost)));
    c.read(appLockedProvider.notifier).state = false;
    await t.pump();
    expect(find.text('Lachesis is locked'), findsNothing);

    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = now.add(const Duration(seconds: 5));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(find.text('Lachesis is locked'), findsNothing);

    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = now.add(const Duration(seconds: 31));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pump();
    expect(find.text('Lachesis is locked'), findsOneWidget);
    expect(find.text('content'), findsOneWidget, reason: 'the app stays under the cover');
  });

  testWidgets('back on the lock cover never reaches the page underneath', (t) async {
    phone(t);
    SharedPreferences.setMockInitialValues({'lachesis_app_lock': true});
    final prefs = await t.runAsync(SharedPreferences.getInstance);
    authOverride = (_) async => false;
    addTearDown(() => authOverride = null);
    final router = GoRouter(initialLocation: '/a/b', routes: [
      GoRoute(path: '/a', builder: (_, _) => const Text('first'), routes: [GoRoute(path: 'b', builder: (_, _) => const Text('second'))]),
    ]);
    addTearDown(router.dispose);
    await t.pumpWidget(ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs!)],
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router, builder: (_, child) => LockHost(child: child!)),
    ));
    await t.pumpAndSettle();
    expect(find.text('Lachesis is locked'), findsOneWidget);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('second'), findsOneWidget);
  });
}
