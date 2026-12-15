# Presets

12 files in `assets/presets/*.json`, one per preset. They are data. The same parser reads presets, backups and sample data, so a preset can hold anything a tracker can.

**Source:** names, kinds, icons and colours are from design screen 09. The design only shows the fields of **Body measurements** (screen 09, preview). The fields of the other 11 are my proposal, taken from what the detail screens show (14 to 22). Please check them.

## File shape

```json
{
  "v": 1,
  "id": "body_measurements",
  "name": "Body measurements",
  "tagline": "Log · charts, timeline and photo compare",
  "kind": "log",
  "category": "Body",
  "icon": "monitor_weight",
  "color": "green",
  "config": { "primary": "weight", "oneEntryPerDay": false },
  "fields": [
    { "key": "weight", "label": "Weight", "type": "number", "unit": "kg", "required": true,
      "config": { "decimals": 1, "min": 1, "max": 500, "softWarnPct": 20 } },
    { "key": "bmi", "label": "BMI", "type": "calculated", "unit": "kg/m²",
      "formula": "round(a / (b/100)^2, 1)", "config": { "decimals": 1, "chart": true } }
  ]
}
```

- `key` only links things inside the file. Real field numbers and aliases are given on creation.
- Aliases go to the fields that can have one, in file order. A test parses every preset, checks every formula with the engine and fails on any issue.
- Nothing in a preset creates a reminder.
- The user can rename, add or remove any field before creating (screen 11).

## The 12

Every tracker also has the built-in **date and time** and **note** on each entry. They are not listed. "Alias" is shown where a formula uses it. **Bold** = required.

### 1. Body measurements · Log · Body · `monitor_weight` green
| Field | Type | Details |
|---|---|---|
| **Weight** (a) | Number | kg, 1 decimal, 1 to 500, warn at 20% |
| Height (b) | Number | cm, 0 decimals, 50 to 250, filled from the last entry |
| Waist (c) | Number | cm, 0 to 1 decimals |
| Chest (d) | Number | cm |
| Left arm (e) | Number | cm, 1 decimal |
| Front photo | Photo | max 1, in photo compare |
| Back photo | Photo | max 1, in photo compare |
| BMI | Calculated | `round(a / (b/100)^2, 1)`, kg/m² |

> **Design fix:** screen 09 lists 7 fields without a Height, so its BMI formula would read `b` = Chest. Screen 04 does list Height as `b`. I added Height and put it second. The sheet will say "Fields · 8".
> Height is filled from the last entry so the user types it once.

### 2. Haircut & grooming · Moment log · Body · `content_cut` purple
| Field | Type | Details |
|---|---|---|
| Tags | Multi select | Same barber, Trim, Beard too (screen 14) |
| Photo | Photo | max 2 |

Prediction on. Named "Haircut" on the tracker after creation, as in the design.

### 3. Relationship · Milestone · Life · `favorite` pink
| Field | Type | Details |
|---|---|---|
| **What happened** | Text | title of the moment, max 80 |
| Photos | Photo | max 4 |

Config: start date (asked on creation), anniversaries yearly, every 100 days, every 1,000 days.

### 4. Cigarettes · Counter · Habits · `smoking_rooms` red
No fields. Config: step 1, daily **limit** (empty until the user sets one).

### 5. Water · Counter · Habits · `water_drop` blue
No fields. Config: step 1, unit "glasses", daily **goal** 8.

### 6. Sleep · Log · Body · `bedtime` purple
| Field | Type | Details |
|---|---|---|
| **Slept** (a) | Duration | up to 24 h, warn at 60% |
| Quality (b) | Rating | 5 stars |
| Average, 7 nights | Calculated | `avg_last(a, 7)`, duration |

Config: one entry per day.

### 7. Mood · Log · Habits · `mood` amber
| Field | Type | Details |
|---|---|---|
| **Mood** | Single select | Great, Good, Okay, Low, Rough (screen 12), charted as a scale |
| Energy (a) | Slider | 1 to 10 |
| What affected it | Multi select | Sleep, Work, People, Exercise, Health |

### 8. Supplements & medicines · Counter · Habits · `medication` teal
| Field | Type | Details |
|---|---|---|
| Which one | Multi select | Vitamin D, B12, Iron, Other (the user edits these) |

Config: step 1, unit "doses", daily goal 1.

### 9. Car service & fuel · Log · Life · `directions_car` orange
| Field | Type | Details |
|---|---|---|
| **Type** | Single select | Fuel, Service, Repair |
| **Odometer** (a) | Number | km, whole, 0 to 2,000,000 |
| Fuel (b) | Number | L, 2 decimals |
| Cost (c) | Number | no unit, 2 decimals |
| Receipt | Photo | max 1 |
| Distance | Calculated | `delta(a)`, km |
| Mileage | Calculated | `round(delta(a + 0*b) / b, 1)`, km/L |

> `a + 0*b` is empty when no fuel was filled, so a service visit between two fills does not break the mileage. With plain `delta(a) / b` it would silently be wrong.

### 10. Documents expiry · Expiry · Documents · `badge` blue
| Field | Type | Role | Details |
|---|---|---|---|
| **Document** | Text | title | max 60 |
| **Expires on** | Date | expiry | future dates allowed |
| Valid since | Date | start | draws the thread (screen 21) |
| Number | Text | | **masked** in lists and on the item page until tapped |
| Issued at | Text | | |
| Photo | Photo | | max 2 |

### 11. Books · Collection · Collections · `menu_book` orange
| Field | Type | Role | Details |
|---|---|---|---|
| **Title** | Text | title | max 120 |
| Author | Text | subtitle | |
| Cover | Photo | cover | max 1 |
| **Status** | Single select | status | Want, Reading, Done |
| Rating (a) | Rating | rating | 5 stars |
| Pages (b) | Number | sum | whole |
| Finished | Date | | |

Header stats (Read, Avg rating, Pages) come from the roles `status`, `rating` and `sum`.

### 12. Countdown · Countdown · Life · `flight_takeoff` teal
| Field | Type | Details |
|---|---|---|
| Checklist | Checklist | empty, the user adds items |
| Photos | Photo | max 10, shown after the date |

Config: target date (asked on creation), keep as a milestone after (on), anniversaries yearly and every 100 days.

## Sample data

`assets/sample/sample.json`, same parser, dates stored as **day offsets from today** so charts are always current. Ten trackers, all `isSample = true`: Body measurements, Haircut, Cigarettes, Relationship (locked), Water, Sleep, No alcohol, Documents, Books 2026, Goa trip.

> **Design notes:** screen 32 says "9 trackers · 412 entries · 24 photos". Its own list adds up to 9 without No alcohol, which screens 02, 18 and 25 use. 90 days of cigarettes alone is about 410 entries. The app shows the **real** counts it loaded.

- Counter history is generated from a fixed seed in Dart, not stored as hundreds of JSON rows.
- The sample photos are drawn at load time (a tinted striped card with the date, like the design's placeholders). No photo is bundled, so this costs no APK size.
- Sample data creates **no reminders**.
