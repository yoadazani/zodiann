# ZOD-SQR-001: Mode Switcher with State Preservation Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task by task, with superpowers:test-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** `feature_square` gets the Square of Nine screen's one state provider (mode, size, selected cell) and the Mode field: a "Mode" label over a `ZodiannSegmentedControl` of Numbers / Dates / Date and time. Switching mode keeps the size and the selected cell; a resize that drops the selected cell out of the square clears the selection instead of failing.

**Architecture:** `feature_square` is an empty stub today. It gets one immutable `SquareState`, one `SquareController` (a Riverpod `Notifier`) behind one `squareStateProvider`, a few pure functions of the state, and one `ConsumerWidget`, `SquareModeField`. It mirrors `feature_wheel` (`WheelState` / `WheelController` / `wheelStateProvider`, and `WheelDragModeBar`). The later tasks of the Square screen (anchor, size, canvas, details) add their fields to this same state class (ARCH-3).

**Tech Stack:** Flutter (SDK pinned in `.fvmrc`), `flutter_riverpod`, `gann_core` (`SquareMode`, `SquareConfig.minSize` / `maxSize`), `shared_ui` (`ZodiannSegmentedControl`, `ZodiannLocalizations`).

**Spec:** `docs/development/gann-square/ZOD-SQR-001-build-the-mode-switcher-with-state-preservation.md`; `assets/zodiann-specification.md` SQ-1 and ARCH-3; `design-reference/zodiann/screens/02-square-of-nine_dates_desktop_en_dark.png` (Mode control); `design-reference/zodiann/_source/square.html` (lines 48 and 103-104) and `kit.css` `.field` (line 223).

## Global Constraints

- **Test command:** call the pinned SDK by path (`.fvm/flutter_sdk/bin/flutter`), never `fvm.bat` (it swallows exit codes). One package at a time, foreground, `--concurrency=2`: `shared_ui`, then `feature_square`. After a cut-off run, run only what is left.
- **One provider (ARCH-3).** `squareStateProvider` is the screen's only state provider. Derived values are pure top-level functions of `SquareState`. No nested `ProviderScope`; the widget uses the app's root scope.
- **State holds the cell number `n`, not a row and column.** `n` keeps its meaning when the size changes; a grid index does not. Cell `n` exists at size `s` when `1 <= n <= s * s`.
- **"Still valid" means only `n <= size²`** (SQ-1: "still in the square"). No date-range logic. A pure mode switch therefore always keeps the selection; the clearing path is reached only by a resize.
- **No new dependency beyond the ones `feature_wheel` already uses** (`flutter_riverpod`, `material_ui`, `gann_core`, `shared_ui`). The root `pubspec.lock` changes only if resolution requires it; commit it if so.
- **Strings:** new ARB keys in `shared_ui` (EN and HE) with descriptions, `gen-l10n` output committed, `l10n:check` and the key-parity test green. Hebrew wording comes from `kit.js` (line 104), not invented.
- Not touched: `design-reference/`, the task's acceptance criteria, `apps/astro_mobile` (the `/square` route stays a `ScreenStub`).

## Decisions

