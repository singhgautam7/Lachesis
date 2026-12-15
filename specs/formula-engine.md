# Formula engine

Pure Dart in `lib/core/formula/`. No Flutter imports, no `eval`, no DB access. It takes columns of values in and gives columns out, so it runs the same in a test, on the UI isolate or on a worker isolate.

Design: screens 04, 05, 13, 31. Phase 3.

## 1. Pipeline

```
source text -> tokenizer -> parser -> AST -> checker (types, aliases, cycles) -> evaluator (columnar)
```

| File | Holds |
|---|---|
| `token.dart` | `Token(type, text, start, end)`, `tokenize()` |
| `ast.dart` | sealed `Expr`: `NumLit`, `Ref`, `Unary`, `Binary`, `Call`, each with `start`/`end` |
| `parser.dart` | recursive descent, returns `(Expr?, List<FormulaIssue>)` |
| `functions.dart` | one table: name, signature, description, example, type rule, evaluator. Drives the checker, the Functions sheet and autocomplete |
| `checker.dart` | types, aliases, dependency graph, warnings |
| `evaluator.dart` | columnar evaluation |

## 2. Grammar

```
formula  := expr EOF
expr     := term   (('+' | '-') term)*
term     := unary  (('*' | '/') unary)*
unary    := '-' unary | power
power    := primary ('^' unary)?          // right associative
primary  := NUMBER | ALIAS | FUNC '(' expr (',' expr)* ')' | '(' expr ')'
NUMBER   := digits ('.' digits?)? | '.' digits
ALIAS    := [a-z]{1,2}
FUNC     := [a-z][a-z_]{2,}
```

- `-2^2` is `-4`. `2^3^2` is `2^9`.
- The design's typographic operators are accepted: `×`→`*`, `÷`→`/`, `−`→`-`. The editor shows the typographic ones.
- Case-insensitive. Whitespace is ignored. No implicit multiplication (`2a` is an error with a fix hint: "Add × between 2 and a").
- Decimal separator is always `.`. A comma separates arguments.
- Aliases have 1 or 2 letters and function names have 3 or more, so they can never clash.
- Limits: 500 characters, nesting depth 64. Both are structured errors, not crashes.

## 3. Operands and aliases

