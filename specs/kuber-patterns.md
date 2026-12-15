# Kuber patterns

What Lachesis copies, from where, and what it deliberately does differently. Read from the code on 16 Dec 2026 (Kuber `main` at 19c1663, Mull `main` at f971d49). Where Kuber's docs and code disagree, the code wins (§8).

- **K:** `/Users/gautam/Desktop/Projects/Personal/Kuber - Expense Manager/kuber`
- **M:** `/Users/gautam/Desktop/Projects/Personal/Mull`

**Copy rule.** Kuber decides look and values. Mull is the easier file to copy from where the polish prompt says its version is the fixed one. Mull's kit has almost no links into its features (only `app_header.dart` does), but Mull is on Riverpod 3, go_router 18 and Drift. Lachesis uses **Kuber's** versions, so provider code in copied Mull files is adapted.

## 1. Versions

| | Kuber | Lachesis |
|---|---|---|
| Flutter / Dart | 3.47.6 / 3.13.5 (`sdk: ^3.11.1`) | same |
| State | `flutter_riverpod` ^2.6.1, `Notifier`/`AsyncNotifier` | same |
| DB | `isar_community` ^3.3.2 | same. Its arm64 library is 16 KB page aligned (checked) |
| Router | `go_router` ^14.8.1 | same |
| Charts | `fl_chart` ^1.2.0, plus the custom `ExpressiveChart` | `fl_chart` for line and bars. Small painters for the thread, sparkline and heatmaps |
| Android | AGP 9.0.1, Gradle 9.1.0, compile and target 36, min 24, JVM 17, R8 full mode | same |

## 2. Copy map

### Core
| Kuber or Mull file | Lachesis file | Rename and changes |
|---|---|---|
| K `core/theme/app_theme.dart` (`KuberSpace`, `KuberShape`, `KuberMotion`) | `core/theme/tokens.dart` | `LachesisSpace`, `LachesisShape`, `LachesisMotion`. Same values |
| K `core/theme/app_theme.dart` (`AppTheme._build`) | `core/theme/app_theme.dart` | One palette from the handoff: light, dark, pure black. Extra roles (warning, alias colours, chart area, tile pairs) in one `ThemeExtension`, `LachesisColors` |
| K `core/theme/app_text_styles.dart`, `core/utils/locale_font.dart` | `core/theme/typography.dart` | Inter and JetBrains Mono as pubspec fonts. No regional fallbacks |
| M `core/motion/*` (all 14) | `core/motion/*` | Motion level from Mull, without Kuber's setting |
| K `core/motion/chart_draw_in.dart` | `core/motion/chart_draw_in.dart` | as is |
| K `app.dart` 650 to 710 (ripple wiring) | `app.dart` | as is. The ripple itself comes with the motion kit |
| K `core/utils/breakpoints.dart` | `core/utils/insets.dart` | `navBarBottomPadding`, `systemNavBarInset` |
| K `core/utils/icon_mapper.dart` | `core/utils/icon_mapper.dart` | Constant `Icons.*` map, so tree shaking keeps working. Only Lachesis icons |
| K `core/utils/prefs_keys.dart` | same | Keys prefixed `lachesis_` from the start |
| K `core/database/isar_service.dart`, `base_repository.dart` | same | No web |
| K `core/services/save_file_service.dart`, `biometric_service.dart` | same | |
| K `core/services/home_widget_bridge.dart`, `widget_sync_plan.dart`, `widget_sync_service.dart` | same | Only the pattern of the sync service: debounce, then skip unchanged payloads |
| K `pro/feature_gates/pro_gate.dart` | `core/entitlements/entitlements.dart` | `Feature` enum and `isEnabled(f) => true`. No provider, no sheet, no billing. About 10 lines |

