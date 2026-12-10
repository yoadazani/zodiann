# ZOD-SQR-003: Square-Size Selector (presets + custom) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task by task, with superpowers:test-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** `feature_square` gets the Size control: a 9×9 / 13×13 / 17×17 / 21×21 / Custom segmented control, a "Cells" field that is editable only in Custom, and the "289 cells, 17 × 17" summary text. A custom count is rounded up to the next odd-sided full square (3 to 61).

**Architecture:** The size stays `SquareState.size` (the side). A new `SquareState.customSize` flag records that the user chose Custom (ARCH-3, one provider). Rounding, parsing and "is it custom" are pure functions in `square_derived.dart`. `SquareSizeField` (Size segmented control + Cells field) follows `SquareAnchorField`'s pattern: typed text is checked on Enter or blur, never per keystroke. `SquareCellsSummary` is the standalone text line; ZOD-SQR-019 places it under the rule.

**Tech Stack:** Flutter (SDK pinned in `.fvmrc`), `flutter_riverpod`, `gann_core` (`SquareConfig.minSize/maxSize`), `shared_ui` (`ZodiannSegmentedControl`, `ZodiannTextField`, `ZodiannLocalizations`).

**Spec:** `docs/development/gann-square/ZOD-SQR-003-build-the-square-size-selector-presets-custom.md`; `assets/zodiann-specification.md` SQ-10, NFR-R2; `design-reference/zodiann/screens/02-square-of-nine_dates_desktop_en_dark.png` (Size, Cells, the "289 cells, 17 × 17" line), `design-reference/zodiann/_source/square.html` (`.custom-in` 92 px, line 112) and `kit.js` (`size`, `custom`, `cells`, `cellsLine`, EN and HE).

## Global Constraints

- **Commands:** call the pinned SDK by path, never `fvm.bat`. `F` = `.fvm/flutter_sdk/bin/flutter`, `D` = `.fvm/flutter_sdk/bin/dart`. One package at a time, foreground, `--concurrency=2`. After a cut-off run, run only what is left. Root architecture tests run with plain `D test` (never `flutter test`).
- **No numeric literals in `feature_square/lib` layout code** (`test/architecture/no_magic_dimensions_test.dart`): use tokens (`ZodiannSpace.*`, `ZodiannSize.*`); a width with no token is a named, justified constant (as `square_anchor_field.dart` does). Read `test/architecture/dimension_literals.dart` before adding one.
- **ARCH-3:** `squareStateProvider` stays the only screen-state provider; no new provider. New pure code imports neither riverpod nor widgets (`test/architecture/square_single_provider_test.dart`).
- **No `astro_core` import** in `feature_square`.
- **Pre-commit gates (the last step of each code task):** `D test test/architecture` (root), `D run melos run lint` (analyze with fatal infos, format, `l10n:check`), then the package's `F test`.
- **Strings:** new ARB keys in `shared_ui` (EN and HE) with descriptions, `gen-l10n` output committed, key parity green. Wording from `kit.js`; error text is not in the kit and is written here (D7).
- **Public repo:** no device ids in any file (`-d <device id>`).
- Not touched: `design-reference/`, the acceptance criteria, `apps/astro_mobile`, `feature_wheel`, `gann_core`.

## Decisions

