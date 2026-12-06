# ZOD-WHL-018 The positions table: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, this session) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the 11-row positions table: each body's glyph and name, sign, position and motion, with the row under the pointer selected, and the phone's reduced layout.

**Architecture:** One widget in `feature_wheel`, `WheelPositionsTable`, built on `ZodiannTable`. It takes the screen's position results as an input (as `UnderPointerReadout` takes longitudes) and watches the screen's one provider only for the selected body. What a row shows, and which body is selected, are pure functions.

**Tech Stack:** Flutter, `flutter_riverpod`, `astro_core` (`ZodiacPosition`, `motionOf`, `BodyMotion`, `degreesApart`), `shared_ui` (`ZodiannTable`, tokens, `ZodiannLocalizations`, `ZodiannGlyphs`).

**Spec:** `assets/zodiann-specification.md` WH-15; `design-reference/zodiann/MASTER.md` §7.3 "Positions table" and §10 "Tables"; `DESIGN_DECISIONS.md` D8; `_source/wheel.html` (`posRows`, `.pos-panel`, the 1100 and 700 media blocks); `_source/kit.css` (`.motion`, `.pos`, `.retro`); `_source/kit.js` strings; screenshots `screens/01-zodiac-wheel_desktop_en_dark.png`, `responsive/mobile/zodiac-wheel_mobile_en_dark.png`; task file `docs/development/zodiac-wheel/ZOD-WHL-018-build-the-positions-table.md`.

## Decisions

