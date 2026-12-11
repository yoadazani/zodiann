# ZOD-SQR-012 Cell Details (Core Fields) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: superpowers:executing-plans (sequential, in this session). Steps use checkbox (`- [ ]`) syntax.

**Goal:** A details panel for the selected Square of Nine cell: head (number, highlight tag, Today tag), the eight rows of SQ-17, and the highlight line in words.

**Architecture:** A pure derivation (`SquareCellFacts`, from `spiralCell` and `classifyHighlight`) feeds a small localized-text file and three widgets (head, rows, line) composed by `SquareCellDetails`, which reads `selectedCell` from `squareStateProvider`. No new state, provider or dependency.

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0, `flutter_riverpod`, `gann_core`, `shared_ui` (`ZodiannPanel`, `ZodiannTag`, ARB localization).

**Spec:** `assets/zodiann-specification.md` SQ-17 (SQ-11 to SQ-15 for angle and highlights). Task: `docs/development/gann-square/ZOD-SQR-012-build-cell-details-core-fields.md`. Design: `design-reference/zodiann/MASTER.md` §8.3; `_source/kit.js` `cellDetails` and strings; `_source/square.html` `.det-*`; `screens/02-square-of-nine_{dates,numbers}_desktop_en_dark.png`, `..._dates_desktop_he_dark.png`.

## Global Constraints

- Branch `task/ZOD-SQR-012-cell-details-core-fields`; never commit to `main`.
- Spiral position and category come only from `spiralCell` and `classifyHighlight` (by position, as the canvas does). "Multiple of" and "which direction" come from the category, never from `angle % x`.
- `feature_square` keeps exactly one screen-state provider (ARCH-3).
- Every translatable string is an ARB key in `app_en.arb` (with `@` description) and `app_he.arb`, copied from `kit.js`; phrases are ICU placeholders, never concatenation. `tagToday` exists: reuse it.
- Numbers use `formatCellNumber` (comma groups, Western digits, L-14). Square root has exactly 4 decimals. Angles have at most 2 decimals, trailing zeros dropped.
- Spacing, radius, colour and text styles come from tokens and `ZodiannTextStyles` roles; a dimension with no token is a named `const` with its kit source.
- Math text (`139² = 19,321`, `√139 = 11.7898`, `90°`) and the head number are laid out left to right in Hebrew too (L-7).
- SDK: `"$HOME/fvm/versions/3.50.0/bin/{flutter,dart}"` by path (the FVM launcher can swallow exit codes). Run one package's tests at a time.

## Scope

- **In:** the head, the eight rows, the highlight line, the panel that holds them, en and he strings.
- **Out:** the date block (ZOD-SQR-013); tap-to-select (ZOD-SQR-010); placing the panel on a screen, sticky behaviour, and the tablet strip and phone head layouts (ZOD-SQR-020).

## Decisions

- **D1. The panel reads the selection itself.** `SquareCellDetails()` watches `squareStateProvider.select((s) => s.selectedCell)`. With nothing selected it takes no room (SQ-16 describes details only for a tapped cell; no empty-state text exists in the kit).
- **D2. The eighth accent bar is `eighth-ink`.** `_source/square.html` uses `var(--eighth)`, which is not defined, so the kit draws that bar in the text colour. The task file and MASTER §8.3 ask for the highlight's colour, so the bar is `eighth-ink`, the gray the sentence names. Axis uses `axis`, diagonal `diag`, no highlight and centre use `line`.
- **D3. The centre shows `—`** for ring, angle, direction and both multiples, "At the center" for the offset, and "The center has no angle" (as `kit.js`). The dash is `ZodiannGlyphs.noValue` (not translated, not in `ZodiannGlyphs.all`). `feature_wheel` keeps its own `noValue`; moving it is out of scope.
- **D4. The Today tag** shows when the selected cell equals `SquareTodayHost.of(context).value`, through a `ValueListenableBuilder` around that tag only. The panel needs a host above it and mounts none.
- **D5. Three public part widgets**, so ZOD-SQR-020 can arrange them side by side and ZOD-SQR-013 can insert its date block between the head and the rows.

## Review Focus