- **D1. Where "Custom is selected" lives.** `SquareState.customSize` (bool, default false). The kit derives custom as "side is not a preset"; that snaps back to 17×17 when Custom is chosen at 17, and jumps to 9×9 when 81 is typed in Custom. The shown segment is `customSize || size not in {9, 13, 17, 21}`, a pure `squareSizeIsCustom({required int size, required bool customSize})` in `square_derived.dart` (plain values, so the file imports nothing). Only the side is persisted by `SquareConfig` (DATA-1), so a loaded size that is not a preset reads as Custom without the flag; ZOD-DAT-005 and ZOD-SET-004 need no change. A mode switch keeps the flag (it is size state, SQ-1). `setSize` (SQR-001) does not touch the flag.
- **D2. Controller.** `SquareController.selectPresetSize(int side)` (side must be one of `squareSizePresets`, else `ArgumentError`): `customSize = false`, then the `setSize` rules. **Each method validates first (the range check, and `squareSideForCells` for `setCustomCells`, so a bad value throws before anything changes), then writes the flag first, with `state = state.copyWith(customSize: ...)`, and only then calls `setSize`**, because `setSize` returns early when the side is unchanged and would otherwise skip the flag. `selectCustomSize()`: `customSize = true`, size unchanged. `setCustomCells(int cells)`: `customSize = true`, `setSize(squareSideForCells(cells))`; throws `ArgumentError` outside 9 to 3,721. A selected cell beyond a smaller square is cleared by `setSize`, unchanged.
- **D3. Rounding and parsing (pure).** `squareSideForCells(int cells)`: the smallest odd side whose square holds `cells`, integer arithmetic only (no `sqrt`); throws `ArgumentError` outside 9 to 3,721 (callers validate first). `parseSquareCells(String)` returns `SquareCellsParsed(cells)` or `SquareCellsInvalid`. The widget uses **no input formatter**, so the parser and its message are the only gate. Accepted: ASCII digits only after `trim()`, value 9 to 3,721. Rejected: empty, a sign, a decimal point, grouping, letters, below 9, above 3,721, and digit strings too long for an `int` (`int.tryParse` null). Constants `minCustomCells = 9`, `maxCustomCells = 3721`; a test ties the maximum to `SquareConfig.maxSize` squared and the minimum to `minSize` squared.
- **D4. When a typed value is applied.** On Enter or when the field loses focus, never per keystroke (typing "290" one key at a time must not call `setSize(3)` and wipe the selection). A touch tap outside the control unfocuses it (`TapRegion`, as `SquareAnchorField`).
- **D5. Above 3,721 (and every invalid entry): rejected, not clamped.** The typed text stays, the last valid size stays, and the message shows under the field (NFR-R2, "rejected with a clear message"; same pattern as SQR-002). The state can never exceed 61×61. This is a choice between two readings of the criterion ("clamped/rejected"); it is listed as an open item for the owner.
- **D6. What the field shows.** The current cell count as plain digits (`289`), no grouping, so the parser accepts what it shows. After a valid commit it shows the rounded count (290 becomes 361). Disabled (a preset is selected): the same count, greyed (`ZodiannTextField(enabled: false)`). A change made elsewhere updates the text unless the user is mid-edit. Choosing a preset discards typed text and any error. If the field holds valid typed text that was not yet applied, the tap first blurs the field, so the blur commit may apply it, and the preset's own change then wins (final: the preset's size, flag off, field showing its count, no error). **Guard against a late blur:** a field that becomes disabled while focused unfocuses itself inside `didUpdateWidget`, which can fire the blur commit after the preset has applied. So (a) `_commit` returns at once when the Custom segment is not selected, and (b) the preset handler first sets the controller text to the new canonical count and clears the error, then calls `selectPresetSize`; a later blur finds text equal to the canonical one and does nothing. No provider or `setState` write happens inside a build. A rejected entry keeps its error through a blur until the next valid commit, a preset, or text equal to the canonical count. Choosing Custom enables the field and keeps its value; it does not take focus. The kit prints `fmtInt` in the field (`3,721`); here the field shows `3721` (so the parser accepts what the field shows); the summary line keeps the grouping.
- **D7. Strings (new ARB keys, EN and HE).** `squareSizeLabel` "Size" / "גודל", `squareSizeCustom` "Custom" / "מותאם", `squareCellsLabel` "Cells" / "תאים", `squareCellsSummary(count, side)` "{count} cells, {side} × {side}" / "{count} תאים, {side} × {side}" (`count` int with `format: decimalPattern`, `side` int), `squareCellsError(min, max, side)` "Enter a whole number of cells from {min} to {max} (the largest square is {side} × {side})." and a Hebrew equivalent, numbers formatted with `decimalPattern`. Preset labels "9×9" etc. are numerals, not ARB keys, and left to right in Hebrew (`Directionality` ltr around each label as needed).
- **D8. The summary line.** `SquareCellsSummary` shows the one string, `ltr` numerals inside Hebrew text kept in order, 14 sp `text-2` with the count in medium `text` (kit `.cells-line` and `.cells-line b`: `fs-sm`, `text-2`, `b` weight 500). The rule above it, the Today tag and "Cell N" belong to ZOD-SQR-019; add a note to that task file.
- **D9. Layout** (kit `.controls`): a visible "Size" label (`Text` in `ZodiannTextStyles.label`, colour `ZodiannSurfaces.text2`, as `SquareModeField` does) over the segmented control, in a `Column(crossAxisAlignment: start, spacing: ZodiannSize.fieldGap)`; the row aligns the two columns at their top edges, since `ZodiannTextField` draws its own label; "Cells" label over a `ZodiannTextField` of the kit's 92 px (`.custom-in`) as a named constant, or a token if the scanner demands one; `ZodiannSize.fieldGap` between label and control. The two are separate fields in a row owned by ZOD-SQR-019 (`SquareSizeField` is a `Row` of them with `ZodiannSpace` gaps so it is usable alone); how the row wraps on a phone is SQR-019.
- **D10. Verification scope.** Host only: nothing mounts the field until ZOD-SQR-020. Fidelity by structure plus a by-eye render (EN, HE, graphite) against the screenshot.
- **D11. Subagents.** Sequential, native (`executing-plans`): each task builds on the last and they share one state class.

