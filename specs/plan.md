# Lachesis: implementation plan

**Status: approved 2026-12-16** with all recommended answers. All phases run together, without stops between them.

Read with: `requirements.md`, `kuber-patterns.md`, `data-model.md`, `formula-engine.md`, `presets.md`. Visual source of truth: `design/Lachesis project setup-project/` (`HANDOFF.md`, then the three board files; `gen/*.js` is the readable source and matches the boards exactly).

---

## 1. Decisions that need your yes

Approving the plan accepts the recommendation in each row.

| # | Question | Recommendation |
|---|---|---|
| **D1** | **Reduce motion.** Settings (screen 29) has the switch. The polish prompt (B2, N16) says never add a motion setting, because a forgotten "Off" looked like a bug in Mull | **Follow the design.** Off by default, and it can only reduce motion. Android's own "Remove animations" always wins |
| **D2** | **Reminders.** Kuber uses `flutter_local_notifications`, which fixes the text when it schedules. Screen 36 shows values that must be right when the notification fires ("4 of 6 today"), a +1 button that logs without opening the app, and Snooze | **Own Kotlin receiver** (about 250 lines) that reads the snapshot the home widgets already use. One path for widget +1 and notification +1, correct after a reboot or timezone change, and two packages fewer. It differs from Kuber |
| **D3** | **Expiry trackers.** Screen 21 shows one tracker, Documents, holding Passport, licence and insurance. Screen 02 shows Passport and Driving licence as separate cards | **One tracker holds many items.** Its card shows the item that expires next, "Passport · 106 days left" |
| **D4** | **One entry per day.** Screen 11 says "A second entry replaces the first". Your brief calls it a hard error. Replacing silently can lose photos | **Open today's entry for editing** instead of a blank form. If the user moves an entry onto a taken day, a hard error offers "Edit that entry". The helper text changes to match |

## 2. Where the brief, the design and Kuber disagree

Not blocking. The right column is what I will do unless you say otherwise.

### Brief or polish prompt vs design
| Topic | What I will do |
|---|---|
| Polish prompt C wants accents, wallpaper colours and Expressive colours. The design has one palette, with Light, Dark, System and Pure black | Design. Every theme control still plays the ripple |
| Polish prompt F2 wants "Floating header" and "Show the pill" settings. Screen 29 has neither | Design. The pill header is always on |
| Haptics switch: in Kuber, not on screen 29 | None. Android's own touch feedback setting already controls it |
| Default theme: Kuber starts Light, screen 29 shows System | System |
| Milestone marks: brief says yearly, 100, 500, 1,000 days. Design says yearly, every 100, every 1,000, monthly | Design. Every 100 days already includes 500 |
| "Weekly" reminders are in the design but not in the brief | Both lists: daily, weekdays, weekly, every N days, monthly, once, N days before |

### Mistakes inside the design
| Where | Problem | Fix |
|---|---|---|
| Screen 16, handoff | "1,768 days since 14 Feb 2022" on 28 Nov 2026. The real number is **1,748**. The design's own "5 years in 78 days" agrees with 1,748 | The app computes it. 1,800 days falls on 19 Jan 2027, not 30 Dec 2026 |
| Screen 09 | The Body measurements preset has no Height, but its BMI uses `b` as height | Height added as the second field (`presets.md`) |
| Screen 25 | Insights shows "1,800 days together" while Relationship is locked | Locked trackers are left out of Insights |
| Screen 32 | "9 trackers · 412 entries" does not add up | Real counts |
| Screen 13 | A formula token reads `BMI` instead of a letter | Letters everywhere, names in messages (`formula-engine.md` §3) |

### Gaps in the design
| Gap | What I will do |
|---|---|
| Water is "5 **of 8**" and has a goal streak, Cigarettes has a **limit**. Screen 11 only offers a daily limit | Add a Limit / Goal pair above the number |
| Nothing says what the Home **bell** opens, or "Due soon · See all" | One page, **Coming up**: due soon, then today's reminders. The badge counts reminders that fired today and were not opened |
| No screen for Photo storage, Archived fields, Edit form on an existing tracker, countdown checklist editing, milestone and slip entry forms | Built from the same parts: rows, sheets, the entry form. I will show them in the phase report |
| "Reminder sound: Thread (default)": there is no sound file | The row opens Android's own sound setting for the reminder channel, with the system default |
| "Hide values in recents: blurs the preview" | Android cannot blur it reliably. The preview is blank (Android 13 and up), or the window is marked secure (older, which also blocks screenshots) |

---