1. Hebrew: `139² = 19,321` and `√139 = 11.7898` must not reorder (test in Task 3).
2. An angle that does not terminate (cell 177, 45° ÷ 7) shows `6.43°`, in the row and in the sentence (Tasks 1, 2).
3. A resize that drops the selection must empty the panel, not throw (Task 3).
4. A narrow panel at 2× text scale: long values ("Between the axes and the diagonals") wrap, nothing overflows (Task 3).
5. The centre cell that is also today shows both tags (Task 3).

## Files

| File | Responsibility |
| --- | --- |
| Create `packages/feature_square/lib/src/details/square_cell_facts.dart` | Pure: what is true of cell `n`, and the math texts |
| Create `.../details/square_cell_details_text.dart` | Localized labels and sentences; tag variant; accent colour |
| Create `.../details/square_cell_details_parts.dart` | `SquareCellHead`, `SquareCellRows`, `SquareCellLine` |
| Create `.../details/square_cell_details.dart` | `SquareCellDetails`: selection + panel |
| Modify `packages/feature_square/lib/feature_square.dart` | Export the four files |
| Modify `packages/shared_ui/lib/src/theme/zodiann_glyphs.dart` | `noValue` |
| Modify `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb`, generated files | Strings |
| Create tests under `packages/feature_square/test/details/` | One file per task |

---

### Task 1: Cell facts and math text

**Files:** Create `details/square_cell_facts.dart`; test `test/details/square_cell_facts_test.dart`; modify `feature_square.dart`.

**Interfaces (produces):**

```dart
@immutable
final class SquareCellFacts {
  factory SquareCellFacts.of(int n);       // throws ArgumentError below 1, as spiralCell does
  final SpiralCell spiral;
  final HighlightCategory? category;       // classifyHighlight(spiral); null for none AND centre
  int get n;
  bool get isCenter;
  CompassDirection? get direction;         // atAngle(spiral.angle!) for axis and diagonal, else null
  bool? get isMultipleOf45;                // null for the centre; true for axis, diagonal
  bool? get isMultipleOf22Half;            // null for the centre; true when category != null
}
String squareSquaredText(int n);           // '139² = 19,321'
String squareRootText(int n);              // '√139 = 11.7898' (formatCellNumber on the left)
String squareAngleNumber(double degrees);  // '90', '337.5', '6.43' (no ° sign)
```

The file imports only `gann_core` and `foundation` (no riverpod).

- [ ] **Step 1: Write the failing tests**

```dart
test('cell 139, the reference', () {
  final f = SquareCellFacts.of(139);
  expect(f.spiral.ring, 6);
  expect(f.spiral.angle, 90);
  expect(f.category, HighlightCategory.axis);
  expect(f.direction, CompassDirection.north);
  expect((f.spiral.x, f.spiral.y), (0, -6));
  expect((f.isMultipleOf45, f.isMultipleOf22Half), (true, true));
  expect(squareSquaredText(139), '139² = 19,321');
  expect(squareRootText(139), '√139 = 11.7898');
});

test('ring 1 names all eight directions', () {
  expect([for (var n = 2; n <= 9; n++) SquareCellFacts.of(n).direction],
      CompassDirection.values);
});

test('eighth, none and centre have no direction', () {
  final eighth = SquareCellFacts.of(10);   // 337.5°
  expect((eighth.category, eighth.direction), (HighlightCategory.eighth, null));
  expect((eighth.isMultipleOf45, eighth.isMultipleOf22Half), (false, true));
  final none = SquareCellFacts.of(26);     // 330°
  expect((none.category, none.direction), (null, null));
  expect((none.isMultipleOf45, none.isMultipleOf22Half), (false, false));
  final center = SquareCellFacts.of(1);
  expect(center.isCenter, isTrue);
  expect((center.isMultipleOf45, center.isMultipleOf22Half), (null, null));
  expect(center.direction, isNull);
});

test('every cell of the largest square agrees with its angle', () {
  for (var n = 2; n <= 3721; n++) {
    final f = SquareCellFacts.of(n);
    final i = f.spiral.stepsFromAxis!, k = f.spiral.ring;
    // Integer oracle: angle = 45·i/k.
    expect(f.isMultipleOf45, i % k == 0, reason: '$n');
    expect(f.isMultipleOf22Half, (2 * i) % k == 0, reason: '$n');
    expect(f.direction != null, i % k == 0, reason: '$n');
  }
});

test('texts', () {
  expect(squareRootText(4), '√4 = 2.0000');
  expect(squareRootText(2), '√2 = 1.4142');
  expect(squareSquaredText(1), '1² = 1');
  expect(squareSquaredText(3721), '3,721² = 13,845,841');
  expect(squareRootText(3721), '√3,721 = 61.0000');
  expect([for (final d in [0.0, 90.0, 100.0, 330.0, 337.5, 45 / 7]) squareAngleNumber(d)],
      ['0', '90', '100', '330', '337.5', '6.43']);
});
```