## Files

| File | Change |
|---|---|
| `packages/feature_square/lib/src/state/square_derived.dart` | add `squareSizePresets`, `minCustomCells`, `maxCustomCells`, `squareSideForCells`, `parseSquareCells` (+ result types), `squareSizeIsCustom` (pure, no imports) |
| `packages/feature_square/lib/src/state/square_state.dart` | add `customSize` (constructor, `copyWith`, `==`, `hashCode`, `toString`); controller `selectPresetSize`, `selectCustomSize`, `setCustomCells` |
| `packages/feature_square/lib/src/controls/square_size_field.dart` | new: `SquareSizeField` |
| `packages/feature_square/lib/src/controls/square_cells_summary.dart` | new: `SquareCellsSummary` |
| `packages/feature_square/lib/feature_square.dart` | export the two widgets |
| `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` + generated | the keys of D7 |
| `packages/feature_square/test/state/square_derived_test.dart` (new or extended), `test/state/square_state_test.dart` (extended; every `SquareState(` call site compiles), `test/square_size_field_test.dart`, `test/square_cells_summary_test.dart` | tests |
| `docs/development/gann-square/ZOD-SQR-003-...md`, `ZOD-SQR-019-...md` Notes, `docs/development/TASKS.md`, `docs/PROGRESS.md` | status and records, after verification only |

## Review Focus

1. Typing "290" one key at a time with a high cell selected: the selection survives until Enter or blur, then goes only if the new square is smaller.
2. A preset's count typed in Custom (81, 169): the Custom segment stays selected; the size becomes 9 or 13.
3. Invalid input: empty, `-5`, `12.5`, `1,089`, `abc`, `8`, `3722`, a 30-digit string: no crash, a message, the last valid size kept.
4. A mode switch keeps the size, the Custom choice and the typed-then-applied count.
5. Phone width and text scale 2.0: the segmented control and the field do not overflow (row wrapping itself is SQR-019, so this checks the widgets alone at 320 dp).

---

### Task 1: Pure size helpers

**Files:** modify `lib/src/state/square_derived.dart`; test `test/state/square_derived_test.dart`.

**Interfaces:**
- Produces: `const List<int> squareSizePresets = [9, 13, 17, 21]`; `const int minCustomCells = 9`; `const int maxCustomCells = 3721`; `int squareSideForCells(int cells)`; `sealed class SquareCellsParse` with `SquareCellsParsed(int cells)` and `SquareCellsInvalid()`; `SquareCellsParse parseSquareCells(String text)`; `bool squareSizeIsCustom({required int size, required bool customSize})`.

