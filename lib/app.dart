import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'app/router.dart';
import 'core/data/providers.dart';
import 'core/motion/motion.dart';
import 'core/services/native_bridge.dart';
import 'core/services/service_providers.dart';
import 'core/services/settings.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/day.dart';
import 'features/home/coming_up_screen.dart' show firedTodayProvider;
import 'features/home/home_providers.dart';
import 'features/lock/lock_host.dart';

/// The app: theme, motion level, the router (built once), the app lock and the work that
/// follows coming back to the app.
class LachesisApp extends ConsumerStatefulWidget {
  const LachesisApp({this.initialLocation, this.isWidgetConfig = false, super.key});

  final String? initialLocation;
  final bool isWidgetConfig;

  @override
  ConsumerState<LachesisApp> createState() => _LachesisAppState();
}

class _LachesisAppState extends ConsumerState<LachesisApp> with WidgetsBindingObserver {
  late final GoRouter _router = createRouter(initial: widget.initialLocation);
  int _day = dayOf(DateTime.now());

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _armMidnight();
    LachesisHaptics.enabled = ref.read(settingsProvider).vibrate;
    if (!widget.isWidgetConfig) {
      WidgetsBinding.instance.addPostFrameCallback((_) => NativeBridge.setRecentsHidden(ref.read(settingsProvider).hideInRecents));
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _midnight?.cancel();
    _router.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || widget.isWidgetConfig) return;
    _drainInbox();
    ref.invalidate(firedTodayProvider);
    if (ref.read(settingsProvider).wallpaper) ref.read(settingsProvider.notifier).refreshWallpaper();
    _checkDay();
    _armMidnight();
  }

  Timer? _midnight;

  /// One timer for the whole app. It stands still while the phone sleeps, so coming back re-arms it.
  void _armMidnight() {
    _midnight?.cancel();
    final n = DateTime.now();
    _midnight = Timer(DateTime(n.year, n.month, n.day + 1).difference(n) + const Duration(seconds: 1), () {
      _checkDay();
      _armMidnight();
    });
  }

  void _checkDay() {
    final today = dayOf(DateTime.now());
    if (today != _day) {
      _day = today;
      ref.read(todayProvider.notifier).state = today;
      ref.invalidate(dueSoonProvider);
      ref.invalidate(trackerSummaryProvider);
    }
  }

  Future<void> _drainInbox() async {
    try {
      if ((await NativeBridge.readInbox()).isNotEmpty) await ref.read(inboxServiceProvider).drain();
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final mode = ref.watch(settingsProvider.select((s) => s.themeMode));
    final look = ref.watch(settingsProvider.select((s) => s.look));
    ref.listen(settingsProvider.select((s) => s.reduceMotion), (_, v) => ref.read(reduceMotionProvider.notifier).state = v);
    ref.listen(settingsProvider.select((s) => s.vibrate), (_, v) => LachesisHaptics.enabled = v);
    if (!widget.isWidgetConfig) {
      ref.listen(settingsProvider.select((s) => s.hideInRecents), (_, v) => NativeBridge.setRecentsHidden(v));
    }

    return MaterialApp.router(
      title: 'Lachesis',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.of(look, Brightness.light),
      darkTheme: AppTheme.of(look, Brightness.dark),
      themeMode: mode,
      // The ripple reveals the new theme, so there is no fade underneath it.
      themeAnimationDuration: Duration.zero,
      routerConfig: _router,
      builder: (context, child) {
        final dark = Theme.of(context).brightness == Brightness.dark;
        return MotionHost(
          child: ThemeRipple(
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n is ScrollStartNotification || n is ScrollUpdateNotification) {
                  LachesisHaptics.scrolling = true;
                } else if (n is ScrollEndNotification) {
                  LachesisHaptics.scrolling = false;
                }
                return false;
              },
              child: AnnotatedRegion<SystemUiOverlayStyle>(
                value: SystemUiOverlayStyle(
                  statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
                  statusBarBrightness: dark ? Brightness.dark : Brightness.light,
                  systemNavigationBarIconBrightness: dark ? Brightness.light : Brightness.dark,
                ),
                child: ColoredBox(
                  color: Theme.of(context).colorScheme.surface,
                  child: LockHost(enabled: !widget.isWidgetConfig, child: child!),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