- [ ] **Step 2: Run, expect failure** (undefined names)

`cd packages/feature_square && "$HOME/fvm/versions/3.50.0/bin/flutter" test test/details/square_cell_facts_test.dart`

- [ ] **Step 3: Implement** the interfaces above. `squareAngleNumber` is `toStringAsFixed(2)` with a trailing `\.?0+$` removed.
- [ ] **Step 4: Run, expect all pass.**
- [ ] **Step 5: Commit** `feat(ZOD-SQR-012): derive what the cell details show`

---

### Task 2: Strings and localized text

**Files:** Modify both ARB files, `zodiann_glyphs.dart`, `feature_square.dart` (export the new file); create `details/square_cell_details_text.dart`; tests `packages/feature_square/test/details/square_cell_details_text_test.dart` and `packages/shared_ui/test/l10n/square_cell_details_copy_test.dart`.

**Interfaces:**

- Consumes: `SquareCellFacts`, `squareAngleNumber` (Task 1); `ZodiannEntityNames.directionName`.
- Produces:

```dart
ZodiannTagVariant squareCellTagVariant(SquareCellFacts f);   // exhaustive switch on (isCenter, category), no default
String squareCellTagLabel(ZodiannLocalizations l, SquareCellFacts f);
String squareCellRingText(ZodiannLocalizations l, SquareCellFacts f);       // '6 (48 cells)' via cellsInRing; centre: dash
String squareCellAngleText(SquareCellFacts f);                              // '90°'; centre: dash
String squareCellDirectionText(ZodiannLocalizations l, SquareCellFacts f);  // centre: dash
String squareCellOffsetText(ZodiannLocalizations l, SquareCellFacts f);     // horizontal first; 'At the center'
String squareCellYesNo(ZodiannLocalizations l, bool? value);                // null: dash
String squareCellHighlightLine(ZodiannLocalizations l, SquareCellFacts f);
Color squareCellAccent(SquareCellFacts f, SquareColors square, ZodiannSurfaces surfaces); // D2
```

**ARB keys** (placeholders in braces; `int` for counts and ring, `String` for angle, direction, horizontal, vertical):

| Key | en | he |
| --- | --- | --- |
| `tagAxis` | Axis | ציר |
| `tagDiag` | Diagonal | אלכסון |
| `tagEighth` | Eighth | שמינית |
| `tagNone` | No highlight | ללא הדגשה |
| `tagCenter` | Center | מרכז |
| `squareDetailsCell` | Cell | תא |
| `squareDetailsSquared` | Squared | בריבוע |
| `squareDetailsRoot` | Square root | שורש ריבועי |
| `squareDetailsRing` | Ring | טבעת |
| `squareDetailsRingCells` | {ring} ({cells} cells) | {ring} ({cells} תאים) |
| `squareDetailsAngle` | Angle | זווית |
| `squareDetailsDirection` | Direction | כיוון |
| `squareDetailsOffset` | Offset from center | היסט מהמרכז |
| `squareDetailsMultiple45` | Multiple of 45° | כפולה של 45° |
| `squareDetailsMultiple22Half` | Multiple of 22.5° | כפולה של 22.5° |
| `squareDetailsYes` | Yes | כן |
| `squareDetailsNo` | No | לא |
| `squareDirectionAxis` | Axis, {direction} | ציר, {direction} |
| `squareDirectionDiagonal` | Diagonal, {direction} | אלכסון, {direction} |
| `squareDirectionBetween` | Between the axes and the diagonals | בין הצירים לאלכסונים |
| `squareOffsetLeft` | {count} left | {count} שמאלה |
| `squareOffsetRight` | {count} right | {count} ימינה |
| `squareOffsetUp` | {count} up | {count} למעלה |
| `squareOffsetDown` | {count} down | {count} למטה |
| `squareOffsetBoth` | {horizontal}, {vertical} | {horizontal}, {vertical} |
| `squareOffsetAtCenter` | At the center | במרכז |
| `squareCompassTowards` | ICU select, below | ICU select, below |
| `squareLineAxis` | Blue: on the {angle}° axis, {direction} of the center | כחול: על ציר {angle}°, {direction} למרכז |
| `squareLineDiagonal` | Yellow: on the {angle}° diagonal, {direction} of the center | צהוב: על אלכסון {angle}°, {direction} למרכז |
| `squareLineEighth` | Gray: {angle}° is a multiple of 22.5° | אפור: {angle}° היא כפולה של 22.5° |
| `squareLineNone` | Not highlighted: {angle}° is not a multiple of 22.5° | לא מודגש: {angle}° אינה כפולה של 22.5° |
| `squareLineCenter` | The center has no angle | למרכז אין זווית |

