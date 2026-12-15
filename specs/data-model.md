# Data model

`isar_community` 3.3.2, the same DB and version as Kuber. Five collections: `Tracker`, `Field`, `Entry`, `Photo`, `Reminder`. Settings live in `shared_preferences`, as in Kuber.

## 1. Collections

### Tracker
| Property | Type | Notes |
|---|---|---|
| `id` | Id | auto increment |
| `name` | String | max 60 |
| `kind` | enum by name | `log, momentLog, milestone, counter, abstinence, countdown, collection, expiry`. Fixed after creation |
| `category` | String | Plain name. The list of categories is the defaults plus whatever trackers use. No collection for it |
| `icon`, `color` | String | Icon name from a constant map (keeps icon tree shaking). Colour name from Kuber's tile pairs |
| `isLocked`, `isPinned` | bool | |
| `sortOrder`, `pinOrder` | int | Trackers tab order and Home order are separate |
| `configJson` | String | kind-specific, §2 |
| `nextFieldNo`, `nextAlias` | int | Counters that only go up. This is what makes field ids and aliases never reused |
| `schemaVersion` | int | Goes up when the form changes |
| `createdAt`, `archivedAt` | DateTime | |
| `anniversarySeenAt` | DateTime? | So the brass reveal plays once per milestone |
| `isSample` | bool | indexed |

### Field
| Property | Type | Notes |
|---|---|---|
| `id` | Id | DB row only |
| `trackerId` | int | index, composite with `fieldNo`, unique |
| `fieldNo` | int | **The stable id.** Given from `Tracker.nextFieldNo`, never reused. Entry values use it as their key |
| `label`, `order` | | |
| `type` | enum by name | 14 types, §3 |
| `unit` | String? | Base unit id (`kg`) or free text. §5 |
| `displayUnit` | String? | Only when the user overrides it for this field |
| `isRequired` | bool | |
| `alias` | String? | `a`..`zz`, §3 of `formula-engine.md` |
| `configJson` | String | validation and options, §3 |
| `formula` | String? | Source text only. No stored AST |
| `role` | enum? | `title, subtitle, cover, status, rating, sum, expiry, start`. Lets collection and expiry screens find the right field without knowing its name |
| `archivedAt` | DateTime? | |

### Entry
| Property | Type | Notes |
|---|---|---|
| `id` | Id | |
| `trackerId`, `timestamp` | | composite index. Any past date. Future only where the kind allows it |
| `day` | int | `yyyymmdd`, the **local day when it was logged**. Indexed, and composite with `trackerId`. Day grouping, streaks, limits and the calendar use this, so a later timezone change never moves old entries to another day |
| `values` | List<EntryValue> | embedded, keyed by `fieldNo` |
| `amount` | int? | Counters only: 1 per tap, or the step |
| `isNote` | bool | A note that is not a mark, for example an abstinence note (screen 18). Never resets a streak |
| `note` | String? | |
| `schemaVersion` | int | `Tracker.schemaVersion` when written |
| `createdAt`, `updatedAt` | DateTime | |
| `isSample` | bool | indexed |

`EntryValue` (embedded): `fieldNo`, `num` (double?), `text` (String?), `list` (List<String>?).

| Field type | Stored in |
|---|---|
| number, slider, rating, counter | `num`, in the base unit |
| yes/no | `num` 1 or 0 |
| duration | `num`, seconds |
| date and time | `num`, epoch ms UTC |
| text, long note | `text` |
| single select | `text`, the **option id** |
| multi select | `list` of option ids |
| checklist | `list` of `id|label|1` (the items belong to the entry) |
| photo | nothing, see Photo |
| calculated | **nothing, ever** |

Options have their own ids, so renaming "Okay" to "Fine" keeps old entries correct.

### Photo
`id`, `entryId` (index), `trackerId` + `fieldNo` (composite index, for compare and the grid), `fileName`, `thumbName`, `width`, `height`, `bytes`, `originalBytes`, `isCompressed`, `createdAt`, `isSample`.

- File names are relative. Files sit in `<app documents>/photos/<trackerId>/`, names are uuids.
- Order of work: write files, then the DB row. Delete: DB row, then files. A crash can leave a stray file, never a row without a file. A sweep in the on-open batch removes stray files older than a day.

### Reminder
`id`, `trackerId` (index), `entryId?` (an expiry item has its own reminder, screen 21), `minuteOfDay`, `repeat` (`daily, weekdays, weekly, everyNDays, monthly, once, daysBefore`), `weekdayMask`, `interval`, `dayOfMonth`, `date`, `daysBefore`, `message`, `isEnabled`, `createdAt`.