- [ ] **Step 1: Write failing tests** (names and assertions): `squareSideForCells` 9→3, 10→5, 25→5, 26→7, 81→9, 289→17, 290→19, 3721→61; every cell count 9 to 3,721 gives an odd side `s` with `s*s >= n` and `(s-2)*(s-2) < n` (loop); `parseSquareCells` accepts `'290'`, `' 290 '`, `'0290'`, `'9'`, `'3721'` and rejects `''`, `'8'`, `'3722'`, `'-5'`, `'12.5'`, `'1,089'`, `'abc'`, `'٢٩٠'`, `'9' * 30`; `squareSideForCells(8)` and `(3722)` throw `ArgumentError`; the two constants equal `SquareConfig.minSize` squared and `maxSize` squared; `squareSizeIsCustom` true for `(17, true)` and `(19, false)`, false for `(17, false)`.
- [ ] **Step 2: Run**, from `packages/feature_square`, `../../.fvm/flutter_sdk/bin/flutter test --concurrency=2 test/state/square_derived_test.dart`. Expected: FAIL with compile errors (undefined names), not assertion failures.
- [ ] **Step 3: Implement** the signatures above in `square_derived.dart`. Side from cells: start at 3, step by 2 until `s*s >= cells`. Parse: `RegExp(r'^[0-9]+$')` on the trimmed text, then `int.tryParse`, then the range check.
- [ ] **Step 4: Run** the same test; expect PASS. Run `D test test/architecture` (purity guard).
- [ ] **Step 5: Commit** `feat(ZOD-SQR-003): add the size rounding and parsing helpers`.

### Task 2: State and controller

**Files:** modify `lib/src/state/square_state.dart`; test `test/state/square_state_test.dart`.

**Interfaces:**
- Consumes: Task 1's helpers.
- Produces: `SquareState.customSize` (bool, default false; in `copyWith({bool? customSize})`, `==`, `hashCode`, `toString`); `void selectPresetSize(int side)`, `void selectCustomSize()`, `void setCustomCells(int cells)` on `SquareController`.

- [ ] **Step 1: Write failing tests:** `selectCustomSize` at 17 sets `customSize` true and keeps `size` 17; `selectPresetSize(13)` after it gives size 13, `customSize` false; `selectPresetSize(15)` throws `ArgumentError`; `setCustomCells(290)` gives size 19 and `customSize` true; `setCustomCells(81)` gives size 9 and `customSize` stays true; `setCustomCells(8)` and `(3722)` throw `ArgumentError` and leave the state unchanged; the early-return cases (the flag must still be written): `selectCustomSize()` then `selectPresetSize(17)` at size 17 gives `customSize` false; `setCustomCells(289)` from the default state (size 17, flag false) gives `customSize` true and size 17; `selectPresetSize` to the same size keeps a selected cell, to a smaller one clears a cell that no longer fits; a selected cell 300 survives `setCustomCells(290)` (361 cells) and is cleared by `setCustomCells(81)`; `setMode` keeps `customSize`; `SquareState` equality and `copyWith` include the flag.
- [ ] **Step 2: Run**, from `packages/feature_square`, `../../.fvm/flutter_sdk/bin/flutter test --concurrency=2 test/state/square_state_test.dart`. Expected: FAIL with compile errors (undefined members).
- [ ] **Step 3: Implement** the flag and the three methods; they write through the existing `copyWith` and reuse `setSize`'s clearing rule (no second copy of it).
- [ ] **Step 4: Run** the test file; expect PASS. Then the pre-commit gates (root `D test test/architecture`, `D run melos run lint`).
- [ ] **Step 5: Commit** `feat(ZOD-SQR-003): add the custom-size choice to the Square state`.

### Task 3: Strings

**Files:** modify `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb`; regenerate; new copy test `packages/shared_ui/test/l10n/square_size_copy_test.dart` (shape of `test/l10n/screen_copy_test.dart`; the existing Square strings have no copy test) plus the l10n parity check.

