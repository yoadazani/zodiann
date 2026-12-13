# ZOD-SQR-017 Compass Axis Labels Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task (sequential, in this session). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Show "90° N", "270° S", "0° W" and "180° E" in a 24 px band outside each edge of the square, on the same physical edges in English and Hebrew.

**Architecture:** A new `SquareAxisFrame` in `feature_square` pads its child by the band width and places the four labels in the bands. `SquareScroller` wraps `SquareBoard` in it, inside the horizontal scroll view, and adds the two side bands to the width it reserves from `SquareCellSizer`.

**Tech Stack:** Flutter widgets, gen-l10n ARB files (`shared_ui`), `gann_core`'s `CompassDirection`.

**Spec:** `docs/development/gann-square/ZOD-SQR-017-build-the-compass-axis-labels-around-the-square.md`, specification Appendix C, `design-reference/zodiann/MASTER.md` §8.2 "Axis labels", `DESIGN_DECISIONS.md` D13. Mockups: `screens/02-square-of-nine_dates_desktop_en_dark.png`, `..._he_dark.png`, `responsive/mobile/square-of-nine_datetime_mobile_he_dark.png`; CSS: `_source/kit.css` `.sq-frame`; markup: `_source/kit.js` `squareHTML`.

## Global Constraints

- Band: 24 px outside the square on each edge. Phones show the labels too.
- North top, south bottom, west left, east right: **physical** edges; the square never mirrors (SQ-21).
- West reads bottom to top (`RotatedBox(quarterTurns: 3)`), east top to bottom (`quarterTurns: 1`).
- Each label reads left to right, degree then letter ("90° N", "90° צפ׳"), in both languages.
- Degree in the `axis` colour (`SquareColors.axis`), letter in `text-3` (`ZodiannSurfaces.text3`), type role `micro` (11).
- Letters are this task's own ARB keys, not `directionName`: en `W N E S`; he `מע׳ צפ׳ מז׳ דר׳`, where the last character is the geresh U+05F3, not an apostrophe.
- No numeric layout literal outside `shared_ui`'s tokens; no string literal in `Text`/`TextSpan(text:)`; every `app_*.arb` has the same keys and the template keys are described.
- Work on branch `task/ZOD-SQR-017-compass-axis-labels`.
- Judge every run by its printed result, or call the pinned SDK in `$HOME/fvm/versions/3.50.0/bin` by path; do not rely on the exit code of `fvm`.

## Decisions