`squareCompassTowards(String direction)` is the form used inside the sentence, called with `CompassDirection.name`:

```
en: {direction, select, west{west} northWest{north-west} north{north} northEast{north-east} east{east} southEast{south-east} south{south} southWest{south-west} other{}}
he: {direction, select, west{מערבית} northWest{צפון-מערבית} north{צפונית} northEast{צפון-מזרחית} east{מזרחית} southEast{דרום-מזרחית} south{דרומית} southWest{דרום-מערבית} other{}}
```

- [ ] **Step 1: Write the failing tests** (load with `lookupZodiannLocalizations(const Locale('en' / 'he'))`)

```dart
test('cell 139 in English', () {
  final f = SquareCellFacts.of(139);
  expect(squareCellTagLabel(en, f), 'Axis');
  expect(squareCellRingText(en, f), '6 (48 cells)');
  expect(squareCellAngleText(f), '90°');
  expect(squareCellDirectionText(en, f), 'Axis, north');
  expect(squareCellOffsetText(en, f), '6 up');
  expect(squareCellHighlightLine(en, f), 'Blue: on the 90° axis, north of the center');
});

test('cell 49, the numbers reference', () {
  final f = SquareCellFacts.of(49);
  expect(squareCellTagLabel(en, f), 'Diagonal');
  expect(squareCellDirectionText(en, f), 'Diagonal, south-west');
  expect(squareCellOffsetText(en, f), '3 left, 3 down');
  expect(squareCellRingText(en, f), '3 (24 cells)');
  expect(squareCellHighlightLine(en, f), 'Yellow: on the 315° diagonal, south-west of the center');
});

test('cell 139 in Hebrew', () {
  final f = SquareCellFacts.of(139);
  expect(squareCellDirectionText(he, f), 'ציר, צפון');
  expect(squareCellOffsetText(he, f), '6 למעלה');
  expect(squareCellRingText(he, f), '6 (48 תאים)');
  expect(squareCellHighlightLine(he, f), 'כחול: על ציר 90°, צפונית למרכז');
});

test('the sentence takes every direction in both languages', () {
  const english = ['west', 'north-west', 'north', 'north-east', 'east', 'south-east', 'south', 'south-west'];
  const hebrew = ['מערבית', 'צפון-מערבית', 'צפונית', 'צפון-מזרחית', 'מזרחית', 'דרום-מזרחית', 'דרומית', 'דרום-מערבית'];
  for (final d in CompassDirection.values) {
    expect(en.squareCompassTowards(d.name), english[d.index]);
    expect(he.squareCompassTowards(d.name), hebrew[d.index]);
  }
});

test('eighth, none, a long angle', () {
  expect(squareCellHighlightLine(en, SquareCellFacts.of(10)), 'Gray: 337.5° is a multiple of 22.5°');
  expect(squareCellDirectionText(en, SquareCellFacts.of(10)), 'Between the axes and the diagonals');
  expect(squareCellOffsetText(en, SquareCellFacts.of(10)), '2 left, 1 down');
  final long = SquareCellFacts.of(177);
  expect(squareCellAngleText(long), '6.43°');
  expect(squareCellHighlightLine(en, long), 'Not highlighted: 6.43° is not a multiple of 22.5°');
  expect(squareCellTagLabel(en, long), 'No highlight');
});

test('the centre', () {
  final f = SquareCellFacts.of(1);
  expect(squareCellTagLabel(en, f), 'Center');
  for (final s in [
    squareCellRingText(en, f),
    squareCellAngleText(f),
    squareCellDirectionText(en, f),
    squareCellYesNo(en, f.isMultipleOf45),
  ]) {
    expect(s, ZodiannGlyphs.noValue);
  }
  expect(squareCellOffsetText(en, f), 'At the center');
  expect(squareCellHighlightLine(en, f), 'The center has no angle');
});
```

