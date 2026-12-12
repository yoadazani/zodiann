# ZOD-SQR-016 Square Always Left to Right Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Prove, and keep proven, that the square grid draws the same pixels in English and Hebrew while the controls around it mirror (SQ-21, L-4, L-6).

**Architecture:** The behaviour already exists: `SquareCanvas` and `SquareScroller` force left to right (ZOD-SQR-005, 015). This task adds two test files and changes no production code unless a test finds a defect. A defect is fixed test-first in this branch.

**Tech Stack:** Flutter 3.50.0 widget tests, `RenderRepaintBoundary.toImage`, `flutter_riverpod`, `shared_ui` themes and fonts.

**Spec:** `assets/zodiann-specification.md` SQ-21, L-4, L-6; `docs/development/gann-square/ZOD-SQR-016-enforce-ltr-always-rendering-of-the-square.md`; `design-reference/zodiann/MASTER.md` §8.2 "Direction".

## Global Constraints

- "The square is always displayed left to right, even in the Hebrew interface" (SQ-21). Only the square is exempt; surrounding chrome mirrors (L-4).
- Hebrew is driven by `Locale('he')` through `pumpSquare`, as in the app. Do not set the script or a `Directionality` by hand.
- Compare two renders made in the same run. No golden files (the repo has none; CI runs on Ubuntu and Windows).
- The compass labels (ZOD-SQR-017), legend and panel layout (ZOD-SQR-019, 020) are out of scope.
- ZOD-L10-005 owns the cross-screen never-mirrored audit (wheel, square, digit order). `square_ltr_test.dart` is its square half; the wheel and the digit-order check stay there.
- Pinned SDK by path: `"$HOME/fvm/versions/3.50.0/bin/flutter"`, not `fvm.bat`.

## Findings from planning (measured)

A throwaway probe rendered `SquareCanvas` with the Latin theme (LTR) and the Hebrew theme (RTL): **0 differing pixels** in all three modes at 17 × 17 (52 and 58), 9 × 9 (40) and 61 × 61 (30). The plan review repeated it through `Locale('he')` around `SquareScroller`: 1440 wide dark (all three modes, sides 9 and 17), 390 wide dark (dates 17) and 1440 wide light (dates 17): 0 differing pixels.

The match is not automatic: the cells' font family changes to IBM Plex Sans Hebrew in Hebrew. The pixels agree because both Plex families draw the cells' digits and punctuation alike. A font update could break that; Task 1 is the guard.

## Review Focus

- The language is switched while the square is on screen: the cached labels must be rebuilt and match a Hebrew render (Task 1).
- "Show up to today" in Hebrew reveals the same place as in English (Task 1).
- The phone's clipped, scrolling view (Task 1).
- The light theme (Task 1).

## Decisions

- **D1.** The raster is captured from a test-owned `RepaintBoundary` around `SquareScroller`, and only the `SquareBoard` rectangle (relative to the boundary, intersected with it) is compared. A mirror added by the board or the scroller is seen; the swipe hint and the later translated axis letters (ZOD-SQR-017, inside the scroll view) are left out. `SquareCanvas`'s own boundary would miss such a mirror.
- **D2.** The 1440 raster test cannot detect removal of the `Directionality(ltr)` wrappers, because the text painters are already left to right. The existing tests cover those: `square_canvas_test.dart` "it is drawn left to right under a right-to-left ancestor", `square_scroller_test.dart` "phone: hint, and the scroll starts at the left", `square_board_test.dart` "in Hebrew the cell left of the centre is still 2". They stay unchanged.
- **D3.** Mirroring already tested is not duplicated: mode field order, size field order, swipe hint, details rows.

## Decision (product owner, 2026-12-12): criterion 2 stays open

Criterion 2 names "labels, buttons, **panel order**". The controls panel (ZOD-SQR-019) and the screen layout (ZOD-SQR-020) do not exist, so panel order cannot be verified here. Criterion 2 stays unticked and the task In Progress until ZOD-SQR-020 verifies panel order. ZOD-SQR-017 may treat its dependency on this task as met once this task's tests and code review pass.

---

### Task 1: The square renders the same in both languages

**Files:**
- Create: `packages/feature_square/test/layout/square_ltr_test.dart`
- Modify: `packages/feature_square/test/support/square_harness.dart` (`pumpSquare` gains `ThemeMode themeMode = ThemeMode.dark`, passed to `MaterialApp`)

**Interfaces:**
- Consumes: `pumpSquare`, `FakeClock`, `squareOverrides`, `loadCellFonts`; from `feature_square`: `SquareTodayHost`, `SquareScroller`, `SquareScrollerController.reveal(int)`, `SquareBoard`, `SquarePainter.labels`, `SquareGridGeometry`, `anchorAtLocalMidnight`, `squareStateProvider.notifier` (`setMode`, `setSize`, `setAnchor`, `select`).

