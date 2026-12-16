# Lachesis

Offline Android app to track anything: numbers, moments, counts, streaks, countdowns, collections, expiry dates. Package `com.grs.lachesis`. No account, no analytics, no ads, no internet permission. Sibling of Kuber (expenses), Horae (clock) and Mull.

**Status: v1 built** on `feature/v1` (2026-12-16). All phases of `plan.md` are in. Not yet run on a real phone. Frame times: run `tool/timing_main.dart` in profile mode with a GPU emulator (`-gpu host`) and read `FRAMES` in logcat.

## Read before you start

| File | For |
|---|---|
| `specs/plan.md` | Phases, decisions, targets, risks |
| `specs/requirements.md` | What the app must do |
| `specs/kuber-patterns.md` | What to copy from Kuber and Mull, and what not to |
| `specs/data-model.md` | **Before touching collections, fields, units or backup** |
| `specs/formula-engine.md` | **Before touching calculated fields** |
| `specs/presets.md` | Presets and sample data |
| `specs/contracts.md` | Routes, native bridge, snapshot shape |
| `specs/ui-kit.md`, `specs/data-api.md` | Every public widget and provider. Generated, rerun `python3 tool/api_docs.py` after changing one |
| `specs/design/Lachesis project setup-project/HANDOFF.md` | Palette, icon, components, motion. Screens are the `.dc.html` files, readable source in `gen/*.js` |
| `/Users/gautam/Desktop/Projects/Personal/Mull/specs/app-polish/app-polish-prompt-v2.md` | Family motion and polish rules, parts B, D, F, H, L, N |

Priority when they disagree: the user, `plan.md` §1 and §2, the design, the polish prompt, Kuber.

## Stack
Flutter 3.47.6 · Riverpod 2.6 (`Notifier`/`AsyncNotifier`) · Isar Community 3.3 · go_router 14 · fl_chart · Inter and JetBrains Mono (formulas only), both bundled. Android only, min 24, target 36. English only, plain Dart strings.

## Commands
```bash
flutter run
flutter analyze                       # must be clean
flutter test test/core/formula        # run only what you touched, the full suite once at the end
dart run build_runner build           # after changing a collection
flutter build apk --release --target-platform android-arm64 --obfuscate --split-debug-info=build/symbols
```

## Structure
`lib/app` (router, nav) · `lib/core` (database, formula, units, motion, theme, services, entitlements) · `lib/features/<name>` (data, providers, screens, widgets) · `lib/shared/widgets` · `assets/presets` · `android/.../lachesis` (MainActivity, PhotoCodec, inbox, reminders, widgets). Full tree in `plan.md` §4.

## Hard rules

**Look**
1. Colours come from `Theme.of(context).colorScheme` or `LachesisColors`. Never raw hex, never `Colors.*`.
2. Brass (`tertiary`) is only for "the current mark": last knot, latest point, best streak, next date. Never warnings or errors.
3. Spacing, radii and motion come from `LachesisSpace`, `LachesisShape`, `LachesisMotion`.
4. Build from `lib/shared/widgets`. No one-off buttons, chips, sheets or cards. Missing something? Add a parameter.
5. No FAB. Single choice is separate pills, the selected one a 12 dp squircle in primary.
6. Tabular figures on every number. No shadows.
7. No em dashes and no helper text that adds nothing.
7a. Headers: back (or close), title, then at most two buttons, the last one an `OverflowButton`. Only Home has three.
7b. Every tracker type and feature page has a "How to use" sheet, first in the overflow. Texts are in `features/help/guides.dart`, all listed in More, How to use. A new type or feature page needs one.
7c. Progress is `LachesisProgress` (Kuber's wave). `ThreadProgress` with its knots is only for art: About, empty states. Onboarding has its own scenes in `intro_art.dart`.
7d. The nav pill is as wide as its items and centred, like Kuber. This replaces the full-width bar in the handoff.
7e. More and Settings follow Kuber: every row icon is an `IconTile` in one tint, Settings is a plain row in More, About. Settings is an index of pages (`settings_pages.dart`), and everything about data lives there.
7f. Colours can be any `ThemeFamily` or the wallpaper, so never assume indigo. `theme_families_test.dart` checks text contrast in all of them.
7g. Pages with steps keep the header and the steps bar still and swap only what is under them (`new_tracker_screen.dart`). Back is an arrow and a button.
7h. Time is picked with Flutter's `showTimePicker`, not a sheet.

**Data**
8. Widgets never touch Isar. Repositories only, one `writeTxn` per user action.
9. Values are keyed by `fieldNo`, which is **never reused**. Same for alias letters.
10. Deleting a field archives it. Never drop stored values silently.
11. Values are stored in the field's base unit. Convert only when showing or reading input.
12. Days are grouped by `Entry.day` (local day when logged), never by converting `timestamp` again.
13. Calendar-day maths uses dates, never `Duration.inDays` on local times.
14. New collection or property: register the schema in `isar_service.dart` and the test helper, update backup, bump `kDataVersion` if old data needs a change.
15. Anything created by sample data has `isSample = true`.

**Formulas**
16. Pure Dart, no Flutter imports, no `eval`, never throws. Missing input gives an empty result, never 0.
17. Results are never stored. The cache key includes the tracker's revision.
18. Formulas see base units, not display units.

**Behaviour**
19. **Nothing is scheduled unless the user added a reminder.** No preset, prediction or sample may create one.
20. Locked trackers: values are removed in the repository, not hidden in the screen. Notifications never show their name.
21. No internet permission, no exact alarms, no media permissions. `allowBackup` stays off.
22. Features that may become Pro go through `Entitlements.isEnabled(Feature.x)`. No billing code.
23. Ask before adding a package.

## Performance
Full list in `specs/kuber-patterns.md` §4. The ones most often broken:
- `.select()` in builds, no Isar call or `DateFormat` per row, lazy lists.
- Nothing extra before the first frame. On-open work waits for the settle delay.
- Over about 10 ms of work goes to `Isolate.run` with its own Isar.
- Lists show thumbnails, decoded at display size. Charts get 200 points at most.
- Motion costs nothing when idle, stops off-screen, and follows the motion level.
- Measure in profile mode only.

## Layout traps
- Tab pages end with `navBarBottomPadding(context)`. Check gestures **and** 3-button navigation.
- Inside a `Scaffold` body the bottom padding reads 0. Sticky bars use `systemNavBarInset(context)`.
- Form pages use `LachesisFormScaffold`. Space under the button is inset + 16 dp.
- Never fade a fill from `Colors.transparent`. Use the target colour at alpha 0.
- Set `animationDuration: Duration.zero` on Material buttons, or the press morph does not show.

## Gotchas
- Kuber's CLAUDE.md is partly out of date. Trust its code. See `kuber-patterns.md` §8.
- Mull is on Riverpod 3 and Drift. Adapt its provider code.
- `image_picker` uses the Photo Picker below Android 13 only when `useAndroidPhotoPicker = true`.
- Widget and notification +1 go to the native inbox. Dart reads it on start and resume, and must confirm the ids.
- Material has no `stacks` or `function` icon. Draw them. Never add an icon font.
- The design's "1,768 days" is wrong. 14 Feb 2022 to 28 Nov 2026 is 1,748.

## Tests
`test/` mirrors `lib/`. Isar tests use `test/helpers/isar_test_helper.dart`. Pump screens with a status bar and a gesture bar, at 360 dp and the largest font. Every bug fix gets a test. Open changed goldens before accepting them.