Plus one table test: cells 2, 3, 10, 26, 1 map to variants `axis, diagonal, eighth, noHighlight, center` and, with the graphite tokens, to accents `square.axis, square.diag, square.eighthInk, surfaces.line, surfaces.line`.

Copy test, following `square_size_copy_test.dart`: assert the exact en and he text of every key in the table above (placeholder keys with sample arguments; `squareCompassTowards` for all eight directions).

- [ ] **Step 2: Run, expect a compile failure (undefined names).** `cd packages/feature_square && "$HOME/fvm/versions/3.50.0/bin/flutter" test test/details/square_cell_details_text_test.dart`; `cd packages/shared_ui && "$HOME/fvm/versions/3.50.0/bin/flutter" test test/l10n/square_cell_details_copy_test.dart`
- [ ] **Step 3: Add the keys and `noValue = '\u{2014}'`**, then `cd packages/shared_ui && "$HOME/fvm/versions/3.50.0/bin/flutter" gen-l10n`.
- [ ] **Step 4: Implement the text functions.**
- [ ] **Step 5: Run both tests again, then `"$HOME/fvm/versions/3.50.0/bin/flutter" test test/l10n` in `packages/shared_ui` and `"$HOME/fvm/versions/3.50.0/bin/dart" test test/architecture` from the root** (ARB parity, no literals). Expect pass.
- [ ] **Step 6: Commit** `feat(ZOD-SQR-012): add the cell details strings and sentences`

---

### Task 3: The panel

**Files:** Create `details/square_cell_details_parts.dart`, `details/square_cell_details.dart`; test `test/details/square_cell_details_test.dart`; modify `feature_square.dart`.

**Interfaces:**

- Consumes: Tasks 1 and 2; `ZodiannPanel(bodyPadding: EdgeInsets.zero)`, `ZodiannTag`, `SquareTodayHost.of`, `squareStateProvider`, `formatCellNumber`.
- Produces: `SquareCellHead({required SquareCellFacts facts})`, `SquareCellRows({required SquareCellFacts facts})`, `SquareCellLine({required SquareCellFacts facts})`, `SquareCellDetails()`.

**Layout** (from `square.html`; `pad` is `ZodiannLayout.of(context).panelPadding`):

| Part | Rules |
| --- | --- |
| Head | padding `pad`; label "Cell" in `label` at w400, `text2`; 2 below it the number in `displayReadout` with height 1.05, inside `FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft)` so that it shrinks rather than breaks,, LTR and physically left-aligned in both languages (as the Hebrew reference; the label and tags follow the ambient direction); `s3` below it the tags in a `Wrap`, spacing `s2`; then a 1 px `lineSoft` rule |
| Rows | padding `s2` top, `pad` sides, `s4` bottom; each row 9 above and below, `small`; label `text2`; `s4` gap; value w500, `text`, end-aligned; 1 px `lineSoft` rule under every row but the last; a row is one semantics node (`MergeSemantics`) |
| Row order | Squared, Square root, Ring, Angle, Direction, Offset from center, Multiple of 45°, Multiple of 22.5° |
| Row width | label at most 55 % of the row, value takes the rest; both wrap. The 55 % is this plan's own value, so a long label cannot squeeze the value out (the kit's grid is `auto 1fr`). When the value's longest unbreakable part (`TextPainter.minIntrinsicWidth`) does not fit beside the label, the row stacks the label above the value, which takes the full width (still end-aligned, same left-to-right rules) |
| Line | margin `pad` sides and bottom; radius `ZodiannRadius.md`, clipped; fill `bgRaised`; 3 wide start bar in `squareCellAccent`; padding `s3` / `s4`; `small`, `text` |
| LTR values | Squared, Square root, Angle: `Text(textDirection: TextDirection.ltr, textAlign: rtl ? TextAlign.left : TextAlign.right)`, `rtl` from the ambient `Directionality`. Not `TextAlign.end`: it resolves against the forced LTR and puts the Hebrew value beside its label |

