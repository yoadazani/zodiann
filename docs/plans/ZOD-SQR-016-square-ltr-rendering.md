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
- Pinned SDK by path: `"$HOME/fvm/versions/3.50.0/bin/flutter"`, not `fvm.bat`.

## Findings from planning (measured)

A throwaway probe rendered `SquareCanvas` with the Latin theme (LTR) and the Hebrew theme (RTL): **0 differing pixels** in all three modes at 17 × 17 (52 and 58), 9 × 9 (40) and 61 × 61 (30). The probe set the script by hand and captured the canvas alone; Task 1 repeats it through the locale and around the scroller.

The match is not automatic: the cells' font family changes to IBM Plex Sans Hebrew in Hebrew. The pixels agree because both Plex families draw the cells' digits and punctuation alike. A font update could break that; Task 1 is the guard.

## Review Focus

- The language is switched while the square is on screen: the cached labels must be rebuilt and match a Hebrew render (Task 1).
- "Show up to today" in Hebrew reveals the same place as in English (Task 1).
- The light theme (Task 1).

## Decisions

- **D1.** The raster is captured from a test-owned `RepaintBoundary` around `SquareScroller` at 1440 wide, so a mirror added by the board or the scroller is seen. `SquareCanvas`'s own boundary would miss it.
- **D2.** The raster test cannot detect removal of the `Directionality(ltr)` wrappers, because the text painters are already left to right. The existing tests cover those: `square_canvas_test.dart` "it is drawn left to right under a right-to-left ancestor", `square_scroller_test.dart` "phone: hint, and the scroll starts at the left", `square_board_test.dart` "in Hebrew the cell left of the centre is still 2". They stay unchanged.
- **D3.** Mirroring already tested is not duplicated: mode field order, size field order, swipe hint, details rows.

## Open decision (product owner, before the task is closed)

Criterion 2 names "labels, buttons, **panel order**". The controls panel (ZOD-SQR-019) and the screen layout (ZOD-SQR-020) do not exist, so panel order cannot be verified here.

- **(a), recommended:** leave criterion 2 unticked and the task In Progress until ZOD-SQR-020 verifies panel order; record that ZOD-SQR-017, 019 and 020 may start once this task's tests and code review pass. Precedent: ZOD-CRS-001.
- **(b):** tick criterion 2 for the existing controls only, with the scope written beside it, and set Done (host). Precedent: ZOD-SQR-015.

---

### Task 1: The square renders the same in both languages

**Files:**
- Create: `packages/feature_square/test/layout/square_ltr_test.dart`
- Modify: `packages/feature_square/test/support/square_harness.dart` (`pumpSquare` gains `ThemeMode themeMode = ThemeMode.dark`, passed to `MaterialApp`)

**Interfaces:**
- Consumes: `pumpSquare`, `FakeClock`, `squareOverrides`, `loadCellFonts`; from `feature_square`: `SquareTodayHost`, `SquareScroller`, `SquareScrollerController.reveal(int)`, `SquarePainter.labels`, `anchorAtLocalMidnight`, `squareStateProvider.notifier` (`setMode`, `setSize`, `setAnchor`, `select`).