Rows are created only from the reminder sheet or the switch on an expiry item. No other code path may insert one. A test checks that presets, sample data and predictions leave this collection empty.

## 2. Kind config (`Tracker.configJson`)

| Kind | Keys |
|---|---|
| log | `oneEntryPerDay`, `primary` (fieldNo on the card and hero) |
| momentLog | `predict` (default on) |
| milestone | `startDate`, `anniversaries`: `yearly, every100, every1000, monthly` |
| counter | `target` (int?), `targetIs` (`limit` or `goal`), `step`, `unit` |
| abstinence | `startDate` |
| countdown | `targetDate`, `keepAsMilestone`, `anniversaries` |
| collection | `sort` |
| expiry | `soonDays` (default 120) |

Why a JSON string: presets, backup and the DB then share **one** codec. It is parsed into a typed Dart class once, in the repository. Widgets never see the string.

How each kind uses entries:

| Kind | An entry is |
|---|---|
| log | a filled form |
| momentLog | one time it happened |
| milestone | a moment on the thread. The start date is config, not an entry |
| counter | one tap |
| abstinence | a slip, or a note (`isNote`). The current streak is today minus the last slip, or the start date |
| countdown | one single entry that holds the checklist and the photos |
| collection, expiry | one item |

## 3. Field types, validation and evolution

Validation is a typed sealed class per type, stored in `configJson`.

| Type | Rules |
|---|---|
| number | `decimals` 0 to 3 (0 = whole), `min`, `max`, `softWarnPct`, `fillFromLast` |
| text, long note | `maxLength`, `masked` (text only) |
| photo | `maxPhotos` 1, 2, 4, 10, `inCompare` |
| yes/no | none |
| rating | `stars` (5) |
| single, multi select | `options [{id, label}]`, `chartAsScale` (single only) |
| duration | `maxMinutes`, `softWarnPct` |
| date and time | `allowFuture`, `withTime` |
| counter | `min`, `max`, `step` |
| slider | `min`, `max`, `step` |
| checklist | `maxItems` 100 |
| calculated | `decimals`, `signed`, `chart`, `onCard` |

**Hard errors** block the save and show under the field. Entry rules: the date is not in the future (unless the kind allows it), and one entry per day when that is on.

**Soft warning** compares with the nearest earlier entry that has a value: `|new - old| / |old| > softWarnPct / 100`. Default 50. Skipped when the old value is 0 or missing. Shows the confirm dialog (screen 14).

### Changing a form after logging

| Change | What happens |
|---|---|
| Delete a field | **Archived.** Values stay, the field leaves forms, charts and CSV. Restorable from Edit form. Only deleting the whole tracker removes data |
| Rename, reorder | Free |
| Type: text → long note | Allowed, no data change |
| Number: whole → decimal, or more decimals | Allowed. This is config, not a type change |
| Number: fewer decimals | Allowed. Display only, stored values keep their precision |
| Any other type change | Blocked: "You can't change Number to Photo. Archive this field and add a new one." |
| Display unit within a family | Allowed. Display only |
| Unit to another family | Blocked once there are values: "kg and cm measure different things. Add a new field." |
| Remove a select option | The option is archived. Old entries still show it |
| Tighten min or max, make required | Applies to new saves. Old entries are never rewritten or flagged |
| Field used by a formula is archived | The formula shows the issue, old results stay. See `formula-engine.md` §9 |

Any of these adds 1 to `Tracker.schemaVersion` and to the tracker's data revision (clears the formula cache).

An entry written by an older form opens in today's form. Values of archived fields are kept as they are when that entry is edited and saved.

## 4. Indexes

| Index | Used by |
|---|---|
| Entry `(trackerId, timestamp)` | detail lists (50 a page), latest value, look-backs, range charts |
| Entry `(trackerId, day)` | counter today, one entry per day, streaks |
| Entry `(day)` | calendar month, day sheet, timeline, heatmap |
| Entry `isSample`, Tracker `isSample`, Photo `isSample` | sample removal |
| Field `(trackerId, fieldNo)` unique | form load |
| Photo `(entryId)`, `(trackerId, fieldNo)` | entry page, compare, grid |
| Reminder `(trackerId)` | reminder list, cancel on delete |