- These field types get an alias: number, slider, rating, counter, duration, date and time, yes/no (1 or 0), calculated.
- Aliases are given in creation order (`a`..`z`, then `aa`..`zz`) from `Tracker.nextAlias`. **Never reused**, never changed by a rename or reorder. That makes the source text itself stable, so it is what we store.
- **Entry date** is a built-in date operand. It takes the next free alias the first time a tracker opens the formula editor (`d` in the design's example) and keeps it.
- Calculated fields use letters like every other field. Error text uses the field's name ("BMI uses itself"). *Deviation from screen 13*, where the token itself reads `BMI`: a token whose text differs from the source breaks caret positions.

### Units

Formulas always see a field's **base unit** (`Field.unit`, fixed once the field has data or is used in a formula), never the display unit. `round(a / (b/100)^2, 1)` therefore stays correct when the user switches to Imperial and types pounds and inches. The editor's Fields list shows the base unit.

## 4. Types

`number`, `duration` (stored as seconds), `date` (a local date-time).

| Operation | Result |
|---|---|
| number op number (`+ - * / ^`) | number |
| duration ± duration | duration |
| duration × number, number × duration, duration ÷ number | duration |
| duration ÷ duration | number |
| date − date | duration |
| date ± duration, duration + date | date |
| unary minus | number or duration |
| anything else | type error at edit time |

## 5. Functions

| Signature | Types | Meaning |
|---|---|---|
| `round(x[, n])` | number → number | Rounds half away from zero to `n` decimals. Default 0 |
| `abs(x)` | number or duration → same | |
| `min(x, y)`, `max(x, y)` | two of the same type → same | |
| `prev(x)` | any → same | The nearest **earlier entry where x has a value** |
| `delta(x)` | number → number, duration or date → duration | `x - prev(x)` |
| `pct_change(x)` | number or duration → number | `(x - prev(x)) / abs(prev(x)) * 100` |
| `avg_last(x, n)` | number or duration → same | Average of the last `n` entries with a value, this one included |
| `sum_last(x, n)` | number or duration → same | Sum over the same window |
| `days_since(date)` | date → number | Whole local calendar days from the date to today |
| `days_between(d1, d2)` | dates → number | Whole calendar days between two dates, order does not matter |

- `n` in `round` is a whole number literal 0 to 10. `n` in the `_last` functions is a whole number literal 1 to 365.
- `x` can be any expression, including another calculated field: `avg_last(a / b, 7)` is valid.
- "Earlier" means timestamp order, then entry id for ties. Entries may be back-dated, so order is never insertion order.
- Day differences use local calendar dates (`DateTime.utc(y, m, d)` difference), never `Duration.inDays` on local times. A DST change must not lose a day.

## 6. Missing values and runtime faults

There are no runtime exceptions. A cell is a value or empty.

- A missing operand makes the result empty. `avg_last` and `sum_last` skip missing values.
- `prev`, `delta`, `pct_change` on the first entry: empty.
- Divide by zero, `pct_change` from zero, overflow, NaN (`(-8)^0.5`): empty.
- Empty shows as `–` and is a gap on charts. It is never shown as 0.

## 7. Evaluation

**Columnar.** Each AST node evaluates to one column covering every entry of the tracker in timestamp order. Calculated fields are evaluated in dependency order.

- Look-backs are one forward pass (`prev` carries the last value, `_last` keeps a window). No recursion into earlier entries, so `prev(prev(x))` and calculated fields that use other calculated fields stay O(nodes × entries).
- The result cache is keyed by `(trackerId, tracker data revision, local day if the formula uses days_since)`. The revision goes up on any write to the tracker's entries or fields. Old keys are simply dropped. Results are **never** written to the DB, only to this in-memory cache. CSV export recomputes them.
- The AST cache is in memory, keyed by source text. *Deviation from the brief*, which asked for a stored AST: parsing 500 characters takes microseconds, and a stored AST is one more thing that can go stale or need migrating.
- Threshold: more than 2,000 entries evaluates on a worker isolate with the load (see `plan.md`, "Off the UI isolate").

## 8. Dependencies and cycles

- Graph: calculated field → every calculated field it references. Depth-first search on save and on every keystroke for the field being edited.
- A reference to itself is a cycle even inside `prev()` or `delta()` (screen 13 shows `delta(BMI)` inside BMI as an error).
- The editor leaves the field itself and everything that depends on it out of autocomplete.
- A cycle found at load (for example a hand-edited backup) marks every field in it invalid. The entries still open.

## 9. Issues

`FormulaIssue(severity, code, start, end, message, {fix})`. The editor underlines `[start, end)` in red for errors and amber for warnings, and lists the messages below the input. Save is disabled while any error exists. Warnings do not block.

Messages marked ★ are the design's exact words.

| Code | Severity | Message |
|---|---|---|
| `expectedValue` ★ | error | Expected a value after **−** |
| `empty` | error | Type a formula, for example a / b |
| `unexpectedChar` | error | **#** can't be used in a formula |
| `missingParen` | error | Missing a closing ) |
| `extraParen` | error | This ) has no matching ( |
| `implicitMultiply` | error | Add × between **2** and **a** |
| `unknownField` ★ | error | Unknown field **e**. This tracker has a, b, c, d. |
| `unknownFunction` | error | Unknown function **avrg**. Did you mean avg_last? |
| `argCount` | error | **round** takes 1 or 2 values, this has 3 |
| `argType` | error | **days_since** needs a date. **a** is a number. |
| `opType` | error | Can't add a date and a number |
| `nLiteral` | error | The number of entries must be a whole number from 1 to 365 |
| `circular` ★ | error | Circular reference: BMI uses itself |
| `circularChain` | error | Circular reference: BMI → Weekly change → BMI |
| `tooLong`, `tooDeep` | error | This formula is too long / has too many brackets |
| `divideByZero` ★ | warning | Possible divide by zero when **b** = 0. Entries without a height are skipped. |
| `archivedField` ★ | warning while editing, error state on the field | Waist (**c**) is archived. New entries show no value until you restore it or edit the formula. |

- `divideByZero` appears when the divisor is not a non-zero literal and not a field whose validation minimum is above 0.
- Valid state ★: "Valid · returns a number with 1 decimal".
- **Archived operand:** old entries still hold the archived values, so old results keep showing. New entries give empty. The field row, its card and its chart show the issue with **Restore** and **Edit formula**. Nothing is thrown.
- **Parse recovery:** the parser returns the first syntax error only. The checker returns everything it finds.

## 10. Editor (screens 04, 05)

- `FormulaController extends TextEditingController`, colouring in `buildTextSpan`. Span text equals source text, so caret and selection work normally.
- Every keystroke: tokenize, parse, check (well under 1 ms). The preview evaluates on the columns loaded **once** when the editor opened.
- The alias colours are the four from the handoff, cycled by alias index.
- Accessory strip above the keyboard: alias chips, then `+ − × ÷ ^ ( )` and the Functions key. Inserting a function puts the caret between the brackets.
- Autocomplete from the token under the caret: fields first, then functions.
- Preview: the last 5 entries with a column for each operand used, the result column, and a sparkline.

## 11. Tests (`test/core/formula/`)

1. **Tokenizer:** numbers, typographic operators, bad characters, exact positions.
2. **Parser:** precedence, associativity, unary minus with `^`, nesting, each syntax error with exact `start`/`end`.
3. **Types:** every row in §4 and every function with a right and a wrong type.
4. **Functions:** values, gaps in the middle, first entry, window larger than the history, back-dated entries, ties on timestamp.
5. **Dates:** `days_between` across a DST change and a leap day.
6. **Missing values:** divide by zero, NaN, overflow, null propagation.
7. **Graph:** self, two-step and three-step cycles; calculated uses calculated; order of evaluation.
8. **Archived field:** old results stay, new are empty, restore brings them back.
9. **Units:** BMI gives 23.4 for 72.4 kg and 176 cm, and the same when entered as lb and in.
10. **Fuzz:** 10,000 random strings never throw and always return in bounds positions.