**Test file helpers:**
- `_pump(tester, locale, {themeMode, width = 1440})`: `pumpSquare` of `SquareTodayHost(child: RepaintBoundary(key: _raster, child: SquareScroller(controller: _controller)))`, inside a vertical `SingleChildScrollView`, view `Size(width, 1400)`, then `pumpAndSettle`. One `FakeClock(DateTime.utc(2026, 11, 9, 12))` and zone offset 120 for the whole test.
- `_show(tester, mode, side)`: sets mode, size, anchor 15.4.2026 local midnight and selects cell 139 (the reference screenshot's values: today is cell 209), then `pumpAndSettle`.
- `Future<Uint8List> _pixels(tester)`: `toImage` and `toByteData(format: ImageByteFormat.rawRgba)` of `_raster`, inside `tester.runAsync`; disposes the image.
- `_expectSame(a, b, reason)`: equal lengths, and a count of differing pixels equal to 0 (the failure message shows the count, not the bytes).
- `_expectHebrew(tester)`: `Directionality.of(tester.element(find.byType(SquareScroller)))` is `rtl`, and the first label's `primary.text!.style!.fontFamily` differs from the English run's.

- [ ] **Step 1: Write the tests**
  - `'SQ-21: the square is the same in English and Hebrew ($mode)'`, one per `SquareMode.values`: for side 9 and 17, pump `en`, show, capture; pump `SizedBox`, pump `he`, show, `_expectHebrew`, capture, `_expectSame`.
  - `'SQ-21: the light theme too'`: dates, side 17, `ThemeMode.light`, same comparison.
  - `'SQ-21: switching the language on screen draws the Hebrew square'`: pump `en`, show dates 17, capture; pump `he` **without** resetting; `_expectHebrew`; capture equals the English one.
  - `'the comparison sees a difference'`: capture, select cell 140, capture again; the two differ.
  - `'SQ-21: a reveal goes to the same place in Hebrew'`: width 390, numbers, side 13, for `en` then `he` (fresh): `_controller.reveal(26)`, `pumpAndSettle`, read the horizontal scroll offset; the two offsets are equal and greater than 0.
- [ ] **Step 2: Run** `cd packages/feature_square && "$HOME/fvm/versions/3.50.0/bin/flutter" test test/layout/square_ltr_test.dart`. Expected: PASS (the behaviour exists). A failure is a real defect: stop, find the cause, fix test-first.
- [ ] **Step 3: Prove the tests can fail.** Apply each mutant alone, run, record the failing test names, revert.
  - M1, `lib/src/board/square_board.dart`: wrap the canvas in `Transform.flip(flipX: Localizations.localeOf(context).languageCode == 'he', child: ...)`.
  - M2, `lib/src/canvas/square_canvas.dart`: add 1 to the cell style's `fontSize` when the locale is Hebrew.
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
- [ ] **Step 2: Run** `"$HOME/fvm/versions/3.50.0/bin/flutter" test test/square_mirroring_test.dart`. Expected: PASS. A failure is a defect: fix test-first.
- [ ] **Step 3: Mutant.** In `square_show_today_button.dart` replace `AlignmentDirectional.centerStart` with `Alignment.centerLeft`; the button test fails; revert; `git diff --exit-code -- lib`.
- [ ] **Step 4: Commit** `test(ZOD-SQR-016): the controls around the square mirror in Hebrew`

### Task 3: By-eye check, review, verification, records

- [ ] **Step 1: By-eye (deferred here by ZOD-SQR-005).** A throwaway test writes the Hebrew dates 17 × 17 graphite render (the reference values above) as a PNG to the session scratchpad. Compare with `02-square-of-nine_dates_desktop_he_dark.png`: spiral orientation, fills, marks, borders, text. Delete the throwaway test.
- [ ] **Step 2: Independent review** of the whole branch (`requesting-code-review`); fix important findings.
- [ ] **Step 3: Verify:** `melos run lint` (with the pinned `bin` on `PATH`), `dart test test/architecture`, `flutter test --concurrency=2` in `feature_square`. All exit 0.
- [ ] **Step 4: Records.**
  - Task file: criterion 1 ticked (host renders; no device); criterion 2 and status as the owner chose.
  - `ZOD-SQR-020` notes: verify panel order mirrors and the square stays left to right once assembled, on a device too. `ZOD-SQR-019` notes: verify the control row's order mirrors in Hebrew.
  - `TASKS.md`, `docs/PROGRESS.md` (plan path, verification; correct the Git State lines that still call PRs #124, #125 and #126 open).
- [ ] **Step 5: Commit, push, PR** (skill Section 8).