- [ ] **Step 1: Write the failing widget tests.** The file calls `setUpAll(loadCellFonts)` (`test/support/load_cell_fonts.dart`): the fit checks need real glyph widths. Helper: `pumpSquare` with `SquareTodayHost(child: SizedBox(width: 360, child: SquareCellDetails()))`, `squareOverrides(FakeClock(DateTime.utc(2026, 11, 9, 12)), zone: FixedOffsetTimeZone(120))`, then `setAnchor(anchorAtLocalMidnight(2026, 4, 15, zone))`, as `square_today_summary_test.dart` does.

  | Test | Action | Expect |
  | --- | --- | --- |
  | reference 139 (criterion 1) | `select(139)` | texts `Cell`, `139`, `Axis`, `Squared`, `139² = 19,321`, `Square root`, `√139 = 11.7898`, `Ring`, `6 (48 cells)`, `Angle`, `90°`, `Direction`, `Axis, north`, `Offset from center`, `6 up`, both "Multiple of" labels, `Yes` twice, `Blue: on the 90° axis, north of the center`; no `Today` |
  | reference 49 | numbers mode, size 13, `select(49)` | `√49 = 7.0000`, `49² = 2,401`, `Diagonal, south-west`, `3 left, 3 down`; no `Today` |
  | row order | `select(139)` | the eight labels' `dy` strictly increase |
  | label and value pairs (criterion 1) | `select(139)`, then `select(10)` | for each pair, `find.descendant(of: find.ancestor(of: find.text(label), matching: find.byType(MergeSemantics)), matching: find.text(value))` finds one. 139: Squared `139² = 19,321`; Square root `√139 = 11.7898`; Ring `6 (48 cells)`; Angle `90°`; Direction `Axis, north`; Offset from center `6 up`; Multiple of 45° `Yes`; Multiple of 22.5° `Yes`. 10: Angle `337.5°`; Direction `Between the axes and the diagonals`; Offset from center `2 left, 1 down`; Multiple of 45° `No`; Multiple of 22.5° `Yes` |
  | tag | `select(139)`, then 49 | first `ZodiannTag.variant` is `axis`, then `diagonal` |
  | today | `select(209)` | two tags, the second `today`; `select(139)` leaves one |
  | today moves | `select(210)`, one tag; set `clock.now = DateTime.utc(2026, 11, 10, 12)`; `await tester.pump(const Duration(minutes: 1))` | the Today tag appears |
  | centre today | anchor `2026-11-09`, `select(1)` | tags `center` and `today` |
  | nothing selected | no selection | `find.byType(ZodiannPanel)` finds nothing; size height 0 |
  | resize drops it | `select(139)`, `setSize(9)` | panel gone, no exception |
  | Hebrew order | locale `he`, `select(139)` | for `139² = 19,321` and `√139 = 11.7898` the first character's box is left of the last's (`RenderParagraph.getBoxesForSelection`) and each value is on one line (its glyph boxes share one top); the global left of the first glyph box of `139² = 19,321` and of `90°` is within 1 px of `getTopLeft(find.byType(SquareCellRows)).dx + 20`, and of the head number `139` within 1 px of `getTopLeft(find.byType(SquareCellHead)).dx + 20`; the value is left of its label |
  | English alignment | locale `en`, `select(139)` | the global right of the last glyph box of `139² = 19,321` is within 1 px of `getTopRight(find.byType(SquareCellRows)).dx - 20` |
  | Hebrew texts | same | `תא`, `ציר`, `6 למעלה`, `כחול: על ציר 90°, צפונית למרכז` |
  | narrow, large text | the panel inside a `SingleChildScrollView` (the screen owns scrolling, ZOD-SQR-020), width 240, a `Builder` giving `MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(2))`; `select(10)`; then `setSize(61)`, `select(3721)` | `tester.takeException()` is null after each; `find.text('3,721')` finds the head number; after each, the head number's glyph boxes (`RenderParagraph.getBoxesForSelection` over the whole string) share one top, and the Squared and Square root value paragraphs have `getMinIntrinsicWidth(double.infinity) <= size.width + 0.5` |
  | accent bar | `select(139)`, then 49 | the colour of the bar, found by `ValueKey('square-cell-accent')`, is graphite `axis`, then `diag` |

