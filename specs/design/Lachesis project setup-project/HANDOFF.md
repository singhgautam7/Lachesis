# Lachesis · Design handoff (round 2)

Place in `specs/design/`. Design files are HTML prototypes; recreate them in Flutter with Kuber's kit (see `app-polish-prompt-v2.md` for motion, press, ripple, header and performance rules — those apply unchanged).

## Files
- `Lachesis Identity.dc.html` — palette boards (2a–2c, **2b picked**), icon directions (3a–3c, **3a picked**), refined icon (4a–4c, **4a used**) and 4a deliverables.
- `Lachesis 01-14.dc.html` — Progress page + screens 01–14.
- `Lachesis 15-27.dc.html` — screens 15–27.
- `Lachesis 28-36.dc.html` — screens 28–36.
- `icon/src/` — SVG layers for 4a: foreground, background, monochrome, splash (dark), Play Store 512.
- `Lachesis Screens.dc.html` — round 1 (lime), superseded.

## Palette · Indigo & brass (M3 roles)
Seed indigo #3A4196, tertiary brass. Light = Alabaster, dark = ink indigo (Pure black option sets surface and surfaceContainerLowest to #000000).

| Role | Light | Dark |
|---|---|---|
| primary | #3A4196 | #BFC2FF |
| onPrimary | #FFFFFF | #1F2678 |
| primaryContainer | #E0E0FF | #393E7C |
| onPrimaryContainer | #0D1260 | #E0E0FF |
| secondaryContainer | #E0E0FF | #393E7C |
| onSecondaryContainer | #2E3478 | #DFE0FF |
| tertiary (brass) | #7A5A10 | #E9C16C |
| tertiaryContainer | #FFDEA6 | #5C4200 |
| onTertiaryContainer | #5C4200 | #FFDEA6 |
| surface | #FBF8FD | #0E0E16 |
| surfaceContainerLow | #F5F2F8 | #1B1B22 |
| surfaceContainer | #EFEDF3 | #1F1F26 |
| surfaceContainerHigh | #E9E7ED | #2A2930 |
| surfaceContainerHighest | #E4E1E8 | #35343B |
| onSurface | #1B1B21 | #E4E1E8 |
| onSurfaceVariant | #46464F | #C7C5D0 |
| outline | #777680 | #918F9A |
| outlineVariant | #C7C5D0 | #46464F |
| error / errorContainer | #BA1A1A / #FFDAD6 | #FFB4AB / #93000A |
| warning / warningContainer | #825500 / #FFDDB2 | #FFB94E / #624000 |

