import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'app/router.dart';
import 'core/database/isar_service.dart';
import 'core/database/migrations.dart';
import 'core/motion/motion_level.dart';
import 'core/services/native_bridge.dart';
import 'core/services/photo_service.dart';
import 'core/services/service_providers.dart';
import 'core/services/settings.dart';
import 'core/services/snapshot_service.dart';

Future<void> main() async {
  final early = EarlyLink();
  WidgetsFlutterBinding.ensureInitialized().addObserver(early);
  unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));

  final route = PlatformDispatcher.instance.defaultRouteName;
  // The widget configuration activity is a second engine: no onboarding, no migrations,
  // no inbox, no background chores. It only reads and writes widget settings.
  final isConfig = route.startsWith('/widget-config');

  final (prefs, isar, lowRam) = await (SharedPreferences.getInstance(), IsarService.open(), NativeBridge.isLowRam()).wait;
  if (!isConfig) await runMigrations(prefs);
  final settings = SettingsState.fromPrefs(prefs);

  final container = ProviderContainer(overrides: [
    isarProvider.overrideWithValue(isar),
    sharedPreferencesProvider.overrideWithValue(prefs),
    lowRamProvider.overrideWith((_) => lowRam),
    reduceMotionProvider.overrideWith((_) => settings.reduceMotion),
  ]);

  if (!isConfig) {
    try {
      if ((await NativeBridge.readInbox()).isNotEmpty) await container.read(inboxServiceProvider).drain();
    } catch (_) {}
  }

  WidgetsBinding.instance.removeObserver(early); // the router listens from here
  final link = early.route ?? route;
  final initial = isConfig
      ? route
      : !settings.onboarded
          ? '/onboarding'
          : link.isEmpty
              ? '/'
              : link;

  runApp(UncontrolledProviderScope(
    container: container,
    child: LachesisApp(initialLocation: initial, isWidgetConfig: isConfig),
  ));

  if (!isConfig) {
    WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(_afterFirstFrame(container)));
  }
}

/// Everything that is not needed to draw the first screen, after it has settled.
Future<void> _afterFirstFrame(ProviderContainer c) async {
  await Future<void>.delayed(const Duration(milliseconds: 1500));
  final jobs = <Future<void> Function()>[
    loadAppVersion,
    () => PhotoService.sweepStray(c.read(isarProvider)),
    () => c.read(snapshotServiceProvider).flush(),
  ];
  for (final job in jobs) {
    try {
      await job();
    } catch (_) {}
    await Future<void>.delayed(const Duration(milliseconds: 50));
  }
}
