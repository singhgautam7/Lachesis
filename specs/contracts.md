# Build contracts

The seams between parts built in parallel. Change one only together with its other side.

Already in place, do not edit: `lib/core/model/*` (collections, typed configs, enums), `lib/core/utils/day.dart` (all day maths), `lib/core/database/isar_service.dart` (`isarProvider`, `kIsarSchemas`), `lib/core/entitlements/`, `pubspec.yaml`, `test/helpers/isar_test_helper.dart`.

Use `package:lachesis/...` or relative imports inside `lib`. Riverpod **2.6** (`Notifier`, `AsyncNotifier`, `StreamProvider.family`, no codegen). Isar is `package:isar_community/isar.dart`.

## 1. Formula engine (`lib/core/formula/formula.dart` is the barrel)

Pure Dart. A cell is `double?`: numbers as they are, durations in seconds, dates as epoch ms. Null is empty.

```dart
enum FormulaType { number, duration, date }
enum IssueSeverity { error, warning }

class FormulaOperand {            // one per alias of the tracker
  final String alias, label;
  final FormulaType type;         // for a calculated operand: its result type
  final bool isArchived;
  final bool isCalculated;
  final double? min;              // silences the divide-by-zero warning when > 0
  final String? source;           // calculated only, for the graph
}

class FormulaIssue { IssueSeverity severity; String code; int start, end; String message; }

class FormulaAnalysis {
  final Expr? ast; final List<FormulaIssue> issues; final FormulaType? resultType;
  final Set<String> refs; final bool usesToday;
  bool get isValid;               // no errors
}

/// [selfAlias]/[selfLabel]: the field being edited, for cycle detection.
FormulaAnalysis analyzeFormula(String source, List<FormulaOperand> operands,
    {String? selfAlias, String? selfLabel});

/// Columns are in timestamp order. Returns calculated alias -> column.
/// Invalid or cyclic ones give a column of nulls. Never throws.
Map<String, List<double?>> evaluateAll({
  required List<FormulaOperand> operands,
  required Map<String, List<double?>> inputs,   // alias -> column, calculated excluded
  required int length,
  required DateTime now,
});

const List<FormulaFunction> kFormulaFunctions;  // name, signature, description, example, minArgs, maxArgs
List<FormulaToken> tokenizeFormula(String source); // for highlighting, never throws
```

## 2. Units (`lib/core/units/units.dart`)

```dart
enum UnitSystem { metric, imperial }
class Unit { final String id, name; final UnitFamily family; }
const List<Unit> kUnits;  Unit? unitById(String? id);
double convertUnit(double v, String from, String to);          // same family, else returns v
String? partnerUnit(String? unitId, UnitSystem system);        // kg -> lb for imperial
String? shownUnit(Field f, UnitSystem system);                 // displayUnit, else partner, else unit
double toShown(Field f, double stored, UnitSystem s);  double toStored(Field f, double shown, UnitSystem s);
```
Formatting lives in `lib/core/utils/formatters.dart`: `formatNumber`, `formatDuration(seconds)` ("7 h 10 m"), `formatFieldValue(Field, EntryValue?, UnitSystem)`, `formatDay`, `formatTime`, `greetingFor(DateTime)`. Cached `DateFormat`s.

## 3. Native bridge (`lib/core/services/native_bridge.dart`, channel `com.grs.lachesis/native`)

Every method fails soft in Dart (returns the empty value) so tests and a missing channel never crash.

| Dart method | Native | Payload |
|---|---|---|
| `wallpaperColor()` | `wallpaperColor` | int ARGB, null below Android 12 |
| `isLowRam()` | `isLowRam` | bool |
| `readInbox()` | `inboxRead` | list of `{id:String, trackerId:int, amount:int, timeMs:int, day:int}` |
| `ackInbox(ids)` | `inboxAck` | list of ids |
| `saveSnapshot(json)` | `saveSnapshot` | string, shape below. Saves and redraws placed widgets |
| `saveReminders(json)` | `saveReminders` | list, shape below. Saves and re-arms all alarms |
| `firedToday()` / `clearFired()` | same names | list of `{reminderId, trackerId, timeMs}` |
| `notificationsAllowed()` / `requestNotifications()` | same | bool |
| `openReminderSound()` / `openBatterySettings()` | same | opens the system page |
| `processPhoto(src, dest, thumb, {keepOriginal})` | `processPhoto` | `{width,height,bytes,originalBytes,compressed}` or error |
| `setRecentsHidden(bool)` | `setRecentsHidden` | |
| `hasWidgets()`, `isPinSupported()`, `pinWidget(kind, configJson)` | same | kind: `counter since countdown latest due` |
| `widgetConfig(id)` / `saveWidgetConfig(id, json)` / `finishWidgetConfig(ok)` | same | used by the configure activity |

**Snapshot** (native works out day counts itself, so widgets stay right after midnight):
```json
{"v":1,"dark":false,"pureBlack":false,
 "trackers":[{"id":1,"name":"Cigarettes","kind":"counter","icon":58173,"color":"red","locked":false,
   "lastDay":20261128,"startDay":null,"targetDay":null,
   "count":4,"countDay":20261128,"target":6,"targetIs":"limit","step":1,"unit":null,
   "gap":24,
   "value":"72.4","valueUnit":"kg","valueLabel":"Weight","change":"−3.1 since Sep","lastText":"last 72.9 kg on 21 Nov",
   "spark":[75.5,75.2]}],
 "due":[{"trackerId":3,"name":"Haircut","icon":58001,"color":"purple","day":20261201}]}
```
`icon` is the Material icon code point. Native draws it from the bundled `MaterialIcons-Regular.otf`. Locked trackers carry only `id, name, icon, color, locked:true`, and are not in `due`.

**Widget config** per widget id: `{"kind":"since","trackerId":3,"style":"surface|accent|clear","thread":true}`.

**Reminder row:** `{"id":1,"trackerId":2,"entryId":null,"minute":450,"repeat":"weekly","mask":32,"interval":1,"dom":1,"date":null,"before":30,"message":"Weigh-in","locked":false,"name":"Body measurements","kind":"log"}`. Only enabled ones are sent.

**Deep links:** `lachesis://app/<route>`, for example `lachesis://app/tracker/3/log`. Every widget and notification tap uses one.

## 4. Routes

| Path | Screen |
|---|---|
| `/` `/trackers` `/calendar` `/insights` `/more` | tabs |
| `/onboarding` | 06 |
| `/tracker/:id` | detail, by kind |
| `/tracker/:id/log?day=&entry=` | entry form (new or edit) |
| `/tracker/:id/entries`, `/tracker/:id/entry/:entryId` | 22 |
| `/tracker/:id/compare?field=&a=&b=` | photo compare |
| `/tracker/:id/edit`, `/new` | 09 to 12 |
| `/tracker/:id/reminders`, `/tracker/:id/share` | 23, 26 |
| `/search`, `/archived`, `/coming-up` | 08, plan §2 |
| `/settings`, `/settings/look`, `/theme`, `/preferences`, `/reminders`, `/security`, `/photos` (all under `/settings`), `/widgets`, `/widgets/:kind`, `/widget-config?widgetId=` | 29, 30 |
| `/guide`, `/sample`, `/backup`, `/privacy`, `/about` | 31 to 34 |
| `/how-to-use` | every "How to use" sheet, not in the design |

## 5. Repositories (`lib/core/data/`)

Widgets watch providers. Every write goes through `TrackerRepository` or `EntryRepository`, which bump the tracker's in-memory **revision** and trigger `SnapshotService` (debounced 500 ms) to refresh widgets and reminders.