### Shared widgets
| Source | Lachesis |
|---|---|
| M `shared/widgets/app_header.dart` (1,154 lines, trimmed to what we use) | `LachesisHeader`: pill header and `HeaderSearchBar` |
| M `app_button.dart`, `app_icon_button.dart` | `AppButton`, `AppIconButton` |
| M `chips.dart` | `LachesisChip`, `SegmentedToggle` |
| M `app_menu.dart` | `LachesisMenu` |
| M `app_bottom_sheet.dart` | `LachesisSheet` (the held slide) |
| M `app_snackbar.dart` | `showLachesisSnackBar`, with Undo |
| M `fields.dart` | `LachesisField`, `SearchField` |
| K `kuber_list.dart` | `LachesisCard`, `LachesisGroup`, rows |
| K `kuber_form_widgets.dart` 1418 | `LachesisFormScaffold` |
| K `when_picker.dart` | date and time pickers |
| K `icon_color_picker_sheet.dart`, `category_icon.dart` | `IconColorPickerSheet`, `TrackerTile` |
| K `animated_amount.dart` | `RollingNumber` |
| K `kuber_shape_loader.dart`, `kuber_skeleton.dart`, `kuber_empty_state.dart`, `section header` | same |
| K `settings_pages.dart` rows, `more_screen.dart` | More and Settings |
| M `app/nav_bar.dart`, `app/nav_shell.dart` (`BranchStack`, `WarmTab`) | `app/nav_bar.dart`, `app/nav_shell.dart` |
| K `features/onboarding/` | `features/onboarding/` |
| K `features/upcoming_events/widgets/upcoming_calendar.dart`, `upcoming_day_cell.dart` | Month pager and cells for the Calendar tab and the date picker. Its classes are private to the feature, so this is an adaptation |

### Android
| Kuber file | Use |
|---|---|
| `MainActivity.kt` | `FlutterFragmentActivity` (biometric needs it), `enableEdgeToEdge()` before `super.onCreate`, splash theme sync |
| `widgets/WidgetUi`, `WidgetUpdater`, `WidgetScheme`, `WidgetConfig`, `WidgetData`, `WidgetScheduler`, `WidgetSettingsActivity`, `KuberWidgetProvider` | The whole configurable widget base |
| `widgets/RangeSwitchReceiver.kt` | The shape of a receiver that acts without opening the app |
| `res/values*/styles.xml`, `values-v31/` | Launch themes. Splash per J2 and the icon handoff |
| `app/build.gradle.kts`, `gradle.properties`, `proguard-rules.pro` | R8, resource shrinking, ABI filter, signing. Without Block Store |
| `specs/design/.../icon/android/` layout | Same file set for the Lachesis icon, made from `icon/src/*.svg` |

## 3. Patterns to follow

1. **Navigation.** `StatefulShellRoute` with a `navigatorContainerBuilder` (K `app_router.dart` 401). It is not an `indexedStack`. The container is Mull's `BranchStack`, which slides whole pages and can warm a tab.
2. **Bottom padding contract.** Every tab's scroll view ends with `navBarBottomPadding(context)` = `max(system inset, 22) + 86`, which is 108 with gestures. Form pages do not need it.
3. **Three-button nav.** Kuber's pill sits exactly on top of a 48 dp bar and touches it. Mull lifts it 8 dp (`liftOf`). We use Mull's, and the padding helper adds the same lift. Sticky bars read `systemNavBarInset`, because a `Scaffold` zeroes `padding.bottom` for its body.
4. **Form pages.** Button in the layout, 24 dp fade above it. Space under the button is inset + 16 dp with the keyboard closed, 16 dp open (polish prompt L12). Kuber uses the larger of the two.
5. **Theme before first frame.** Preferences are read in `main()` and passed as provider overrides. `themeAnimationDuration` is zero, the ripple does the change.
6. **Theme cache.** Kuber caches two `ThemeData` in the app's state, keyed by family and options. With one palette this becomes three lazy `static final` values.
7. **Greeting.** Before 12 Morning, before 17 Afternoon, else Evening (K `dashboard_screen.dart` 56). Without a name: just "Morning".
8. **Widgets.** Dart writes JSON into native preferences through one channel, then sends an update broadcast. Options are stored per widget id. Native code redraws at midnight and on date or timezone change.
9. **Repository pattern.** Widgets never touch Isar. Writes go in one `writeTxn` per user action.

## 4. Performance rules we follow

From K `specs/performance.md`, `v7.0.0-c/performance.md` and the polish prompt, Part H.