**Interfaces:** Produces the D7 getters and methods on `ZodiannLocalizations`.

- [ ] **Step 1: Write a failing copy test** pinning the exact EN and HE strings, including `squareCellsSummary(289, 17)` → `289 cells, 17 × 17` and `squareCellsSummary(3721, 61)` → `3,721 cells, 61 × 61`.
- [ ] **Step 2: Run it** from `packages/shared_ui` (`../../.fvm/flutter_sdk/bin/flutter test --concurrency=2 test/l10n/square_size_copy_test.dart`); expect FAIL with compile errors (no such members).
- [ ] **Step 3: Add the keys** with descriptions, in both ARBs, then run the generator the way the repository does (see `D run melos run l10n:check`). Do not change line endings of existing lines (the SQR-013 lesson).
- [ ] **Step 4: Run** the test and `D run melos run l10n:check`; expect PASS.
- [ ] **Step 5: Commit** `feat(ZOD-SQR-003): add the size selector strings`.

### Task 4: Widgets

**Files:** create `lib/src/controls/square_size_field.dart`, `lib/src/controls/square_cells_summary.dart`; modify `lib/feature_square.dart`; test `test/square_size_field_test.dart`, `test/square_cells_summary_test.dart`.

**Interfaces:**
- Consumes: Tasks 1 to 3.
- Produces: `class SquareSizeField extends ConsumerStatefulWidget` and `class SquareCellsSummary extends ConsumerWidget`, both `const` with `super.key`.

- [ ] **Step 1: Write failing widget tests** (harness `pumpSquare`):
  - Tapping 13×13 sets size 13; the Cells field is disabled and shows `169`; tapping Custom enables it and keeps `169`.
  - Custom, enter `290`, press Enter: size 19, the field shows `361`, `SquareCellsSummary` reads `361 cells, 19 × 19`.
  - Enter `3722`: the message from `squareCellsError` shows, size unchanged, typed text kept; correcting to `3721` clears the message and gives 61×61.
  - Review Focus 1: select cell 300, type `2`, `9`, `0` one key at a time (`enterText` per prefix): the selection and size are unchanged until Enter.
  - Blur applies a valid value (focus another widget); a touch tap outside does too.
  - Invalid input through `enterText` plus Enter (no formatter filters it): `-5`, `12.5`, `1,089`, `abc`, `''`, `8`, `3722` and a 30-digit string each show the message and leave the size; after a rejected entry, a blur keeps the error until a valid commit, a preset or the canonical text.
  - Order with presets: Custom, type `290` without Enter, tap 13×13 while the field still holds focus (no prior `unfocus`): no exception, size 13, `customSize` false, field `169`, no error.
  - A loaded size: seed size 19 with the flag false: the Custom segment is selected and the field is enabled, showing `361`; choosing a preset from there disables it.
  - The visible "Size" and "Cells" texts exist and the control's `semanticLabel` is "Size".
  - Review Focus 2 to 4: 81 stays on Custom with size 9; each invalid string leaves the size; a mode switch keeps the size and the flag.
  - Choosing a preset after an invalid entry clears the message; an external `setSize` while not editing updates the text.
  - Hebrew: the segment labels read `9×9` left to right, the summary shows `289 תאים, 17 × 17`, the Cells field is `ltr`.
    - 320 dp wide at text scale 2.0: no overflow exception, and the control and the field are fully on screen (if five segments are cramped, `tightSegments: true` is the lever).