## 3. Stack and packages

Same as Kuber: Flutter 3.47.6, Riverpod 2.6, Isar Community 3.3.2, go_router 14.8, fl_chart 1.2, Android only, min 24, target 36.

| Package | For | In Kuber? |
|---|---|---|
| `flutter_riverpod`, `go_router`, `isar_community` + libs, `path_provider`, `path`, `shared_preferences`, `intl`, `collection` | base | yes |
| `fl_chart` | line and bar charts | yes |
| `local_auth` | locks | yes |
| `image_picker` | Photo Picker and camera | yes |
| `file_picker` | save and open through the system picker, no storage permission | yes |
| `share_plus`, `url_launcher`, `package_info_plus` | share, links, version | yes |
| **`archive`** | backup zip | only indirectly. Pure Dart, no native code |

**Left out on purpose:** `flutter_local_notifications` and `timezone` (D2), `permission_handler` and `device_info_plus` (a few lines in our own channel), `csv` (quoting is three lines), `uuid`. No package here should add noticeable size. I will ask before adding any other.

## 4. Structure

```
lib/
  main.dart              open DB, theme prefs, drain the native inbox, runApp
  app.dart               theme, ripple, lock overlay, on-open batch
  app/                   router, nav_shell, nav_bar
  core/
    database/            isar_service, migrations, seed
    entitlements/        Feature enum, isEnabled => true
    formula/             pure Dart engine
    units/               conversion tables
    motion/ theme/ utils/
    services/            native bridge, photos, backup, csv, biometric
  features/
    home/ trackers/ builder/ entry/ calculated/ detail/ (one file per kind)
    calendar/ insights/ reminders/ share/ widgets/ more/ settings/
    onboarding/ backup/ sample/ lock/
  shared/widgets/        thread, charts, chips, sheets, rows, form
assets/  presets/  sample/  fonts/
android/…/com/grs/lachesis/  MainActivity, PhotoCodec, inbox/, reminders/, widgets/
test/    mirrors lib/     integration_test/  perf harness
```

English only, so strings are plain Dart. No ARB files.

## 5. How the hard parts work

**Off the UI isolate.** Kuber's pattern: `Isolate.run` opens its own Isar on the same folder, loads, computes and returns only the result. Used for formula evaluation over 2,000 entries, Insights, CSV, backup JSON and entry counts. Small trackers stay on the UI isolate, because starting an isolate costs more than the work.

**+1 without opening the app.** A native **inbox**, shared by the widget and the notification:
1. The receiver adds `{id, trackerId, amount, time, local day}` to a native preferences file with `commit()`.
2. It raises the count in the widget snapshot and redraws, at once, with no Flutter engine.
3. On the next start or resume, Dart reads the inbox, writes the entries in one transaction, then confirms the ids, and native deletes only those.
4. A crash between 3's write and confirm would repeat them, so an entry with the same tracker and millisecond is skipped.

The limit: until the app is next opened, taps exist only in the inbox. Nothing in the app can show stale data, because the inbox is read before the first frame (skipped when empty, so it costs one quick channel call).

**Reminders.** Dart writes the schedule rows to native preferences. Kotlin works out the next time, sets one inexact alarm per reminder (`setAndAllowWhileIdle`, no exact alarm permission), builds the text when it fires, then sets the next one. Boot, app update, time change and timezone change recompute everything. "Every N days" counts from its start date. Monthly on the 31st uses the last day of shorter months.

**Photos.** `image_picker` with the Android Photo Picker turned on (the package leaves it **off** by default below Android 13). Then `PhotoCodec.kt`, on a background thread: turn upright, scale the long edge to 1,600 px, JPEG quality 80, write a 400 px thumbnail, return sizes. The location in the photo's metadata is dropped. "Keep original photos" copies the file as it is, with a thumbnail. Pending picks are recovered if Android kills the app during the camera.

**Formula engine.** See `formula-engine.md`. Columnar, so look-backs are one pass.

**Locked trackers.** The repository returns a view without values unless unlocked, so no screen, widget or notification can leak them.

**Charts.** Over 200 points are thinned with largest-triangle-three-buckets, which keeps peaks. Range changes re-query by index.

**Calendar.** One query per month on `day`, months kept while near. The timeline pages 50 at a time.

## 6. Phases

Every phase ends with: analyzer clean, tests pass, a profile build looked at on the emulator in light and dark (gesture and 3-button nav), arm64 release APK size against the last phase, a short summary, then **stop**.