1. Watch narrowly with `.select()`. Never a whole settings object in a screen's build.
2. Derived maps live in providers, not in `build`.
3. No Isar call in `build`. No query per row. Load once, pass down.
4. Every filtered property is indexed. Two-field filters get a composite index.
5. Lists over about 30 rows are lazy. No `ref.watch` inside an item builder.
6. No `DateFormat` or parsing inside a row. Formatters are cached.
7. `RepaintBoundary` around charts in scroll views and around things that animate alone. Not everywhere.
8. Nothing non-critical before the first frame. On-open work waits for Kuber's settle delay (1,620 ms), tab warming comes 1.5 s later.
9. UI isolate budget is 8.3 ms. Over about 10 ms goes to another isolate, using Kuber's pattern: `Isolate.run` opens its own Isar on the same folder (K `transaction_repository.dart` 36).
10. Platform channel handlers do I/O on a background executor.
11. Fonts only from pubspec. No runtime font load.
12. Images decode at display size. Lists use the stored thumbnail, never the full photo.
13. Cancel subscriptions and timers, dispose controllers.
14. Measure in profile mode, with semantics off in the harness.

## 5. Where we cannot copy Kuber

Kuber does not have these, or has them in a form that does not fit.

| Topic | What Kuber does | What Lachesis does |
|---|---|---|
| **Re-locking** | After one unlock the app stays unlocked until the process dies (`resetSessionAuth` is never called). Kuber's own spec asks for 30 s | Locks again after 30 s in the background. Per tracker and for the whole app |
| **Backup format** | One JSON file. Attachments are stored only as paths, so the files are **not** in the backup | Zip with data and photos |
| **Backup version** | Writes `version: 5`, never checks it on restore | Checked, newer files refused |
| **Reminders** | `flutter_local_notifications`, text fixed when scheduled, `tz.local` never set | Native receiver, see `plan.md` D2 |
| **Widget action without opening the app** | None writes data. Range chips only change a display setting | New: native inbox, see `plan.md` §5 |
| **Sparkline on a widget** | None | Small bitmap in `Charts.kt` style |
| **Chart downsampling** | None, it pages by scrolling | New, about 25 lines |
| **Share as image** | Captures what is on screen | Renders the card offscreen at a fixed size |
| **Attachment size** | `image_picker` at 1920 px, quality 85, 5 MB cap | Own native compression, so the original size is known and the thumbnail is made in the same pass |
| **Android auto backup** | Left on (manifest default) | **Off.** The Privacy screen says data stays on the phone |
| **INTERNET permission** | Declared | Not in the release build |

## 6. Not copied

Accent families, wallpaper colours and Expressive colours (the handoff has one palette). Kuber's two More layouts, nav bar styles, swipe modes and tablet rail. Languages and ARB files. Tutorial sandbox. Pro, billing and trial. The FAB. `dynamic_color`, `flutter_quill`, `pdf`, `speech_to_text`, `cryptography`, `flutter_svg`, `http`, `open_filex`, `in_app_purchase`.

## 7. Tests we copy

- `test/helpers/isar_test_helper.dart`: temp Isar per test.
- `test/helpers/golden_fonts.dart` and the golden pattern.
- `integration_test/perf_*` and `test_driver/perf_driver.dart`, from Mull (`perf_test.dart`, `perf_feel_test.dart`).
- `tool/generate_icons_test.dart` for splash and legacy icon images.

## 8. Where Kuber's docs are out of date

Follow the code, not these.

- `KuberRadius`, `KuberSpacing`, `KuberPageHeader` in CLAUDE.md do not exist. The code has `KuberShape`, `KuberSpace` and `KuberAppBar`. Sheets use radius 28, not 12.
- CLAUDE.md describes "Vault", 7 colour families. The code has 17.
- CLAUDE.md says `ShellRoute`. It is `StatefulShellRoute`.
- `KuberSpace.navClearance` (108) is never used. The real helper is `navBarBottomPadding`.
- "Cold start ~120 ms" has no definition. Every recorded `TotalTime` in the repo is 0.9 to 6.1 s, on emulators. We will define our own numbers.
- The tile pairs are described as T90/T40. The code uses T92/T28. Lachesis uses the fixed hex pairs from the handoff.