- **D1. Input is the screen's results map.** `WheelPositionsTable` takes `Map<Body, EphemerisResult> results` (required), the map `WheelScreen` computes through `WheelPositionsCache`, not the longitudes map: the motion needs the speed, and a failed body must still get a row. It computes nothing and never asks the port. ZOD-WHL-025 passes the screen's map down.
- **D2. Eleven rows always,** in `Body` order. A body whose result is not `EphemerisSuccess` keeps its row: glyph and name, then "—" in the sign, position and motion cells (a private `const _noValue = '—'` in `wheel_positions_table.dart`, doc-commented as a non-translatable placeholder and passed by variable, so `test/architecture/no_text_literals_test.dart` stays green; the position cell carries the spoken text "No position"). The failure line under the wheel (ZOD-WHL-014) stays the place that names the cause.
- **D3. Selected row = the body nearest the pointer within 3°.** `bodiesNearPointer` may return several; the table selects the one with the smallest `degreesApart`, and on an exact tie the earlier in `Body` order. No body within the orb: no row is selected. The same `pointerOrbDegrees` rule as the readout, so the table and the readout never disagree about "near" (D8 of the design decisions).
- **D4. Rows are read-only here (owner decision, 2026-12-06).** Tapping a row to rotate the wheel is ZOD-WHL-019; this task passes no `onTap`, so rows have no hover fill and are not buttons. ZOD-WHL-019 adds `onTap`, the localized `semanticLabel` and the focus and keyboard behaviour. This moves a responsibility that ZOD-UI-010's note gave to this task, so Task 6 writes it into ZOD-WHL-019's task file.
- **D5. Layouts by width.** Density is compact at width `<= ZodiannBreakpoints.desktop` (the kit's `max-width: 1100px` is inclusive, while `ZodiannBreakpoint` calls exactly 1100 desktop, so the widget compares the width itself, as the `ZodiannTableDensity` note says the caller must), regular above it (tested at 1100 compact and 1101 regular); all four columns down to 700. Phone (below 700): compact, Motion column and sign names dropped, ℞ after the position. The width is the screen's (`MediaQuery.sizeOf(context).width`), never the table's own. **At exactly 700** the table follows `ZodiannBreakpoint` (tablet, four columns), not the kit's inclusive `max-width: 700px`: MASTER §6 and the whole app treat 700 as tablet, and the 1 px difference is accepted.
- **D6. ℞ on the phone** follows the kit: `℞` in `asp-hard` weight 600 after the position for every body whose motion is retrograde or the mean state (the node shows it in the kit). Its spoken text is the motion label ("Retrograde" or "Mean"), because the Motion column is gone there. **The sign is spoken too:** on the phone the sign cell shows only the glyph, so it carries `Semantics(label: signName(sign))` (the glyph stays excluded). The kit's `display: none` removes the name for everyone; this table does not.
- **D7. Motion cell:** `Direct` in `text-2`; `℞ Retrograde` and `℞ Mean` with the glyph in `asp-hard` 600 and the word in the table text colour (kit `.motion`, `.retro`). The Motion cell is 13 (`--fs-sm`); at regular density the row text is 14, so the cell overrides it. The glyph is excluded from semantics where the word follows.
- **D8. Position text** is `ZodiacPosition.degreeMinute`, forced left to right (as the readout and chips do), weight 500, 14 (kit `.pos`, `--fs-md`). The minute is floored by `ZodiacPosition`; the table does no arithmetic of its own.
- **D9. Strings:** new keys in EN and HE for the four column labels, the three motion labels and "No position". Column and motion labels are generic names (`tableColumnBody`, ...) because ZOD-WHL-021 reuses them. HE text from `kit.js`. No other copy: the panel title, "11 bodies" meta and panel shell belong to ZOD-WHL-025.
- **D10. No screen wiring, no provider** (ARCH-3). The table is not mounted until ZOD-WHL-025 (the `/wheel` route is a stub), so there is no on-device check.
- **D11. Task state after this plan: In Progress.** Criteria 1 and 2 are verified here through widget tests: positions through `computeWheelPositions` over `FakePort` (fixed speed 1, so it never gives ℞), motion through hand-built `EphemerisSuccess` maps. Agreement with the real port is verified at the ZOD-WHL-025 and app level, where the screen's map reaches the table; no real port is available to `feature_wheel` tests. Criterion 3's "matching the mobile screenshot" is verified by the fidelity test (Task 5) and a screenshot match on a phone is not possible until WHL-025 mounts it, so the task stays In Progress with criterion 3 open, as ZOD-WHL-014 did, unless the review decides the fidelity test is enough (to settle with the owner at completion).
- **Outside this task:** panel, head, clipping (ZOD-WHL-025), row tap (ZOD-WHL-019), the visible-bodies setting (ZOD-SET-006: the caller would pass fewer results; the table renders what it is given, but the "11 bodies" meta is WHL-025's).

## Global Constraints

- TDD per task: a failing test first, run it and see it fail for the expected reason.
- No new dependency. No change to `shared_ui` widgets (`ZodiannTable` is used as is). New tokens only if a measured reference size has no token.
- Names in the barrel (`feature_wheel.dart`) are specific (`WheelPositionsTable`, `bodyUnderPointer`), not generic.
- ARB edits keep each file's line endings (WHL-014 review minor: `app_he.arb` once gained CRLF).
- Commits: `type(ZOD-WHL-018): summary`, with the attribution trailer the environment requires.
- Test commands (`PINNED` is the pinned SDK's `flutter` by path): `PINNED test <file>` in `packages/feature_wheel` or `packages/shared_ui`; the root guards with `dart test test/architecture`. A RED step fails for the stated reason (a missing symbol or a wrong value, never a setup error); GREEN reads "All tests passed".
- Keys of rows are the `Body` enum, never the translated string.
- Run `flutter` through the pinned SDK path (memory: the FVM launcher swallows exit codes); rerun only unrun tests after an interruption, one package at a time.

## Review Focus

- The selection rule in a tie, at the 3° edge and across 0°/360°.
- That a drag within one selection does not rebuild the rows (the table watches only the selected body; a selection change does rebuild them).
- The phone layout: spoken motion with the Motion column gone; ℞ for the node.
- Hebrew: column order flips, position stays left to right.
- A failed body, and all ten failing.
- Large text scale: no cut or overlapping cell.

## Tasks

### Task 1: Strings

**Files:** `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb`, the generated `zodiann_localizations*.dart`; tests `test/architecture/l10n_key_parity_test.dart` (root, exists) and `packages/shared_ui/test/l10n/zodiann_localizations_test.dart`.

- [ ] Add `tableColumnBody`, `tableColumnSign`, `tableColumnPosition`, `tableColumnMotion`, `motionDirect`, `motionRetrograde`, `motionMean`, `wheelPositionNone` with `@` descriptions. EN: Body, Sign, Position, Motion, Direct, Retrograde, Mean, No position. HE: גוף, מזל, מיקום, תנועה, ישירה, נסיגה, ממוצע, and `אין מיקום` for `wheelPositionNone` (written for this task, to confirm).
- [ ] Red: in `zodiann_localizations_test.dart` assert the EN and HE value of all eight keys (fails: keys missing). Run: `PINNED test test/l10n/zodiann_localizations_test.dart` in `packages/shared_ui`.
- [ ] Regenerate with `PINNED gen-l10n` in `packages/shared_ui`, then the pinned `dart run melos run l10n:check` (fails on stale generated output) and `dart test test/architecture/l10n_key_parity_test.dart` from the root. All green.
- [ ] Commit.

### Task 2: What a row shows and which row is selected (pure)

**Files:** `packages/feature_wheel/lib/src/table/positions_rows.dart`; test `packages/feature_wheel/test/table/positions_rows_test.dart`.

- [ ] Red first (Run: `PINNED test test/table/positions_rows_test.dart` in `packages/feature_wheel`; expected failure: `bodyUnderPointer` and `positionsRows` are not defined). `bodyUnderPointer(Map<Body, double> longitudes, double pointer) → Body?`: nearest within `pointerOrbDegrees`, ties to the earlier `Body`, null when none; tests: Sun 17.05 and Moon 18.68 at pointer 17.05 → Sun; equidistant pair → earlier; 3° exactly included, 3.0000001 not; 359° and 2° at pointer 0.5; bodies at 1° and 3° with the pointer at 2° (exactly representable, a true tie: the earlier `Body`); empty map; a missing body ignored.
- [ ] `PositionsRow` (body, `ZodiacPosition?`, `BodyMotion?`) and `positionsRows(Map<Body, EphemerisResult>) → List<PositionsRow>` in `Body.values` order, 11 entries, failures with nulls. Tests: success maps through `ZodiacPosition.fromLongitude` and `motionOf` (speed < 0 → retrograde, 0 → direct, node → mean regardless of speed); a failure has no position and no motion; the minute is floored (a longitude just under a whole minute).
- [ ] Commit.

### Task 3: The table widget, desktop and tablet layouts

**Files:** `packages/feature_wheel/lib/src/table/wheel_positions_table.dart`; export in `feature_wheel.dart`; test `packages/feature_wheel/test/table/wheel_positions_table_test.dart`; harness `test/support/table_harness.dart` (modelled on `readout_harness.dart`).

- [ ] Step 1, measure: `kit.css` gives the body glyph 17 in a 22 box with a 10 gap and the sign glyph 15 in a 16 box with an 8 gap; from the desktop screenshot and `wheel.html` settle only the four column flex shares. Record the numbers in the test file header. Any size without a token becomes a named `ZodiannSize` token in `shared_ui`.
- [ ] Red (Run: `PINNED test test/table/wheel_positions_table_test.dart`; expected failure: `WheelPositionsTable` is not defined): 11 rows in `Body` order; each row's strings equal the expected glyph, name, sign glyph and name, `degreeMinute` and motion label from a `FakePort` map (motion from hand-built `EphemerisSuccess` maps); the selected row follows `wheelStateProvider.setPointerLongitude` with hand-built longitudes (pointer on the Sun: Sun selected; Sun + 2.9° with the Moon nearer: Moon selected; Sun + 3.1° with nothing else near: no row); `semantics.selected` on exactly that row; moving the pointer 17.05 → 17.5 with the same selected body causes no rebuild of `WheelPositionsTable` (a counting wrapper above the table plus a `ProviderObserver` on the select) and no `ZodiannTableRow` state rebuild; a selection change does rebuild the rows, and the test says so; a failed body shows "—" and its row still exists, and ten failures still give eleven rows.
- [ ] Implement with `ZodiannTable`: columns Body / Sign / Position / Motion; body glyph in `Theme.of(context).extension<BodyColors>()!.of(body)`, sign glyph in the element colour (`elementColor`), both glyphs `ExcludeSemantics`; the rows keyed by `Body`; density per D5; `Directionality` left alone (the table follows the locale), the position cell `TextDirection.ltr`.
- [ ] Hebrew test: the Body column is at the right edge, the position text still reads left to right.
- [ ] Commit.

### Task 4: The phone layout

**Files:** same widget and test files.

- [ ] Red (Run: the same test file; expected failure: the Motion column still exists at 390): view width 390 (and 699 phone, 700 tablet with four columns, for the edge): the sign cell's semantics contain `Scorpio` and no sign-name `Text` is in the tree; three columns (Body, Sign, Position), no sign names, no Motion header; ℞ after the position for a retrograde body and for the node, none for a direct body; the ℞ node's spoken text is the motion word; Hebrew phone layout; text scale 2.0 at 320 wide, and at 700 wide with the Motion column present, throw no overflow exception and overlap no cell (a long name ends in an ellipsis).
- [ ] Implement: the same widget with the reduced column set and cells; no second widget.
- [ ] Commit.

### Task 5: Fidelity against the design kit

**Files:** `packages/feature_wheel/test/table/wheel_positions_table_fidelity_test.dart`, reference data under `test/fixtures/positions_table/` (generated as the earlier wheel layers' fixtures were).

- [ ] Add `tool/wheel/render_positions_table_references.dart` (as the earlier `render_*_references.dart`) and `test/fixtures/positions_table/` with `README.md` and `manifest.json` (a SHA-256 per kit file used), regenerated with the command the README states. Render the kit's positions table in Chrome at desktop (1440), tablet (1000) and phone (390), EN dark, and extract column left edges, row height, glyph and text positions, the selected bar width and the ℞ position. The test compares the widget's geometry to them in a panel of the reference width. The kit's `.tbl` is auto-layout, so the flex shares approximate it: tolerances are set as in the pointer README (ceiling = worst measured × 1.5, rounded up to 0.05) and recorded with the per-case table.
- [ ] Commit.

### Task 6: Verify, review and record

- [ ] Run, one package at a time: `PINNED test` in `packages/feature_wheel`, then in `packages/shared_ui`; `dart test test/architecture` from the root (it includes `no_text_literals`, the single-provider guard and l10n parity); `dart run melos run lint`; `dart run melos run l10n:check`; `dart format --set-exit-if-changed` on the changed files. Record the exit codes and counts.
- [ ] Independent whole-branch review by a fresh reviewer; fix important findings test first.
- [ ] Records: the task file (status In Progress, criteria ticked as verified, notes), `TASKS.md`, hand-offs, written in the task files and not only in PROGRESS: ZOD-WHL-019 (add `onTap`, the localized `semanticLabel`, focus and keyboard behaviour; D4), ZOD-WHL-025 (mount in a panel with `Clip.antiAlias`, head "Positions" and meta, pass the screen's results map, no `IntrinsicHeight`), ZOD-WHL-013 (the table's semantics), ZOD-WHL-021 (reuse the column and motion strings); `docs/PROGRESS.md` (current task, decisions, verification with commands and head, Git state, next recommendation).
- [ ] Commit, push, open the PR; record its link in a follow-up commit.

## Risks

- **The selected row is invisible in the app** until ZOD-WHL-025 mounts it (D10, D11).
- **Hebrew "no position" and the HE column words** are taken or written without a native review; flag at completion.
- **A table inside a panel with no bounded width** asserts; the hand-off to ZOD-WHL-025 says so.
- **Chrome is needed once** to render the references (Task 5).

## Execution

Sequential, in this session: the tasks share one widget and its test files.

## Plan review

**Round 1** (commit `e6e16b0`): verdict "needs user decision"; no Critical finding.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | The phone layout left the sign unspoken | Applied (D6, Task 4 test) |
| I2 | Important | The "—" placeholder met the `no_text_literals` guard with no named source | Applied (D2, `_noValue`) |
| I3 | Important | Wrong l10n test and guard locations; no commands | Applied (Task 1, Task 6) |
| I4 | Important | No run lines or expected RED and GREEN | Applied (Global Constraints, each task) |
| I5 | Important | "Real ports" claimed with no real-port test | Applied (D11: real-port agreement moves to WHL-025 and the app) |
| I6 | Important | Selection and render-count tests were not concrete | Applied (Task 3) |
| I7 | Important | The fidelity task named no tool, fixture or tolerance | Applied (Task 5) |
| I8 | Important | The 700 px edge differs from the kit and was unsaid | Applied (D5: follows `ZodiannBreakpoint`; accepted) |
| M1–M6 | Minor | Kit font sizes, `BodyColors` instance call, 1100 and 1101 tests, tablet text scale, HE string and key, commit format | All applied |
| N1 | Decision | Who owns the row `onTap` and `semanticLabel` | Settled by the owner: ZOD-WHL-019 (D4); Task 6 writes it into that task file |

**Round 2** (focused, `e6e16b0..0a96f67`): verdict "approve"; no Critical or Important finding; every round 1 finding and the owner decision confirmed applied.

| ID | Severity | Finding | Done |
|---|---|---|---|
| M1 | Minor | The 699 and 700 edge outcomes were not stated in Task 4 | Applied |
| M2 | Minor | The tolerance rounding was "rounded up", the pointer README says "to 0.05" | Applied |

**Open items:** none.