- [ ] **Step 2: Run** the two test files from `packages/feature_square`; expect FAIL with compile errors (undefined widgets).
- [ ] **Step 3: Implement** `SquareSizeField` on the `SquareAnchorField` pattern (controller, focus node, `_canonical`, `_commit` on submit or blur, `TapRegion`, `ref.listenManual` on `size` and `customSize`), a private enum for the five segments, and `ZodiannTextField(label: <Cells>, controller:, focusNode:, keyboardType: TextInputType.number, textInputAction: TextInputAction.done, onSubmitted: (_) => _commit(), errorText: <message or null>, enabled: custom, ltr: true, inputWidth: <D9 constant>)` with no `inputFormatters`. `SquareCellsSummary` watches `size` only.
- [ ] **Step 4: Run** the two test files; expect PASS. Run the pre-commit gates.
- [ ] **Step 5: By-eye render** (EN, HE, graphite) of the field and the line against the screenshot, as SQR-001 and SQR-002 did; record what was compared.
- [ ] **Step 6: Commit** `feat(ZOD-SQR-003): add the size selector and the cells summary`.

### Task 5: Verify and document

- [ ] **Step 1: Run every gate:** root `D test test/architecture`; `D run melos run lint`; `F test` in `packages/feature_square`, `packages/shared_ui` and `apps/astro_mobile` (one at a time). Record counts and exit codes.
- [ ] **Step 2: Independent whole-branch review** by a fresh reviewer (`requesting-code-review`); fix Important findings test-first.
- [ ] **Step 3: Update docs after verification only:** tick the three criteria in the task file (host evidence), status in `TASKS.md`, `PROGRESS.md` (Current Task, Next Recommended, Verification with commands and the head commit, Git State), a note in the ZOD-SQR-019 file that the cells line is `SquareCellsSummary`.
- [ ] **Step 4: Commit, push, open the PR** per the workflow (never to `main`, never force); record the PR link in a follow-up commit.

## Open items for the owner

1. **Above 3,721: reject (recommended) or clamp to 61×61?** D5 rejects, keeps the last valid size and shows a message.
2. The Cells field shows plain digits (`3721`), the kit prints `3,721` (D6); the summary line keeps the grouping.

## Plan review

### Round 1 (plan-reviewer, comprehensive)

Verdict: approve after corrections. No Critical findings.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | `digitsOnly` formatter turns `12.5` into 125 and `1,089` into 1089, so the parser's rejections were unreachable and Review Focus 3 could not hold | Applied: no input formatter; the parser and message are the only gate (D3, Task 4 Step 3); widget tests feed the invalid strings through `enterText` plus Enter |
| I2 | Important | `setSize` returns early on an unchanged side, so the flag could be skipped | Applied: D2 writes the flag first, then calls `setSize`; four tests added to Task 2 |
| I3 | Important | A loaded non-preset size reading as Custom had no widget test | Applied: Task 4 test seeds size 19 with the flag off |
| I4 | Important | The visible "Size" label, its style and the row alignment were not specified | Applied: D9 and a Task 4 test |
| I5 | Important | Blur-then-preset order untested; D6 overstated "discards typed text" | Applied: D6 reworded, Task 4 test added |
| M1, M2, M3 | Minor | Dangling wording in D1 and D6; Step 3 missing `onSubmitted`, `errorText`, `textInputAction` | Applied |
| M4 | Minor | `squareSideForCells` range behaviour and test | Applied |
| M5 | Minor | Run lines resolved from the wrong directory; RED reason | Applied |
| M6 | Minor | No existing Square copy test | Applied: new `test/l10n/square_size_copy_test.dart` |
| M7, M8 | Minor | 320 dp assertions; error persistence after a rejected entry and blur | Applied (D6, Task 4 tests) |

### Round 2 (plan-reviewer, focused on the revision)

Verdict: approve after corrections. No Critical findings; I1 to I5 and M1 to M8 confirmed resolved.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I6 | Important | A field that is disabled while focused unfocuses itself in `didUpdateWidget`, so the blur commit could run after the preset and flip the size and flag back (and write state during build) | Applied: D6 guard (`_commit` returns when Custom is not selected; the preset handler sets the canonical text first); Task 4 order test strengthened |
| M9 | Minor | Validation must precede the flag write so a rejected count leaves the state unchanged | Applied (D2) |

Two rounds done; nothing unresolved except the owner's open items.

Needs user decision (round 1 and 2; see the open items below): reject or clamp above 3,721; plain digits in the Cells field.