- **D1. Own state class, not `SquareConfig`.** `SquareConfig` is the saved record (id, name, timestamps; the anchor must be null in numbers mode and present in a date mode), which fights a live mode switch. `SquareState` is the live screen state. Converting between them belongs to ZOD-DAT-005 (open a saved square) and the save task.
- **D2. State fields now: `mode`, `size`, `selectedCell` (`int?`).** The anchor (ZOD-SQR-002) and step hours join this same class later. Mode-specific controls (the anchor field, "Show up to today") read `mode` in their own tasks; this task adds no visibility helpers.
- **D3. `setSize` clears the selection when `selectedCell > size²` and never restores it.** Growing the square again does not bring the old selection back (a later selection is the user's). Stated in the doc comment and tested.
- **D4. `setSize` lives here although the size control is ZOD-SQR-003.** Criterion 2 (larger to smaller and back does not crash) is a state rule, tested at the notifier level. `setSize` validates like `SquareConfig`: odd, within `SquareConfig.minSize`..`maxSize`; otherwise `ArgumentError`. The SQR-003 control only ever passes valid sizes.
- **D5. `select(int?)` is a minimal setter** so tests and ZOD-SQR-010 (tap to select) can set the selection; it rejects `n < 1` or `n > size²` with `ArgumentError`. The tap UI is SQR-010.
- **D6. Initial state.** `SquareState` defaults to Dates mode, 17 x 17, nothing selected (`defaultSquareMode`, `defaultSquareSize`). No source states a factory default: the task file and the spec leave it open and ZOD-SET-004 later seeds a fresh screen from the user's saved defaults. The values match the reference screenshot. See open item O1.
- **D7. Criterion wording.** The task's first criterion cites "T-UI-3 (mode-switch portion)". The spec's T-UI-3 is about entering an anchor and a cell count; the mode-switch behaviour is SQ-1. The tests below prove SQ-1 and the task's own criterion text. The task file's criterion is not edited.
- **D8. Phone layout.** The kit's phone rule (`.controls .seg`: full width, segments `flex: 1`, `padding-inline: 4px`) is `expand` null (automatic, true on a phone) plus `tightSegments` on a phone, as `WheelStepControl` does (`ZodiannLayout.of(context) == ZodiannLayout.phone`). The row's own wrapping is ZOD-SQR-019.
- **D9. Verification scope.** Host only: nothing mounts the field yet (ZOD-SQR-020 mounts the screen), so there is no device check. Fidelity is by structure (label above control, 6 px gap, 12 px `text-2` medium label, 40 px track in a 44 px box) plus a by-eye comparison of a render with the screenshot.
- **D10. Subagents.** Sequential, native (`executing-plans`). The three tasks share one new package and depend on each other.

## Files

| File | Change |
|---|---|
| `packages/feature_square/pubspec.yaml` | add `flutter_riverpod`, `gann_core`, `material_ui`, `shared_ui` |
| `packages/feature_square/lib/src/state/square_state.dart` | new: `SquareState`, `SquareController`, `squareStateProvider`, `defaultSquareMode`, `defaultSquareSize`, pure `squareCellCount`, `squareSelectionIsValid` |
| `packages/feature_square/lib/src/controls/square_mode_field.dart` | new: `SquareModeField` |
| `packages/feature_square/lib/feature_square.dart` | export both |
| `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` + generated `zodiann_localizations*.dart` | keys `squareModeLabel`, `squareModeNumbers`, `squareModeDates`, `squareModeDateTime` |
| `packages/feature_square/test/...` | new tests (below) |
| `docs/development/gann-square/ZOD-SQR-002-...md` | Notes: hand-off (the anchor joins `SquareState`; a mode switch must keep it) |
| `docs/development/gann-square/ZOD-SQR-001-...md`, `docs/development/TASKS.md`, `docs/PROGRESS.md` | status and records, after verification only |

## Task 1: State and controller (TDD)

**Files:** `lib/src/state/square_state.dart`, `lib/feature_square.dart`, `pubspec.yaml`; `test/state/square_state_test.dart`.

- [ ] **Step 1: pubspec.** Add the four dependencies; run `pub get` through the pinned SDK; confirm the root `pubspec.lock` diff, if any, is only this package's resolution.
- [ ] **Step 2: failing tests (RED).** Run them and confirm they fail because `SquareState` does not exist.
  - Defaults: `SquareState()` is Dates, 17, no selection.
  - `SquareState` rejects an even size, a size below 3 or above 61, and a selected cell below 1 or above `size²` (assert-level in debug, as the wheel does; the controller is the release guard).
  - Value equality and `hashCode`; `copyWith` (with an explicit way to clear `selectedCell`, e.g. a `clearSelection` flag).
  - `setMode`: for each of the six ordered pairs of modes, with size 21 and cell 300, size and `selectedCell` are unchanged; setting the same mode is a no-op (no notification).
  - `setSize`: shrinking 21 to 9 with cell 300 clears the selection and keeps the mode; growing back to 21 leaves it cleared (D3); a selection still inside (cell 50, 21 to 9) is kept; boundary: cell 81 survives size 9, cell 82 does not.
  - `setSize` with an even size, 1, 63 or 65 throws `ArgumentError` and leaves the state unchanged.
  - `select`: sets and clears (`null`); out-of-range throws and leaves the state unchanged.
  - Pure functions: `squareCellCount(17) == 289`; `squareSelectionIsValid` at the boundaries (null is valid).
- [ ] **Step 3: implement (GREEN).** `SquareState` is `@immutable` with `copyWith`, `==`, `hashCode`, `toString`. `SquareController extends Notifier<SquareState>`: `build()` returns `SquareState()`; `setMode`, `setSize`, `select`. `squareStateProvider = NotifierProvider<SquareController, SquareState>(SquareController.new)` (not auto-dispose, as the wheel's). Export from `feature_square.dart`.
- [ ] **Step 4: ARCH-3 test (RED then GREEN where applicable)** in `test/state/square_arch3_test.dart`, patterned on the wheel's (`wheel_drawing_test.dart`): pump `SquareModeField` under a `ProviderScope` with a counting `ProviderObserver`; only `squareStateProvider` is added; `find.byType(ProviderScope)` is one. Plus: the derived functions are pure (same state in, same value out, no provider read: they take a `SquareState`, not a `Ref`). This test is written after Task 2's widget exists; the plan keeps it here so it is not forgotten.
- [ ] **Step 5: run** `feature_square` tests; analyze and format clean.
- [ ] **Step 6: commit** `feat(ZOD-SQR-001): add the square screen's state and controller`.

## Task 2: Strings (EN and HE)

**Files:** `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb`, generated files.

- [ ] **Step 1: failing check (RED).** A `feature_square` widget test that reads `l.squareModeLabel` does not compile; the key-parity test is the guard for the two ARBs.
- [ ] **Step 2: add keys.** `squareModeLabel` "Mode" / "מצב"; `squareModeNumbers` "Numbers" / "מספרים"; `squareModeDates` "Dates" / "תאריכים"; `squareModeDateTime` "Date and time" / "תאריך ושעה". Each EN entry gets a `description` citing `kit.js` (`mode`, `numbers`, `dates`, `datetime`) and ZOD-SQR-001.
- [ ] **Step 3: regenerate** (`gen-l10n` in `packages/shared_ui` through the pinned SDK) and run `l10n:check` plus `shared_ui`'s localization and parity tests. (GREEN.)
- [ ] **Step 4: commit** `feat(ZOD-SQR-001): add the mode field strings`.

## Task 3: `SquareModeField` (TDD)

**Files:** `lib/src/controls/square_mode_field.dart`, `lib/feature_square.dart`; `test/controls/square_mode_field_test.dart`.

- [ ] **Step 1: failing widget tests (RED).** Confirm the failure is "class not found".
  - Shows the label and three segments in the order Numbers, Dates, Date and time, with the state's mode selected (EN), and the HE strings under a Hebrew locale and RTL.
  - Tapping another segment changes `squareStateProvider`'s mode; tapping the selected one does nothing.
  - **Preservation through the UI:** set size 21 and cell 300, tap each of the other segments in turn; size and cell are unchanged on the state.
  - **Out of range:** set size 21 and cell 300, `setSize(9)`, then `setSize(21)`: no exception, selection `null`, field still works.
  - The field rebuilds only for the mode (`select`): changing size or selection does not rebuild it (a build counter, as the wheel's tests do).
  - Semantics: the group's semantic label is the field's label; the segments are reachable as tabs.
  - Phone layout (width 390): the control fills the field's width and `tightSegments` is on; at 1280 it is content-wide.
  - Fidelity by structure: the label sits above the control with a 6 px gap and is 12 px medium `text-2`; the drawn track is 40 high.
- [ ] **Step 2: implement (GREEN).** `SquareModeField extends ConsumerWidget`: a `Column` (cross-axis start, gap 6) of the label `Text` and `ZodiannSegmentedControl<SquareMode>` with `segments`, `value: ref.watch(squareStateProvider.select((s) => s.mode))`, `onChanged: ref.read(squareStateProvider.notifier).setMode`, `semanticLabel: l.squareModeLabel`, `tightSegments` per D8. No icons (the screenshot shows none).
- [ ] **Step 3: by-eye check.** Render the field at the screenshot's scale (dark, EN) beside the crop of `02-square-of-nine_dates_desktop_en_dark.png` and compare; do the same for HE dark (`02-square-of-nine_dates_desktop_he_dark.png`). Record what was compared, not a pixel claim.
- [ ] **Step 4: run** `feature_square`, then `shared_ui` suites one at a time; `flutter analyze` and `dart format` clean for both packages.
- [ ] **Step 5: commit** `feat(ZOD-SQR-001): add the mode field`.

## Review Focus

- The clearing rule: `setSize` clears only when the selected cell is beyond `size²`, and never restores.
- ARCH-3 held by a test that fails if a second provider or a nested scope appears.
- Nothing mode-specific leaked in (no anchor, no size control, no canvas, no route change).
- Strings: EN and HE parity, descriptions present, generated output committed and in sync.

## Acceptance mapping

| Criterion | Proved by |
|---|---|
| Mode switch preserves size and selected cell when still valid (SQ-1; the task cites T-UI-3, see D7) | Task 1 `setMode` tests (six pairs); Task 3 tap test through the UI |
| Larger to smaller and back, previous selection out of range, no crash | Task 1 `setSize` tests; Task 3 out-of-range widget test |
| ARCH-3: one Riverpod provider, derived values pure, no nested `ProviderScope`, verified by a test | Task 1 Step 4 |

## Documentation after verification

Task file status; `TASKS.md` row; `PROGRESS.md` (Completed Tasks row, Current Task, Next Recommended Task, Git State, Verification with the commands, counts and head commit). A hand-off line in the ZOD-SQR-002 Notes (D2). No approval history in either document.

## Plan review

Pending (round 1 not yet run).

## Risks

- **`feature_square` has no `test/` directory yet.** CI selects packages by `--dir-exists=test`, so adding tests also adds the package to the Flutter test step; confirm the step picks it up and that nothing else in CI or `test/architecture` lists packages explicitly.
- **Hebrew strings** are copied from the kit; if the product owner wants other wording, only the ARB changes.
- **RTL segment order.** The control mirrors in RTL by design. The Square canvas is LTR-always (ZOD-SQR-016), but the Mode field is a normal control and follows the text direction; the test asserts the Hebrew order as the control draws it.

## Open items

- **O1 (needs owner confirmation).** The factory default mode and size (D6: Dates, 17 x 17). Tell me if you want different values.