- Brass (tertiary) is only for "the current mark": the last knot on a thread, latest chart point, best streak, next anniversary, due-in text. Never for warnings or errors.
- Formula alias colours (a, b, c, d): light #B0590E, #00796B, #B03A6F, #0B6FA4; dark #FFB77A, #5ED9C4, #FF9BC8, #7CCBF5. Chip fill = colour at 14% (light) / 20% (dark).
- Tracker colours: Kuber's categorical tile pairs (container T90 / glyph T40 light, T30 / T80 dark).
- Chart area fill: primary at 14% light, 20% dark. Line 2 dp. Gridlines dashed 4/4 outlineVariant.
- Typography: Inter (Kuber's scale), JetBrains Mono for formulas only. Tabular figures on every number.

## Icon · 4a "Tape, round case"
Tape measure: round case with crank, brass tape with three cut ticks, hook tab.
- 108 dp canvas, stroke 8.5 dp, round caps/joins. Case `circle(40,50) r14` stroke; crank `circle(40,50) r4.5` fill; tape `M40 64H73`; ticks at x 50/58/66 from y 59.75 to 63.2, 2.6 dp, cut out (mask in XML); hook `M78 57V70`.
- Light: bg #E0E0FF, dark strokes #262C78, tape #B8892E. Dark/splash: bg #0F1240, strokes #BFC2FF, tape #E9C16C.
- Monochrome: one tone, plus a 2.5 dp gap between tape end and hook.
- Bounds incl. caps x 21.75–82.25, y 31.75–74.25, inside the 66 dp safe zone.
- Build the Android files exactly like Kuber's `icon/android` (adaptive XML, monochrome, splash light/dark, notification glyph at ×0.4 on 24 dp).

## Rules introduced this round
1. **No FAB on any tab.** Add is a header icon button (Search · Add · More/Notifications). Home Add opens the Quick log sheet (last row: New tracker). Trackers Add opens Create (09).
2. **Bottom nav is full width**: Home · Trackers · Calendar · Insights · More. Kuber's pill and indicator; left/right 16 dp, bottom 22 dp.
3. **Pushed pages** (detail, forms, editors) have no nav and may use a sticky full-width primary button over a 24 dp surface gradient (Part L12). Every scroll view pads to clear the nav (108 dp) or sticky button (104 dp).
4. **Single-select = separate pill buttons**, 4 dp gap. Inactive: full-radius pill on surfaceContainer. Active: 12 dp squircle in primary / onPrimary. Morph pill ↔ squircle on springFast; fill on fxFast. No sliding indicator. Applies to range pickers, units, theme, decimals, kinds' sub-options, Month/Timeline, Insights range, reminder weekdays, book status, widget size/style.
5. **Filter chips stay chips** (outlined pill → 12 dp squircle in secondaryContainer when on).
6. **Thread motif**: a 2 dp outlineVariant/surfaceContainerHighest line with a 3 dp coloured progress, 6 dp knots for past marks, a 14 dp brass knot for "now". Used on Home due soon, moment/abstinence/countdown/expiry/counter details, widgets, onboarding art, About, share cards. Vertical form for timelines (milestones, entries, calendar timeline).
7. **Nothing is scheduled automatically.** Predictions show in the app only; reminders exist only when the user adds them (said on 21, 23).
8. **Locked trackers** show four dots and "Locked" in lists, widgets and pins; notifications say "A locked tracker has a reminder".

## Screens
01 Home · 02 Trackers · 03 Detail · Log · 04 Calculated field overview · 05 Calculated field typing · 06 Onboarding (3 welcome, setup, start) · 07 Home states (empty, Quick log, locked pin + held +1) · 08 Trackers states (search, no results, long press, archived) · 09 Create: start from (12 presets + preview) · 10 Create: kind · 11 Create: form builder + kind settings · 12 Field editor (type, number with error, unit, single select, photo) · 13 Calculated remaining (functions, errors, result settings) · 14 Log entry (form, hard error, date picker, soft warning, one-tap moment log) · 15 Moment log · 16 Milestone (locked, unlocked) · 17 Counter (today, held, limit, +1 storyboard) · 18 Abstinence (streak, start again) · 19 Countdown (before, after) · 20 Collection (list, item) · 21 Expiry (list, item) · 22 Log rest (timeline, photo grid, entry deleted + Undo, settings sheet) · 23 Reminders (empty, list, add, permission) · 24 Calendar (month, day sheet, timeline, empty) · 25 Insights (month, empty) · 26 Share card (preview, 4 styles, reveal) · 27 Lock (unlock, failed, hidden values) · 28 More · 29 Settings · 30 Widget configurator · 31 Calculated fields guide · 32 Sample data (load, loaded, remove) · 33 Backup & restore (main, restore, success, newer version) · 34 Privacy, About · 35 Home-screen widgets · 36 Notifications.

Sample world: Body measurements 72.4 kg (75.5 on 1 Sep), Haircut 21 days since / every 24, Relationship since 14 Feb 2022 (1,768 days on 28 Nov 2026; locked), Cigarettes 4 of 6, Water 5 of 8, Passport 14 Mar 2027, Goa trip 10 Dec 2026, Books 2026. Note: the brief's "1,018 days" doesn't match a 14 Feb 2022 start; designs use the computed 1,768.

## Components
**Kuber reuse:** app header + AppIconButton (48/40/20), nav pill, cards r20 + 1 dp outlineVariant, grouped rows (40 dp tile r12), section header, AppButton (56/40, primary, tonal, outline, danger, text), chips, switch, text field (r16, surfaceContainerHigh), bottom sheet shell (r28, surfaceContainerLow), dialog, menu (one panel), snackbar with Undo, search pill, date picker, time picker, charts (bars r4, line, heatmap r8), skeleton/loader, widget configurator pattern, lock screen pattern, More/Settings row rules, onboarding pager.

**New for Lachesis:** ThreadProgress (horizontal knots), ThreadTimeline (vertical), BigNumber hero (56–72 sp, tabular), Counter control (112 dp +1 with −1 and note), FormulaInput (mono, alias tokens, inline diagnostics), AliasChip, FormulaAccessoryStrip (alias chips + operator pills), FunctionLibrary sheet, Live preview table + sparkline, Field type grid, Field row with drag handle + swipe-to-archive, Step indicator (3 segments), Kind radio row with mini preview, Photo compare slider, Photo grid with pick-two compare, Share card (4 styles, 4:5), Collection item row (cover, status chip, stars), Expiry status chip, Calendar month heatmap with tracker dots, Consistency heatmap.

## Animations (all read the motion level; Off = 90 ms cross-fade, Subtle = no overshoot or morph)
| What | Trigger | Duration / curve |
|---|---|---|
| Press scale + corner morph | down / up on any Pressable | springFast; buttons pill → 8 dp (40) / 12 dp (56), icon buttons → 12 dp squircle; cards 0.98, chips 0.96 |
| Single-select morph | tap a segment | shape springFast, fill fxFast (150 ms) |
| Counter +1 | tap +1 (card, detail, widget, notification) | light haptic; 112 dp button pill → 28 dp squircle, 0.96, springFast; count rolls up 120–360 ms easeOutCubic; new knot 0 → 6 dp fxFast; thread extends springDefault |
| Thread draw-in | first show of a ThreadProgress | 420 ms easeInOutCubic, knots stagger 60 ms (max 6), brass knot springDefault |
| Chart draw-in | first show / range change | Kuber chart_draw_in |
| Photo compare slider | drag handle | follows finger; release settles springDefault |
| Milestone reveal | an anniversary is reached (open detail) | brass card scales 0.92 → 1 springDefault + fade fxFast; once per milestone |
| Share card reveal | open preview / change style | thread 0–420 ms, knots 120–520 ms, end knot 420–700 ms, number roll 500–900 ms |
| Sheets, menus, pages, tabs, header pill, theme ripple | as Kuber / polish prompt Parts B–F, L | unchanged |

Nothing else animates.