Entry search uses Isar's native `contains` filter on `note`, async and limited to 50. That is a scan. `ponytail:` add a word index if it passes 30 ms on 50,000 entries.

## 5. Units

**Decision: store the value in the field's base unit and convert on display.** Saved values are never rewritten, which is what Settings promises ("Saved values are not converted", screen 29).

- `Field.unit` is the base unit, chosen at creation. It is fixed once the field has a value or a formula uses it.
- What the user sees: `displayUnit` if set, else the partner of the base unit for the Metric or Imperial preference, else the base unit.
- Typing 160 in a kg field shown in lb stores 72.5748 kg. It shows as 160.0 again. Decimals are applied only when drawing.
- Min, max and soft warnings compare in base units. Error text converts them.
- CSV columns use the display unit and name it in the header: `Weight (kg)`.

Families (`lib/core/units/units.dart`, constant table): weight (kg, g, lb, oz, st), length (cm, m, mm, km, in, ft, mi), volume (ml, L, cup, fl oz, gal), temperature (°C, °F, the only one with an offset), health (bpm, mmHg, mg/dL, mmol/L, kcal, kJ), time (min, h). Health units have no partner except kcal/kJ. mg/dL and mmol/L depend on the substance, so they are **not** converted.

Any other text is a custom unit: shown as typed, never converted.

Calculated fields have a free-text unit and are never converted. BMI is kg/m² everywhere.

## 6. Derived values

- **Prediction (moment log):** the **median** of the last 12 gaps in days. One forgotten or very late visit does not move a median, and it needs no tuning like a trimmed mean. Needs at least 3 marks (2 gaps). Next date = last mark + median. The "Average gap" stat stays a plain mean of the same gaps, because that is what its label says. Same-day marks count as one.
- **Anniversaries:** computed from the start date. A 29 February start is shown on 28 February in other years. The start date is day 0.
- **Counter day:** sum of `amount` where `day` is today. −1 deletes today's newest tap, with Undo. Below zero is impossible.
- **Streaks:** consecutive `day` values that meet the goal (`goal`: total ≥ target, `limit`: total ≤ target and the tracker existed that day). Today never breaks a streak before it is over.
- Nothing here is stored.

## 7. Locked trackers

- A locked tracker's values, entry notes and photos are left out of Home values, search, Recent, Insights, Due soon, widgets and notifications. Its name still shows in lists, as in the design, but **never** in notifications.
- Enforced in one place: repositories return a `LockedTracker` view without values unless the session is unlocked for that tracker. Screens cannot leak what they never received.
- Unlocking is per tracker and ends when the app has been in the background for 30 seconds.
- The data file itself is not encrypted. A backup zip contains locked trackers in plain form, and the export screen says so.

## 8. App schema versions

- One integer `kDataVersion` in `lib/core/database/migrations.dart`, stored in preferences after each step. Steps run in order and each one can safely run twice. *Deviation:* Kuber uses one flag per migration and no version number. The backup needs a number to compare, so Lachesis starts with one.
- Adding a nullable property needs no migration in Isar. Renaming or retyping one does.

## 9. Backup file

`Lachesis-2026-12-16.zip`

```
manifest.json     app "lachesis", appVersion, dataVersion, createdAt, counts, sha256 of data.json
data.json         trackers, fields, entries, photos, reminders, settings
photos/…          the files (no thumbnails, they are rebuilt)
```

- **Restore replaces everything** (screen 33), so ids stay the same and nothing has to be remapped.
- Order: read the manifest, check `app` and `dataVersion`, unpack to a temp folder, check the hash, parse and check references, confirm with the user, then one write transaction and a folder swap. The current data is untouched until everything has passed. A failure leaves the app as it was.
- `dataVersion` newer than the app: refused with the design's message. Older: the JSON goes through the same upgrade steps.
- Zip entries are checked against path traversal (`../`) and for a total unpacked size limit.
- Reminders are rescheduled after a restore, and only then.
- Zipping streams file by file. Photos are stored, not compressed again.

## 10. Sample data

Every Tracker, Field owner, Entry and Photo it creates has `isSample = true`. Removal:

1. Delete Photo rows and files with `isSample`.
2. Delete Entry rows with `isSample`.
3. Delete sample trackers **that have no entries of the user's own**, with their fields and reminders.
4. A sample tracker with real entries is kept and becomes the user's (`isSample = false`).

Step 4 is not in the design, whose text says only sample records are deleted. Without it, deleting the tracker would take the user's own entries with it.