### Phase 1: Foundation
- Project, package id, build files, icon and splash from the handoff, fonts.
- Tokens, theme (light, dark, pure black), ripple, motion kit, all shared widgets.
- Router, nav shell, nav bar with five tabs, padding and inset helpers, pill header.
- Isar collections (all five, so `isSample` exists from day one), migrations with `kDataVersion`, sample-data removal logic.
- Onboarding (06), Home empty state (07), More (28), Settings (29), Privacy and About (34), app lock, entitlements.
- *Tests:* theme, motion levels, press morph, nav, insets with both nav types, header round trip, migrations, sample removal.
- *Baseline:* APK size, cold start, the perf harness.

### Phase 2: Data model and tracker builder
- Repositories, revision counter, units, validation.
- Create flow (09, 10, 11), field editor for 13 types (12), archive and restore of fields, evolution rules.
- Presets as data. Entry form (14) with Same as last time, hard errors, soft warning, past dates.
- Photos: picker, camera, compression, thumbnails, the note, Keep originals.
- Trackers tab, search, archived trackers (02, 08).
- *Tests:* validation, units, every row of the evolution table, all presets parse, field editor and entry form widget tests.
- Calculated fields in presets show `–` until Phase 3.

### Phase 3: Formula engine
- Engine first, with all its tests. Then the editor (04, 05, 13) and the guide (31).
- *Tests:* `formula-engine.md` §11, editor widget tests.

### Phase 4: Detail screens
- Log (03, 22), moment log (15), milestone (16), counter (17), abstinence (18), countdown (19), collection (20), expiry (21).
- Thread components, charts, photo compare and grid, predictions, anniversaries, per-tracker lock (27).
- *Tests:* predictions with outliers and few marks, anniversaries on 29 February, streaks, day boundary, downsampling, locked views.

### Phase 5: Calendar, Insights, Home, reminders, share
- Home (01, 07), Quick log, Coming up, Calendar (24), Insights (25), share card (26).
- Reminders (23, 36): native receiver, inbox, snooze, boot and timezone, permission page.
- Sample data content (32).
- *Tests:* next-time rules (Kotlin unit tests), inbox repeat safety, "nothing scheduled automatically", calendar queries on 50,000 entries.

### Phase 6: Widgets, backup, CSV
- Five widget types, two sizes, three styles, configurator (30, 35).
- Backup and restore (33), CSV.
- *Tests:* export → wipe → restore → identical, newer version refused, damaged zip leaves data untouched, path traversal refused, CSV quoting.

### Phase 7: Polish and release
- Polish prompt in full: parts H, I, K, L, N, and the device walkthrough of all 36 screens.
- TalkBack, contrast, largest font on 360 dp, reduce motion, low-end emulator.
- Size and startup audit, store listing, final docs.

## 7. Targets

| | Target |
|---|---|
| arm64 release APK | under **12 MB**. Kuber's is 15.4 MB, with several packages we do not need. Phase 1 gives the real baseline |
| Cold start | no slower than Kuber on the same emulator and build mode |
| Tab switch | at most 2 slow frames, first visits included |
| Scrolling | no slow frames, on 20 trackers and 50,000 entries |
| +1 | count changes on the next frame |
| Formula keystroke | parse, check and preview under 4 ms with 5,000 entries loaded |

Kuber's "cold start ~120 ms" has no definition in its repo, so I will not use it as a target.

## 8. Risks

| Risk | Plan |
|---|---|
| Inbox taps counted twice or lost | Confirm by id, skip repeats, `commit()` not `apply()`, tests for a kill at each step |
| Phone makers (Xiaomi, Oppo, Vivo) stop alarms | Recompute on every open. A help row in Reminders links to the battery setting. Cannot be fully solved by any app |
| Inexact alarms can be late in Doze | Accepted and written in the reminder sheet's help. Exact alarms would need a Play declaration |
| Isar Community has few maintainers | Same bet as Kuber. All access goes through repositories, and the backup is plain JSON |
| Mull's header is 1,154 lines and tied to Mull | Trim it in Phase 1, with the round-trip test first |
| 36 screens in two themes is a lot of surface | Shared widgets in Phase 1, screenshots every phase, not only at the end |
| Health-related trackers trigger Play's health declaration | `play-console-steps.md` §4 |
| Restoring a bad file | Everything is checked in a temp folder before the first write |

## 9. Working method

- Subagents per your global rules: Haiku reads, Sonnet writes, one owner per file, I review and integrate.
- The folder is not a git repository. With your approval I will run `git init` in Phase 1 and commit once per phase on a branch. Nothing is pushed.