- **D1, weight (product owner, 2026-12-13):** the degree is 500, the letter 400. `kit.css` `.sq-frame .ax b` and the mockups draw the degree at 600, but MASTER §3 gives axis labels 400 to 500; MASTER is followed, as in ZOD-SQR-006 decision (a).
- **D2, text scaling:** the band is a fixed 24 px and never depends on the text. The labels' text scale is clamped to 1.5 (11 × 1.45 × 1.5 = 23.9), as the top bar and drawer headers do.
- **D3, screen readers:** each label is read as the degree and the full direction name (`directionName`: "90° north", "90° צפון"), not as the abbreviation.
- **D4, placement:** the frame lives inside `SquareScroller` (ZOD-SQR-015 decision (e)). Top and bottom labels centre on the square's width, left and right ones on its height; on a scrolled square they scroll with it.
- **D5, sizing consequence:** the 48 px of side bands is reserved (ZOD-SQR-014's note), so some squares get smaller cells than today. Example: numbers 9×9 on a 390 px phone goes from 38 to 34 px cells.

## Review Focus

1. Large system text (2.0×): no overflow error, and the board does not move. Pinned in Task 2.
2. The smallest square (3×3, ~118 px wide): all four labels fit inside their edge. Pinned in Task 2.
3. A Hebrew (right-to-left) ambient direction reordering a label to "צפ׳ 90°". Pinned in Task 2.
4. Legibility of both colours in both themes (NFR-X5) on the panel surface. Pinned in Task 2.
5. A 61×61 square: the far labels are reachable by scrolling and nothing throws. Pinned in Task 3.

---

### Task 1: The band token and the four letters

**Files:**
- Modify: `packages/shared_ui/lib/src/theme/tokens/zodiann_dimensions.dart` (`ZodiannSize`)
- Modify: `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb`, and the generated `zodiann_localizations*.dart`
- Test: `packages/shared_ui/test/theme/dimensions_test.dart`, `packages/shared_ui/test/l10n/square_axis_copy_test.dart`

**Interfaces:**
- Produces: `ZodiannSize.squareAxisBand` (`double`, 24); `ZodiannLocalizations.squareAxisWest`, `squareAxisNorth`, `squareAxisEast`, `squareAxisSouth` (`String` getters).

- [ ] **Step 1: Failing test.** Add `'squareAxisBand': (ZodiannSize.squareAxisBand, 24),` to the size map in `dimensions_test.dart`, with the comment `// ZOD-SQR-017: MASTER §8.2, kit.css .sq-frame.` Create `square_axis_copy_test.dart` with `'kit.js agrees'`: read `axW`, `axN`, `axE`, `axS` for `en` and `he` from `design-reference/zodiann/_source/kit.js` (as the other copy tests in that folder do) and compare them with `squareAxisWest/North/East/South`; each Hebrew value ends in U+05F3.
- [ ] **Step 2: Run** `fvm flutter test test/theme/dimensions_test.dart test/l10n/square_axis_copy_test.dart` in `packages/shared_ui`. Expected: compile failures, `squareAxisBand` and `squareAxisWest` not defined.
- [ ] **Step 3: Add the token** (doc comment citing MASTER §8.2) and the four ARB keys with the values from Global Constraints. Each `@` description names the edge and cites kit.js `axW`/`axN`/`axE`/`axS`, ZOD-SQR-017.
- [ ] **Step 4: Regenerate and check.** `fvm flutter gen-l10n` in `packages/shared_ui`, then at the root `fvm dart run melos run l10n:check` and the tests from Step 2. Expected: all pass.
- [ ] **Step 5: Commit** `feat(ZOD-SQR-017): add the axis band token and compass letters`.

### Task 2: `SquareAxisFrame`

**Files:**
- Create: `packages/feature_square/lib/src/layout/square_axis_frame.dart`
- Modify: `packages/feature_square/lib/feature_square.dart` (export it)
- Test: `packages/feature_square/test/layout/square_axis_frame_test.dart`

**Interfaces:**
- Consumes: Task 1; `CompassDirection` (`gann_core`), `ZodiannEntityNames.directionName`, `ZodiannTextStyles.micro`, `SquareColors.axis`, `ZodiannSurfaces.text3`.
- Produces: `class SquareAxisFrame extends StatelessWidget { const SquareAxisFrame({super.key, required this.child}); final Widget child; }`. Its size is the child's plus `2 * squareAxisBand` on each axis. Each label carries `ValueKey(CompassDirection.north)` (and `.south`, `.west`, `.east`) on the widget that fills its band.

Structure: a `Directionality(ltr)` around a `Stack` of the padded child and four `Positioned` bands. The side bands span the child's height (top and bottom inset by the band), the top and bottom ones its width. Only the labels are under `MediaQuery.withClampedTextScaling(maxScaleFactor: 1.5)`. Each label is one `Text.rich` (`maxLines: 1`, `softWrap: false`) with `semanticsLabel` per D3. The degree is `'${direction.angleDegrees.toInt()}°'`; build both spans' strings in small functions so the literal guard stays green.

- [ ] **Step 1: Write the failing tests.** Harness: `pumpSquare` with `loadCellFonts`, the frame around `SizedBox(key: child, width: 300, height: 200)`, for `en` and `he`.
  - `'each label is on its physical edge'` (both locales): with `c` the child's rect and `f` the frame's, `f == c.inflate(24)`; north band `== Rect.fromLTRB(c.left, f.top, c.right, c.top)`, south `(c.left, c.bottom, c.right, f.bottom)`, west `(f.left, c.top, c.left, c.bottom)`, east `(c.right, c.top, f.right, c.bottom)`; the centre of each band's `RichText` equals the band's centre.
  - `'west reads upwards, east downwards'` (both locales): the `RotatedBox` under the west key has `quarterTurns` 3, under east 1; north and south have none.
  - `'degree then letter'` (both locales): the plain text is `0° W`/`90° N`/`180° E`/`270° S`, he `0° מע׳`/`90° צפ׳`/`180° מז׳`/`270° דר׳`; for the north label, the box of the `9` (from `RenderParagraph.getBoxesForSelection`) is left of the box of the first letter.
  - `'colours, size and weights'` (both themes): root style `fontSize` 11 and colour `text3`; degree span colour `SquareColors.axis`, weight `w500`; letter span inherits `text3`, `w400`.
  - `'screen readers hear the direction'`: `find.bySemanticsLabel('90° north')` in `en` and `'90° צפון'` in `he`, one each for all four directions (with semantics enabled).
  - `'large text keeps the band'`: wrap in `MediaQuery` with `TextScaler.linear(2)`; `takeException()` is null, `f == c.inflate(24)`, `tester.widget<RichText>(label).textScaler.scale(11) == 16.5`, each `RichText` lies inside its band and its text fits its box: on its `RenderParagraph`, `getMaxIntrinsicWidth(double.infinity) <= size.width + 0.01` and `getMaxIntrinsicHeight(double.infinity) <= size.height + 0.01`. (The band's tight constraints keep the rect inside even when the glyphs overflow, so the rect alone proves nothing.)
  - `'the smallest square holds its labels'`: child 118 × 118, `he`, scale 2; each `RichText` rect (use `tester.getRect`, which follows the rotation) lies inside its band and passes the same two intrinsic-size checks.
  - `'contrast on the panel'` (both themes): `axis` and `text3` against `ZodiannSurfaces.surface` are at least 4.5 (the ratio function as in `square_highlight_contrast_test.dart`).
- [ ] **Step 2: Run** `fvm flutter test test/layout/square_axis_frame_test.dart` in `packages/feature_square`. Expected: compile failure, `SquareAxisFrame` not defined.
- [ ] **Step 3: Implement `SquareAxisFrame`** and export it.
- [ ] **Step 4: Run** the same command. Expected: all pass.
- [ ] **Step 5: Commit** `feat(ZOD-SQR-017): draw the four compass labels around a square`.

### Task 3: Put the frame in `SquareScroller`

**Files:**
- Modify: `packages/feature_square/lib/src/layout/square_scroller.dart` (`build`, `_layout`)
- Test: `packages/feature_square/test/layout/square_scroller_test.dart`, `packages/feature_square/test/layout/square_scroller_reveal_test.dart`

**Interfaces:**
- Consumes: `SquareAxisFrame`, `ZodiannSize.squareAxisBand`.
- Produces: no API change.

- [ ] **Step 1: Update the tests to the new geometry** (intended changes, not regressions):
  - all four `$locale phone` tests ("hint, and the scroll starts at the left" and "a square that fits sits at the left", `en` and `he`): `_inset(tester)` is `36` (12 padding + 24 band);
  - in `square_scroller_reveal_test`, "reveal schedules its own frame and moves again": the offset for cell 1 becomes `179`, with the comment `12 + 24 + 1 + 7 * 45 + 22 - 195`;
  - `'sizing.scrolls agrees with the scroll view'`: `scrolls` is `grid + padding + 48 > width`;
  - `'above phone width a fitting square is centred'` is unchanged: the side bands are equal.
  - New `'the side bands come out of the cell size'`: at 390, numbers 9, the canvas is `9 * 34 + 10` wide and `maxScrollExtent` is 0.
  - New `'the labels scroll with the square'`: at 390, `he`, numbers 61: the west band starts 12 px right of the scroll view's left edge at offset 0; after `jumpTo(maxScrollExtent)` the east band ends 12 px left of its right edge; `takeException()` is null.
- [ ] **Step 2: Run** `fvm flutter test test/layout/square_scroller_test.dart test/layout/square_scroller_reveal_test.dart`. Expected: the changed and new tests fail; the others pass.
- [ ] **Step 3: Implement.** `reservedWidth: 2 * padding + 2 * ZodiannSize.squareAxisBand`; wrap `SquareAxisFrame` around `SquareBoard`. `key: _board` stays on `SquareBoard`, not on the frame: the reveal computes cell rects from the board.
- [ ] **Step 4: Run** `fvm flutter test` in `packages/feature_square` (the whole package; `square_ltr_test` must pass unchanged). Expected: all pass.
- [ ] **Step 5: Commit** `feat(ZOD-SQR-017): show the compass labels around the scrolling square`.

### Task 4: Compare with the mockups, review and verify

- [ ] **Step 1: Visual check.** With a temporary, uncommitted test, render `SquareScroller` (dates, 17×17, anchor 15.4.2026, fonts loaded) to PNG for `en` and `he` at 1440 wide and `he` at 390, into the session scratchpad. Compare label text, edge, rotation, colour and spacing with the three mockups. Delete the temporary test and confirm with `git status --short`. The degree is weight 500 (D1), lighter than the mockups' 600; that difference is intended and does not count against criterion 1.
- [ ] **Step 2: Independent review** of the whole branch (`superpowers:requesting-code-review`); resolve important findings test-first.
- [ ] **Step 3: Verify** (`superpowers:verification-before-completion`), from the root, with `$HOME/fvm/versions/3.50.0/bin` first on `PATH` and the pinned Dart called by path (the global `dart` is too old, and the FVM launcher can swallow exit codes): `"$HOME/fvm/versions/3.50.0/bin/dart" run melos run lint`, `… run melos run test`, `… test test/architecture`. Do not call `fvm.bat` with that folder on `PATH`.
- [ ] **Step 4: Records.** Tick the two acceptance criteria only if their evidence holds, set the status in the task file and `docs/development/TASKS.md`, update `docs/PROGRESS.md` (plan path, D1 to D5, commands and results with the code head, deferred minors, the note for ZOD-SQR-020: the labels are contrast-checked on `surface`, so the square sits in a panel); add the same note as a "From ZOD-SQR-017" line under Notes in `docs/development/gann-square/ZOD-SQR-020-implement-responsive-square-screen-layout-desktop-tablet-portrait.md`. No device check is possible until ZOD-SQR-020 mounts the square.
- [ ] **Step 5: Commit, push, open the PR** (skill Section 8).

## Acceptance criteria to evidence

| Criterion | Evidence |
|---|---|
| Four labels at the correct edges with correct rotation, matching the screenshot | Task 2 edge and rotation tests; Task 4 Step 1 |
| Same physical edges in Hebrew and English | Task 2 tests run in both locales; Task 3 `he` scroll test |

## Risks

- Cells get smaller where the square was close to the fit limit (D5). This follows SQ-20 and the ZOD-SQR-014 note.
- ZOD-SQR-018 (legend) and ZOD-SQR-020 (screen) are not touched.

## Independent work

None: the three code tasks are sequential. Execution is sequential in one session.

## Plan review

### Round 1 (2026-12-13): approve after corrections

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 | Critical | `square_scroller_reveal_test` hard-codes an offset that the west band moves (155 → 179) | Applied (Task 3) |
| I1 | Important | The two large-text tests passed even without the clamp | Applied (Task 2: intrinsic-size and text-scaler checks) |
| I2 | Important | Nothing checked the four letters against `kit.js` | Applied (Task 1: `square_axis_copy_test.dart`) |
| I3 | Important | `dart test test/architecture` would run the global Dart | Applied (Task 4 Step 3) |
| M1 | Minor | "Both `$locale phone` tests" are four tests | Applied |
| M2 | Minor | The ZOD-SQR-020 hand-off was only in PROGRESS | Applied (Task 4 Step 4) |

No finding needs a product-owner decision.

### Round 2 (2026-12-13, focused on the round 1 revision): approve

All round 1 findings are resolved; no Critical or Important finding. Three Minors, all applied: M1 (grammar of the ZOD-SQR-020 hand-off step), M2 (full path of the reveal test), M3 (do not rely on the exit code of `fvm`, in Global Constraints). No open items.

### Revision (2026-12-13): degree weight 600 → 500

Product-owner decision (D1). Focused review: approve; no Critical or Important finding. Minors: M1 (the visual check names the intended weight difference) applied; M2 (PROGRESS wording) applied. No open items.
