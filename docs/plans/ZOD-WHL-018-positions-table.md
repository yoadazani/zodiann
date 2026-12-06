# ZOD-WHL-018 The positions table: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, this session) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the 11-row positions table: each body's glyph and name, sign, position and motion, with the row under the pointer selected, and the phone's reduced layout.

**Architecture:** One widget in `feature_wheel`, `WheelPositionsTable`, built on `ZodiannTable`. It takes the screen's position results as an input (as `UnderPointerReadout` takes longitudes) and watches the screen's one provider only for the selected body. What a row shows, and which body is selected, are pure functions.

**Tech Stack:** Flutter, `flutter_riverpod`, `astro_core` (`ZodiacPosition`, `motionOf`, `BodyMotion`, `degreesApart`), `shared_ui` (`ZodiannTable`, tokens, `ZodiannLocalizations`, `ZodiannGlyphs`).

**Spec:** `assets/zodiann-specification.md` WH-15; `design-reference/zodiann/MASTER.md` §7.3 "Positions table" and §10 "Tables"; `DESIGN_DECISIONS.md` D8; `_source/wheel.html` (`posRows`, `.pos-panel`, the 1100 and 700 media blocks); `_source/kit.css` (`.motion`, `.pos`, `.retro`); `_source/kit.js` strings; screenshots `screens/01-zodiac-wheel_desktop_en_dark.png`, `responsive/mobile/zodiac-wheel_mobile_en_dark.png`; task file `docs/development/zodiac-wheel/ZOD-WHL-018-build-the-positions-table.md`.

## Decisions