**Test file helpers:**
- `_pump(tester, locale, {themeMode, width = 1440})`: `pumpSquare` of `SquareTodayHost(child: RepaintBoundary(key: _raster, child: SquareScroller(controller: _controller)))`, inside a vertical `SingleChildScrollView`, view `Size(width, 1400)`, then `pumpAndSettle`. One `FakeClock(DateTime.utc(2026, 11, 9, 12))` and zone offset 120 for the whole test.
- `_show(tester, mode, side, {selected = 139})`: sets mode, size, anchor 15.4.2026 local midnight and selects `selected`, then `pumpAndSettle`. 17 × 17 uses the reference screenshot's values (selected 139, today 209). 9 × 9 has 81 cells, so it passes `selected: 40`.
- `_pixels(tester)`: `toImage` and `toByteData(format: ImageByteFormat.rawRgba)` of `_raster`, inside `tester.runAsync`; disposes the image; returns the `SquareBoard` rectangle (relative to `_raster`) and the rows of its intersection with the boundary, cropped from the image.
- `_expectSame(a, b, reason)`: equal board rectangles, equal lengths, and a count of differing pixels equal to 0 (the failure message shows the count, not the bytes).
- `_expectHebrew(tester, englishFamily)`: `Directionality.of(tester.element(find.byType(SquareScroller)))` is `rtl`, and the first label's `primary.text!.style!.fontFamily` differs from `englishFamily`, which the English run records before its capture.