- [ ] **Step 2: Run, expect a compile failure (undefined names).** `cd packages/feature_square && "$HOME/fvm/versions/3.50.0/bin/flutter" test test/details/square_cell_details_test.dart`
- [ ] **Step 3: Implement the three parts and `SquareCellDetails`** (`ConsumerWidget`; null selection returns `const SizedBox.shrink()`, otherwise `ZodiannPanel` around a stretch `Column` of head, rows, line). Export both files.
- [ ] **Step 4: Run the new tests, then the whole package** `cd packages/feature_square && "$HOME/fvm/versions/3.50.0/bin/flutter" test`. Expect pass.
- [ ] **Step 5: Compare by eye.** A throwaway test (not committed) renders cell 139 (en and he) and cell 49 at width 360 in graphite and porcelain with the real fonts (`test/support/load_cell_fonts.dart`, plus `IBMPlexSans-Light.ttf` loaded in the throwaway test for the w300 head number) to PNG in the scratchpad; compare with the three reference screenshots and note any difference.
- [ ] **Step 6: Commit** `feat(ZOD-SQR-012): build the cell details panel`

---

### Task 4: Verify and record

- [ ] **Step 1:** Whole-branch review by a fresh reviewer (`superpowers:requesting-code-review`); fix important findings test-first.
- [ ] **Step 2:** From the root, with the pinned SDK first on `PATH` for Melos: `"$HOME/fvm/versions/3.50.0/bin/dart" run melos run lint` (exit 0); `"$HOME/fvm/versions/3.50.0/bin/dart" test test/architecture`; `"$HOME/fvm/versions/3.50.0/bin/flutter" test` in `packages/shared_ui`, `packages/feature_square` and `apps/astro_mobile`, one at a time.
- [ ] **Step 3:** Task file: tick the criteria that passed, set status. Add notes:
  - ZOD-SQR-010: `SquareCellDetails` follows `select`, so its wiring is only the tap; it needs a `SquareTodayHost` above it (placement is ZOD-SQR-020).
  - ZOD-SQR-013: insert the date block between `SquareCellHead` and `SquareCellRows`; the Hebrew adjective forms already exist as `squareCompassTowards`.
  - ZOD-SQR-020: arrange `SquareCellHead`, `SquareCellRows`, `SquareCellLine` for the tablet strip (240 column, 4-column grid) and the phone head (38 px number beside the tags); check the panel on a device once mounted.
- [ ] **Step 4:** Update `TASKS.md` and `docs/PROGRESS.md` (plan path, decisions D1 to D3, verification commands, results and code head).
- [ ] **Step 5:** Commit, push, open the PR into `main`, record its link.

## Execution

Sequential, in this session: each task consumes the previous one's interfaces.

## Plan review

**Round 1: approve after corrections.** No product-owner decision was raised.

| ID | Severity | Finding | Done |
| --- | --- | --- | --- |
| C1 | Critical | The narrow, large text test overflows vertically whatever the rows do; no test shows a number of 1,000 or more | Applied |
| I1 | Important | Alignment of the left-to-right texts in Hebrew under-specified and untested | Applied |
| I2 | Important | No test ties each value to its row | Applied |
| I3 | Important | Most new strings have no wording test | Applied: a copy test for every key |
| M1 | Minor | "today moves" needs the minute timer to fire | Applied |
| M2 | Minor | Task 2 does not export its file | Applied |
| M3 | Minor | Missing run commands and pinned paths | Applied |
| M4 | Minor | D2 cites the wrong file | Applied |
| M5 | Minor | The 55 % label width has no source | Applied |
| M6 | Minor | `feature_wheel` already has a dash constant | Applied (noted) |
| M7 | Minor | The accent bar test has no finder | Applied |
| M8 | Minor | The ZOD-SQR-010 note claims placement | Applied |

**Round 2 (focused): approve after corrections.** All round-1 findings resolved. No product-owner decision was raised.

| ID | Severity | Finding | Done |
| --- | --- | --- | --- |
| R2-I1 | Important | A number too wide for its box breaks mid-digits and the narrow-text test still passes | Applied: the head number scales down, a long value stacks under its label, the test checks both |
| R2-M1 | Minor | Without real fonts the square-root value wraps, weakening the Hebrew order check | Applied |
| R2-M2 | Minor | The by-eye render lacks the Light weight | Applied |

No open items.