- **D1. Input is the screen's results map.** `WheelPositionsTable` takes `Map<Body, EphemerisResult> results` (required), the map `WheelScreen` computes through `WheelPositionsCache`, not the longitudes map: the motion needs the speed, and a failed body must still get a row. It computes nothing and never asks the port. ZOD-WHL-025 passes the screen's map down.
- **D2. Eleven rows always,** in `Body` order. A body whose result is not `EphemerisSuccess` keeps its row: glyph and name, then "—" in the sign, position and motion cells (the position cell carries the spoken text "No position"). The failure line under the wheel (ZOD-WHL-014) stays the place that names the cause.
- **D3. Selected row = the body nearest the pointer within 3°.** `bodiesNearPointer` may return several; the table selects the one with the smallest `degreesApart`, and on an exact tie the earlier in `Body` order. No body within the orb: no row is selected. The same `pointerOrbDegrees` rule as the readout, so the table and the readout never disagree about "near" (D8 of the design decisions).
- **D4. Rows are read-only here.** Tapping a row to rotate the wheel is ZOD-WHL-019; this task passes no `onTap`, so rows have no hover fill and are not buttons. ZOD-WHL-019 adds `onTap` and the localized `semanticLabel`.
- **D5. Layouts by width.** Density is compact at width `<= ZodiannBreakpoints.desktop` (the kit's `max-width: 1100px` is inclusive, while `ZodiannBreakpoint` calls exactly 1100 desktop, so the widget compares the width itself, as the `ZodiannTableDensity` note says the caller must), regular above it; all four columns down to 700. Phone (below 700): compact, Motion column and sign names dropped, ℞ after the position. The breakpoint is the screen's (`MediaQuery.sizeOf(context).width`), never the table's own width.
- **D6. ℞ on the phone** follows the kit: `℞` in `asp-hard` weight 600 after the position for every body whose motion is retrograde or the mean state (the node shows it in the kit). Its spoken text is the motion label ("Retrograde" or "Mean"), because the Motion column is gone there.
- **D7. Motion cell:** `Direct` in `text-2`; `℞ Retrograde` and `℞ Mean` with the glyph in `asp-hard` 600 and the word in the table text colour (kit `.motion`, `.retro`). The glyph is excluded from semantics where the word follows.
- **D8. Position text** is `ZodiacPosition.degreeMinute`, forced left to right (as the readout and chips do), weight 500 (kit `.pos`). The minute is floored by `ZodiacPosition`; the table does no arithmetic of its own.
- **D9. Strings:** new keys in EN and HE for the four column labels, the three motion labels and "No position". Column and motion labels are generic names (`tableColumnBody`, ...) because ZOD-WHL-021 reuses them. HE text from `kit.js`. No other copy: the panel title, "11 bodies" meta and panel shell belong to ZOD-WHL-025.
- **D10. No screen wiring, no provider** (ARCH-3). The table is not mounted until ZOD-WHL-025 (the `/wheel` route is a stub), so there is no on-device check.
- **D11. Task state after this plan: In Progress.** Criteria 1 and 2 are verified here on fake and real ports through widget tests. Criterion 3's "matching the mobile screenshot" is verified by the fidelity test (Task 5) and a screenshot match on a phone is not possible until WHL-025 mounts it, so the task stays In Progress with criterion 3 open, as ZOD-WHL-014 did, unless the review decides the fidelity test is enough (to settle with the owner at completion).
- **Outside this task:** panel, head, clipping (ZOD-WHL-025), row tap (ZOD-WHL-019), the visible-bodies setting (ZOD-SET-006: the caller would pass fewer results; the table renders what it is given, but the "11 bodies" meta is WHL-025's).

## Global Constraints

- TDD per task: a failing test first, run it and see it fail for the expected reason.
- No new dependency. No change to `shared_ui` widgets (`ZodiannTable` is used as is). New tokens only if a measured reference size has no token.
- Names in the barrel (`feature_wheel.dart`) are specific (`WheelPositionsTable`, `bodyUnderPointer`), not generic.
- ARB edits keep each file's line endings (WHL-014 review minor: `app_he.arb` once gained CRLF).
- Keys of rows are the `Body` enum, never the translated string.
- Run `flutter` through the pinned SDK path (memory: the FVM launcher swallows exit codes); rerun only unrun tests after an interruption, one package at a time.

## Review Focus

- The selection rule in a tie, at the 3° edge and across 0°/360°.
- That a body drag does not rebuild eleven rows on every frame (the table watches only the selected body).
- The phone layout: spoken motion with the Motion column gone; ℞ for the node.
- Hebrew: column order flips, position stays left to right.
- A failed body, and all ten failing.
- Large text scale: no cut or overlapping cell.

## Tasks

### Task 1: Strings

**Files:** `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb`, generated localizations (as the repo generates them), `packages/shared_ui/test/l10n/` key-parity test (exists).

- [ ] Add `tableColumnBody`, `tableColumnSign`, `tableColumnPosition`, `tableColumnMotion`, `motionDirect`, `motionRetrograde`, `motionMean`, `wheelPositionNone` with `@` descriptions. EN: Body, Sign, Position, Motion, Direct, Retrograde, Mean, No position. HE: גוף, מזל, מיקום, תנועה, ישירה, נסיגה, ממוצע, and a Hebrew "no position" (written for this task, to confirm).
- [ ] Regenerate, run the key-parity test (red before the HE keys exist, green after).
- [ ] Commit.

### Task 2: What a row shows and which row is selected (pure)

**Files:** `packages/feature_wheel/lib/src/table/positions_rows.dart`; test `packages/feature_wheel/test/table/positions_rows_test.dart`.

- [ ] Red first. `bodyUnderPointer(Map<Body, double> longitudes, double pointer) → Body?`: nearest within `pointerOrbDegrees`, ties to the earlier `Body`, null when none; tests: Sun 17.05 and Moon 18.68 at pointer 17.05 → Sun; equidistant pair → earlier; 3° exactly included, 3.0000001 not; 359° and 2° at pointer 0.5; empty map; a missing body ignored.
- [ ] `PositionsRow` (body, `ZodiacPosition?`, `BodyMotion?`) and `positionsRows(Map<Body, EphemerisResult>) → List<PositionsRow>` in `Body.values` order, 11 entries, failures with nulls. Tests: success maps through `ZodiacPosition.fromLongitude` and `motionOf` (speed < 0 → retrograde, 0 → direct, node → mean regardless of speed); a failure has no position and no motion; the minute is floored (a longitude just under a whole minute).
- [ ] Commit.

### Task 3: The table widget, desktop and tablet layouts

**Files:** `packages/feature_wheel/lib/src/table/wheel_positions_table.dart`; export in `feature_wheel.dart`; test `packages/feature_wheel/test/table/wheel_positions_table_test.dart`; harness `test/support/table_harness.dart` (modelled on `readout_harness.dart`).

- [ ] Step 1, measure: from the desktop screenshot and `wheel.html`, settle the four column widths (flex shares), the glyph size and gap in the Body and Sign cells, the weight of the position, and the density at exactly 1100 (kit `max-width: 1100px`). Record the numbers in the test file header. Any size without a token becomes a named `ZodiannSize` token in `shared_ui`.
- [ ] Red: 11 rows in `Body` order; each row's strings equal the expected glyph, name, sign glyph and name, `degreeMinute` and motion label from a `FakePort` map; the selected row follows `wheelStateProvider.setPointerLongitude` (Sun at 17.05 selected; move to 228 → Moon or none, as the rule says); no row selected with no body near; `semantics.selected` on exactly that row; the table does not rebuild unselected rows when the pointer moves within the same selection (provider observer plus a build counter); a failed body shows "—" and its row still exists, and ten failures still give eleven rows.
- [ ] Implement with `ZodiannTable`: columns Body / Sign / Position / Motion; body glyph in `BodyColors.of(body)`, sign glyph in the element colour (`elementColor`), both glyphs `ExcludeSemantics`; the rows keyed by `Body`; density per D5; `Directionality` left alone (the table follows the locale), the position cell `TextDirection.ltr`.
- [ ] Hebrew test: the Body column is at the right edge, the position text still reads left to right.
- [ ] Commit.

### Task 4: The phone layout

**Files:** same widget and test files.

- [ ] Red, view width 390 (and 699 and 700 for the edge): three columns (Body, Sign, Position), no sign names, no Motion header; ℞ after the position for a retrograde body and for the node, none for a direct body; the ℞ node's spoken text is the motion word; Hebrew phone layout; text scale 2.0 at 320 wide leaves every cell readable (no overflow exception, names ellipsized not overlapped).
- [ ] Implement: the same widget with the reduced column set and cells; no second widget.
- [ ] Commit.

### Task 5: Fidelity against the design kit

**Files:** `packages/feature_wheel/test/table/wheel_positions_table_fidelity_test.dart`, reference data under `test/fixtures/positions_table/` (generated as the earlier wheel layers' fixtures were).

- [ ] Render the kit's positions table in Chrome for desktop (1440) and phone (390), EN dark, as the earlier wheel tasks did, and extract column left edges, row height, glyph and text positions, selected-bar width and the ℞ position. Compare the widget's geometry to them within the tolerance the earlier fidelity tests used, in a panel of the reference width. Record the Chrome use and the tolerances in the file header.
- [ ] Commit.

### Task 6: Verify, review and record

- [ ] Run, one package at a time: `feature_wheel` tests, `shared_ui` l10n tests, `flutter analyze`, `dart format --set-exit-if-changed`, the architecture guards (ARCH-3 names, barrel).
- [ ] Independent whole-branch review by a fresh reviewer; fix important findings test first.
- [ ] Records: the task file (status In Progress, criteria ticked as verified, notes), `TASKS.md`, hand-offs to ZOD-WHL-019 (add `onTap` and `semanticLabel`; D4), ZOD-WHL-025 (mount in a panel with `Clip.antiAlias`, head "Positions" and meta, pass the screen's results map, no `IntrinsicHeight`), ZOD-WHL-013 (the table's semantics), ZOD-WHL-021 (reuse the column and motion strings); `docs/PROGRESS.md` (current task, decisions, verification with commands and head, Git state, next recommendation).
- [ ] Commit, push, open the PR; record its link in a follow-up commit.

## Risks

- **The selected row is invisible in the app** until ZOD-WHL-025 mounts it (D10, D11).
- **Hebrew "no position" and the HE column words** are taken or written without a native review; flag at completion.
- **A table inside a panel with no bounded width** asserts; the hand-off to ZOD-WHL-025 says so.
- **Chrome is needed once** to render the references (Task 5).

## Execution

Sequential, in this session: the tasks share one widget and its test files.
