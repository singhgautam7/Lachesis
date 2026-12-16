# Requirements

Lachesis is an offline Android app for tracking anything: numbers over time, moments, counts, streaks, countdowns, collections and expiry dates. Package `com.grs.lachesis`.

**Principles:** offline, no account, no analytics, no ads. Fast, fluid, small. Free for now, with an entitlement check so features can become Pro later.

Numbers in brackets are design screens.

## 1. Navigation
- Five tabs: Home, Trackers, Calendar, Insights, More. No FAB on any tab. Add is a header button.
- Pushed pages have no bottom nav and may have a sticky button.
- Tapping the active tab scrolls to the top.

## 2. Onboarding (06)
- Three pages on the thread motif with Skip, then setup (name, units, theme), then how to start: preset, sample data or empty.
- The name is optional and used only in the Home greeting.

## 3. Home (01, 07)
- Greeting and date. Due soon with threads. Pinned cards in two columns. Recent entries.
- Counters get a +1 button on the card, other kinds a log button.
- Add opens Quick log, with New tracker as the last row.
- Empty state with presets and sample data.

## 4. Trackers (02, 08)
- Cards grouped by category, filter chips, search over trackers and entry notes.
- Long press: Pin, Reorder, Lock, Archive, Delete. Archived list with Restore.

## 5. Create and edit (09 to 13)
- Three steps: start from, kind, fields.
- 12 presets, or from scratch. 8 kinds. 14 field types.
- Fields: reorder by handle, swipe to archive, restore later.
- Kind settings: counter limit or goal and step, milestone start and anniversaries, countdown target.
- Rules for changing a form after logging: `data-model.md` §3.

## 6. Logging (14)
- Form made from the fields. Any past date. Same as last time.
- Hard errors under the field. Soft warning when a value is far from the last one.
- One-tap log for moments, +1 for counters.
- Delete always offers Undo.

## 7. Kinds (03, 15 to 22)
| Kind | Must show |
|---|---|
| Log | latest value, change, range chart (1M, 3M, 6M, 1Y, All), photo compare, entries |
| Moment log | days since, usual gap, next date on the thread, gap chart, history |
| Milestone | day count, coming anniversaries, timeline with notes and photos |
| Counter | today, +1, −1, note, 30 days, by hour. Reaching a limit turns the count red but still counts |
| Abstinence | days without, best, total, slips. After a slip the words are warm, never shaming |
| Countdown | days to go, checklist. After the date it counts up |
| Collection | items with cover, status, rating, filters, stats |
| Expiry | expired, soon, later. Each item can have its own reminder, off until turned on |

## 8. Calculated fields (04, 05, 13, 31)
`formula-engine.md`.

## 9. Photos
- Photo Picker and camera. No storage permission.
- Compressed by default. The note "Photos are compressed to save space" shows where photos are added. Setting: Keep original photos.
- Compare with a slider, grid with pick two.

## 10. Reminders (23, 36)
- Created only by the user. Several per tracker. Nothing is scheduled by itself, and the app says so.
- Repeats: daily, weekdays, weekly, every N days, monthly, once, N days before a date.
- Actions: Log, Snooze 1 h, +1, Open.
- The notification permission is asked when the first reminder is added, never at launch.
- Survive reboot and timezone change.

## 11. Locks (27)
- Per tracker and for the whole app. Fingerprint, with the phone's screen lock as fallback.
- Locked values never appear in lists, Home, search, Insights, widgets or notifications.
- If the phone has no screen lock, the switch explains that one is needed.

## 12. Calendar and Insights (24, 25)
- Month heatmap with tracker dots and filters, day sheet, "Log for this day", timeline.
- Insights: consistency, biggest changes, streaks, upcoming. Ranges: week, month, 3 months, year.
- Archived and locked trackers are left out of Insights. In the calendar a locked tracker shows as "Locked".

## 13. Share card (26)
- Six designs (thread, waves, reel, sunrise, the last 14 weeks, trend) in four colours, 4:5. The last two draw the tracker's own data and show only when there is some. Choose what to show: dates, name, app name. Share or save.
- Sharing a locked tracker needs it unlocked first.

## 14. Widgets (30, 35)
- Counter with +1, days since, countdown, latest value with sparkline, due soon.
- 2×2 and 4×2. Surface, Accent, Clear. Locked trackers show dots.

## 15. Data (32, 33)
- One zip with data and photos. Restore replaces everything after a check and a confirmation.
- CSV per tracker, calculated values included.
- Sample data: load, and remove only what was loaded.

## 16. Non-functional
- Targets: `plan.md` §7. Performance rules: `kuber-patterns.md` §4.
- Touch targets 48 dp. TalkBack labels on every control. The thread and charts have a spoken summary. Works at the largest font on 360 dp.
- Contrast AA. Meaning never depends on colour alone.
- Text: simple English, no em dashes, no helper text that adds nothing.
- If the database cannot open, the app shows an error page that lets the user save the raw data file. Never a blank screen, never a wipe.

## 17. Not in version 1
iOS, web, tablet layout, languages, tutorial sandbox, accounts, sync, automatic backup, billing, encryption of the data file.
