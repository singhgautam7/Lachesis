import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/backup/backup_screen.dart';
import '../features/builder/edit_tracker_screen.dart';
import '../features/builder/new_tracker_screen.dart';
import '../features/calculated/formula_guide_screen.dart';
import '../features/calendar/calendar_screen.dart';
import '../features/detail/compare_screen.dart';
import '../features/detail/entries_screen.dart';
import '../features/detail/entry_filter.dart';
import '../features/detail/entry_filter_screen.dart';
import '../features/detail/entry_screen.dart';
import '../features/detail/tracker_screen.dart';
import '../features/entry/entry_form_screen.dart';
import '../features/help/how_to_use_screen.dart';
import '../features/home/coming_up_screen.dart';
import '../features/home/home_screen.dart';
import '../features/insights/insights_screen.dart';
import '../features/more/about_screen.dart';
import '../features/more/more_screen.dart';
import '../features/more/privacy_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/reminders/reminders_screen.dart';
import '../features/sample/sample_screen.dart';
import '../features/settings/photo_storage_screen.dart';
import '../features/settings/settings_pages.dart';
import '../features/settings/settings_screen.dart';
import '../features/settings/theme_screen.dart';
import '../features/share/share_card_screen.dart';
import '../features/trackers/archived_screen.dart';
import '../features/trackers/search_screen.dart';
import '../features/trackers/trackers_screen.dart';
import '../features/widgets/widget_config_screen.dart';
import '../features/widgets/widget_preview.dart' show kWidgetKinds;
import '../features/widgets/widgets_screen.dart';
import 'nav_shell.dart';

final rootNavigatorKey = GlobalKey<NavigatorState>(debugLabel: 'root');

int _id(GoRouterState s, [String key = 'id']) => int.tryParse(s.pathParameters[key] ?? '') ?? -1;
int? _q(GoRouterState s, String key) => int.tryParse(s.uri.queryParameters[key] ?? '');

/// The link that opened the app when Android had closed it in the background. The app then starts on the
/// link it was first opened with, and the new one arrives before there is a router to hear it.
class EarlyLink with WidgetsBindingObserver {
  String? route;

  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) async {
    route = routeInformation.uri.toString();
    return true;
  }
}

/// Every route of `specs/contracts.md` section 4. Tabs keep their state, everything else is
/// pushed above the shell. [initial] is the deep link or `/onboarding`.
GoRouter createRouter({String? initial, GoRouterRedirect? redirect, Listenable? refresh}) {
  GoRoute page(String path, Widget Function(GoRouterState s) build, [List<RouteBase> routes = const []]) => GoRoute(
    path: path,
    parentNavigatorKey: rootNavigatorKey,
    // Keyed by the real location: a link from one tracker to another (a notification) opens a new
    // page, and takes sheets and state of the old one with it.
    pageBuilder: (_, s) => MaterialPage<void>(key: ValueKey('${s.pageKey.value} ${s.matchedLocation}'), name: path, child: build(s)),
    routes: routes,
  );
  StatefulShellBranch tab(String path, Widget child, [List<RouteBase> routes = const []]) =>
      StatefulShellBranch(routes: [GoRoute(path: path, builder: (_, _) => child, routes: routes)]);

  return GoRouter(
    navigatorKey: rootNavigatorKey,
    initialLocation: initial ?? '/',
    overridePlatformDefaultLocation: true, // it may be an old link, see [EarlyLink]
    redirect: redirect,
    refreshListenable: refresh,
    errorBuilder: (_, _) => const HomeScreen(),
    routes: [
      StatefulShellRoute(
        builder: (_, _, shell) => shell,
        navigatorContainerBuilder: (_, shell, children) => NavShell(shell: shell, children: children),
        branches: [
          // Under Home, so a page opened by a widget or notification has Home to go back to.
          tab('/', const HomeScreen(), [
            page('new', (_) => const NewTrackerScreen()),
            page('tracker/:id', (s) => TrackerScreen(trackerId: _id(s)), [
              page('log', (s) => EntryFormScreen(trackerId: _id(s), day: _q(s, 'day'), entryId: _q(s, 'entry'))),
              page('entries', (s) => EntriesScreen(trackerId: _id(s), initial: s.extra is EntryFilter ? s.extra! as EntryFilter : EntryFilter.empty), [
                page('filter', (s) => EntryFilterScreen(trackerId: _id(s), initial: s.extra is EntryFilter ? s.extra! as EntryFilter : EntryFilter.empty)),
              ]),
              page('entry/:entryId', (s) => EntryScreen(trackerId: _id(s), entryId: _id(s, 'entryId'))),
              page('compare', (s) => CompareScreen(trackerId: _id(s), fieldNo: _q(s, 'field'), a: _q(s, 'a'), b: _q(s, 'b'))),
              page('edit', (s) => EditTrackerScreen(trackerId: _id(s))),
              page('reminders', (s) => RemindersScreen(trackerId: _id(s))),
              page('share', (s) => ShareCardScreen(trackerId: _id(s))),
            ]),
            page('search', (_) => const SearchScreen()),
            page('archived', (_) => const ArchivedScreen()),
            page('coming-up', (_) => const ComingUpScreen()),
            page('settings', (_) => const SettingsScreen(), [
              page('look', (_) => const LookScreen()),
              page('theme', (_) => const ThemeScreen()),
              page('preferences', (_) => const PreferencesScreen()),
              page('reminders', (_) => const ReminderSettingsScreen()),
              page('security', (_) => const SecurityScreen()),
              page('photos', (_) => const PhotoStorageScreen()),
            ]),
            page('widgets', (_) => const WidgetsScreen(), [
              page(':kind', (s) {
                final kind = s.pathParameters['kind']!;
                return kWidgetKinds.any((k) => k.$1 == kind) ? WidgetConfigurator(kind: kind) : const WidgetsScreen();
              }),
            ]),
            page('guide', (_) => const FormulaGuideScreen()),
            page('how-to-use', (_) => const HowToUseScreen()),
            page('sample', (_) => const SampleScreen()),
            page('backup', (_) => const BackupScreen()),
            page('privacy', (_) => const PrivacyScreen()),
            page('about', (_) => const AboutScreen()),
          ]),
          tab('/trackers', const TrackersScreen()),
          tab('/calendar', const CalendarScreen()),
          tab('/insights', const InsightsScreen()),
          tab('/more', const MoreScreen()),
        ],
      ),
      page('/onboarding', (_) => const OnboardingScreen()),
      page('/widget-config', (s) => WidgetConfigScreen(widgetId: _q(s, 'widgetId') ?? -1)),
    ],
  );
}