- [ ] **Step 1: Write the tests**
  - `'SQ-21: the square is the same in English and Hebrew ($mode)'`, one per `SquareMode.values`: for side 9 (`selected: 40`) and 17, pump `en`, show, capture; pump `SizedBox`, pump `he`, show, `_expectHebrew`, capture, `_expectSame`.
  - `'SQ-21: the light theme too'`: dates, side 17, `ThemeMode.light`, same comparison; also `Theme.of(tester.element(find.byType(SquareCanvas))).brightness` is `Brightness.light`.
  - `'SQ-21: the phone\'s clipped view too'`: dates, side 17, width 390, same comparison.
  - `'SQ-21: switching the language on screen draws the Hebrew square'`: pump `en`, show dates 17, capture; pump `he` **without** resetting; `_expectHebrew`; capture equals the English one, and the painter's `labels` is not identical to the English instance (the pixels alone cannot show a stale cache).
  - `'the comparison sees a difference'`: capture, select cell 140, capture again; the two differ.
  - `'SQ-21: a reveal goes to the same place in Hebrew'`: width 390, numbers, side 13, for `en` then `he` (fresh): `_controller.reveal(6)`, `pumpAndSettle`. Each horizontal scroll offset is greater than 0 and less than `maxScrollExtent`, the two offsets are equal (110 expected), and the on-screen centre x of cell 6 (`SquareGridGeometry(side: 13, cellSize: 38).cellRectFor(6)` shifted by the canvas's top left) is equal in `en` and `he`.
- [ ] **Step 2: Run** from the repo root `cd packages/feature_square && "$HOME/fvm/versions/3.50.0/bin/flutter" test test/layout/square_ltr_test.dart`. Expected: PASS (the behaviour exists). A failure is a real defect: stop, find the cause, fix test-first.
- [ ] **Step 3: Prove the tests can fail.** Apply each mutant alone, run, record the failing test names, revert.
  - M1, `lib/src/board/square_board.dart`: wrap the canvas in `Transform.flip(flipX: Localizations.localeOf(context).languageCode == 'he', child: ...)`.
  - M2, `lib/src/canvas/square_canvas.dart`: when `Localizations.localeOf(context).languageCode == 'he'`, set the style's `fontSize` to `(w.labelFontSize ?? theme.extension<ZodiannTextStyles>()!.cell.fontSize!) + 1` (`labelFontSize` is null at desktop width).
  - M3, `lib/src/canvas/square_label_cache.dart`: replace the `other.style.compareTo(style)...` term of `SquareLabelKey ==` with `true`, so a language switch keeps the old cache. Expected: the live-switch test fails (the `recolor` assertion).
  - After each: `git diff --exit-code -- lib` is clean.
- [ ] **Step 4: Commit** `test(ZOD-SQR-016): the square renders the same in English and Hebrew`

### Task 2: The controls around the square mirror

**Files:**
- Create: `packages/feature_square/test/square_mirroring_test.dart`

**Interfaces:**
- Consumes: `pumpSquare` and `squareOverrides`; `SquareAnchorField`, `SquareShowTodayButton(onReveal:)`, `SquareTodaySummary` and `SquareCellDetails` (both under `SquareTodayHost`), `ZodiannTextField`, `ZodiannButton`, `ZodiannTag`.

- [ ] **Step 1: Write the tests**, each pumping `en` then `he` (fresh tree each time):
  - `'L-4: the anchor shortcut is after its field'`: button centre dx > field centre dx in `en`, < in `he`.
  - `'L-4: "Show up to today" starts at the reading edge'`: in a 600 wide `SizedBox`, the button's left equals the box's left in `en`; its right equals the box's right in `he`.
  - `'L-4: the Today tag comes before the cell number'`: anchor 15.4.2026, clock 9.11.2026; tag centre dx < "Cell 209" in `en`, > "תא 209" in `he`.
  - `'L-4: the details tags are at the reading edge'`: select 139; the first `ZodiannTag`'s centre is left of the `SquareCellHead` centre in `en`, right of it in `he`.
- [ ] **Step 2: Run** from the repo root `cd packages/feature_square && "$HOME/fvm/versions/3.50.0/bin/flutter" test test/square_mirroring_test.dart`. Expected: PASS. A failure is a defect: fix test-first.
- [ ] **Step 3: Mutants**, one per test, each applied alone, seen to fail its test, reverted, then `git diff --exit-code -- lib`:
  - `square_show_today_button.dart`: `AlignmentDirectional.centerStart` to `Alignment.centerLeft`.
  - `square_anchor_field.dart`: `textDirection: TextDirection.ltr` on the beside-layout `Row`.
  - `square_today_summary.dart`: `textDirection: TextDirection.ltr` on the `Wrap`.
  - `square_cell_details_parts.dart`: `textDirection: TextDirection.ltr` on the head's tags `Wrap`.
- [ ] **Step 4: Commit** `test(ZOD-SQR-016): the controls around the square mirror in Hebrew`

### Task 3: By-eye check, review, verification, records

- [ ] **Step 1: By-eye (deferred here by ZOD-SQR-005).** A throwaway test writes the Hebrew dates 17 × 17 graphite render (the reference values above) as a PNG to the session scratchpad. Compare with `02-square-of-nine_dates_desktop_he_dark.png`: spiral orientation, fills, marks, borders, text. Delete the throwaway test.
- [ ] **Step 2: Independent review** of the whole branch (`requesting-code-review`); fix important findings.
- [ ] **Step 3: Verify**, each from the repo root, all exit 0:
  - `PATH="$HOME/fvm/versions/3.50.0/bin:$PATH" dart run melos run lint`
  - `"$HOME/fvm/versions/3.50.0/bin/dart" test test/architecture`
  - `cd packages/feature_square && "$HOME/fvm/versions/3.50.0/bin/flutter" test --concurrency=2`
- [ ] **Step 4: Records.**
  - Task file: criterion 1 ticked (host renders; no device); criterion 2 unticked, with a note that the existing controls are verified and panel order waits for ZOD-SQR-020; status In Progress (also in `TASKS.md`).
  - `ZOD-SQR-020` notes: verify panel order mirrors and the square stays left to right once assembled, on a device too, then tick ZOD-SQR-016 criterion 2 and set it Done (task file, `TASKS.md`, PROGRESS). `ZOD-SQR-019` notes: verify the control row's order mirrors in Hebrew. `ZOD-L10-005` notes: the square half of criterion 1 is `packages/feature_square/test/layout/square_ltr_test.dart`; reuse it.
  - `TASKS.md`, `docs/PROGRESS.md` (plan path, verification; correct the Git State lines that still call PRs #123, #124, #125 and #126 open). In PROGRESS Blockers, mark ZOD-SQR-017's start condition "(met)" once the tests and code review have passed.
- [ ] **Step 5: Commit, push, PR** (skill Section 8).

## Plan review

### Round 1 (2026-12-12): needs user decision

| ID | Severity | Finding | Action |
|---|---|---|---|
| C1 | Critical | Cell 139 is not in a 9 × 9 square | Applied: `selected: 40` for side 9 |
| C2 | Critical | `reveal(26)` clamps to offset 0 | Applied: cell 6, with offset and position assertions |
| I1 | Important | Comparing the whole scroller breaks with ZOD-SQR-017; the phone view was untested | Applied: compare the board rectangle; added the 390 test |
| I2 | Important | Overlap with ZOD-L10-005 not stated | Applied |
| I3 | Important | Commands not exact | Applied |
| M1–M4 | Minor | Stale cache, light theme, font family argument, mutant size | Applied |
| M5 | Minor | Only one mirroring test proven able to fail | Applied: one mutant per test |
| M6 | Minor | PR #123 also listed as open | Applied |
| M7 | Minor | Wording of option (a)'s start condition | Applied |
| U1 | User decision | Criterion 2 "panel order" | Decided 2026-12-12: stays open (see "Decision") |

### Round 2 (2026-12-12): needs user decision

No Critical or Important finding. Two Minor wording fixes applied (which combinations the review measured; the crop is clipped to the boundary). Open at the time: U1, decided the same day.
