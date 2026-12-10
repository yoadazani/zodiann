# ZOD-UI-012 + ZOD-SQR-004: Banner Component and "Show up to today / now" Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task by task, with superpowers:test-driven-development. Steps use checkbox (`- [ ]`) syntax.

**Goal:** `shared_ui` gets the banner (neutral and danger variants, ZOD-UI-012). `feature_square` gets the "Show up to today" (dates) / "Show up to now" (date and time) button (ZOD-SQR-004): it finds today's cell, sets the smallest square that holds it as a custom size, selects the cell and asks the host to scroll to it; if the anchor is after today it shows a banner and changes nothing; if the cell is beyond 3,721 it sets 61 × 61 and shows a banner. The button is absent in numbers mode.

**Why grouped:** ZOD-SQR-004 depends on ZOD-UI-012 (Not Started, no banner in the code). The two are built on one branch under one plan (`task/ZOD-UI-012-ZOD-SQR-004-banner-and-show-up-to-today`). The two stay separate tasks with separate criteria and commits.

**Architecture:** the decision "what does today do to the square" is a pure function (`square_show_today.dart`, no riverpod, no widgets) returning a plan; `SquareController.showUpToToday()` applies it through the existing setters and returns what happened; `SquareShowTodayButton` calls it, shows the outcome in a `ZodiannBanner` under the button, and reports the cell to an `onReveal` callback. No new provider (ARCH-3).

**Tech Stack:** Flutter (SDK pinned in `.fvmrc`), `flutter_riverpod`, `gann_core` (`todayCellInDatesMode`, `nowCellInDateTimeMode`), `shared_ui` (`ZodiannButton`, `ZodiannIcons`, `ZodiannSurfaces`, `ZodiannLocalizations`).

**Specs:** `docs/development/gann-square/ZOD-SQR-004-...md`, `docs/development/shared-ui-design-system/ZOD-UI-012-...md`; `assets/zodiann-specification.md` SQ-6, SQ-1, SQ-4, SQ-10, L-8, R-2, NFR-R1; `design-reference/zodiann/MASTER.md` §10 "Feedback"; `design-reference/zodiann/components/components_dark.png` and `_light.png` (Feedback section, the four banners; the "Show up to today" outline-accent button); `design-reference/zodiann/_source/kit.css` line 296 (`.banner`), `components.html` lines 185 to 188, `square.html` line 113, `kit.js` lines 39 and 106 (`showToday`, `showNow`).

## Global Constraints

- **Commands:** call the pinned SDK by path, never `fvm.bat`. `F` = `.fvm/flutter_sdk/bin/flutter`, `D` = `.fvm/flutter_sdk/bin/dart`. One package at a time, foreground, `--concurrency=2`. After a cut-off run, run only what is left. Root architecture tests run with plain `D test` (never `flutter test`).
- **No numeric literals in layout code** (`test/architecture/no_magic_dimensions_test.dart`): tokens (`ZodiannSpace.*`, `ZodiannSize.*`, `ZodiannRadius.*`); read `test/architecture/dimension_literals.dart` before adding a constant.
- **ARCH-3:** `squareStateProvider` stays the only screen-state provider; no new provider. The new pure file imports neither riverpod nor widgets (`test/architecture/square_single_provider_test.dart`); it may import `gann_core` as `square_anchor.dart` does.
- **No `astro_core` import** in `feature_square`.
- **Pre-commit gates (the last step of each code task):** `D test test/architecture` (root), `D run melos run lint` (analyze with fatal infos, format, `l10n:check`), then the package's `F test`.
- **Strings (L-8):** every user-visible text is an ARB key in `shared_ui` (EN and HE) with a description; `gen-l10n` output committed; key parity green. Do not change line endings of existing ARB lines.
- **Public repo:** no device ids in any file (`-d <device id>`).
- Not touched: `design-reference/`, acceptance criteria text, `apps/astro_mobile`, `feature_wheel`, `gann_core`.

## Decisions

- **D1. The cell of today.** Dates mode: `todayCellInDatesMode(anchor, now, zone)`. Date-and-time mode: `nowCellInDateTimeMode(anchor, now, stepHours: squareStepHours)`, where `squareStepHours = 4` is a new named constant in `square_derived.dart` (SQ-1, SQ-4: the step is fixed; nothing in state holds it yet, and a later task that makes it a state field replaces the constant). `now` and `zone` come from `squareClockProvider` and `squareTimeZoneProvider`, never `DateTime.now()` (SQR-002 hand-off). Both return null when today or now is before the anchor.
- **D2. The pure plan.** `squareShowTodayPlan({required SquareMode mode, required OffsetDateTime anchor, required DateTime nowUtc, required LocalTimeZone zone})` returns a sealed `SquareShowTodayPlan`:
  - `SquareShowTodayNotApplicable`: numbers mode.
  - `SquareShowTodayAnchorAfter`: the cell is null.
  - `SquareShowTodayFits(side, cell)`: `cell <= maxCustomCells`; `side = squareSideForCells(max(cell, minCustomCells))` (so cells 1 to 9 give 3, as the rounding rule of SQ-10 would).
  - `SquareShowTodayTooFar(cell)`: `cell > maxCustomCells` (3,721). The 3,721th cell is the last one a 61 × 61 square holds, so it fits; 3,722 is too far.
- **D3. "Smallest valid size" can shrink the square.** SQ-6 and the task say "sets a custom size that contains it", and the task says "smallest valid square size". The plan sets the smallest, even when the square is larger now (today is cell 5 on a 21 × 21 square: 3 × 3 results). Decided: the button always sets the smallest valid size.
- **D4. What the controller does** (`SquareController.showUpToToday()` returns a `SquareShowTodayResult(plan)`):
  - Fits: `size = side`, `customSize = true` and `selectedCell = cell` in a single `copyWith` (one state write); the selection is always valid because the square was just sized to hold the cell.
  - TooFar: size 61, `customSize = true`, the selection and anchor untouched (the cell is not in any square). A previous selection stays only if it still fits, which it does (61 is the largest).
  - AnchorAfter and NotApplicable: no state change at all (not even `customSize`).
  - The method never throws for an in-range anchor. A far-future anchor that makes the day arithmetic throw cannot happen for `todayCellInDatesMode` (it only subtracts dates), and a far-past anchor gives a huge cell, which is TooFar.
- **D5. Scrolling.** No square canvas or scroll container exists yet (ZOD-SQR-005, 015, 020). The button takes `ValueChanged<int>? onReveal`, called with the cell after a Fits result, after the state is written. The screen task that owns the scroll container wires it (notes added to ZOD-SQR-015 and ZOD-SQR-020). The state is not extended with a scroll request: a callback keeps the one-provider rule and invents no state. The "scrolls to today's cell" half of criterion 1 is therefore verified only as "the callback receives the right cell" on the host. Decided: ZOD-SQR-004 is Done (host) once that hand-off is verified; the scrolling itself stays in scope for ZOD-SQR-015 and ZOD-SQR-020, and both task files carry a note.
- **D6. Messages are widget-local, tied to the state they describe.** `SquareShowTodayButton` keeps the last non-Fits outcome with a key of `(mode, anchor, size)` captured right after the press; the banner shows only while the current state still has that key. Any change of mode, anchor or size therefore hides it without listeners; a second press replaces it; a Fits press clears it. No timer, no dismiss button (the sheet draws none). Accepted: an anchor-after banner stays visible if the clock passes the anchor with no state change, and a Custom choice that leaves mode, anchor and size unchanged keeps it; the next press recomputes it.
- **D7. The banner (ZOD-UI-012).** `ZodiannBanner({required ZodiannBannerVariant variant, required ZodiannIconData icon, required String message})` with `enum ZodiannBannerVariant { neutral, danger }`, in `shared_ui/lib/src/widgets/zodiann_banner.dart`, exported.
  - Geometry (kit.css `.banner`): a row, gap `ZodiannSpace.s3`, items at the top, padding 12 vertical and 16 horizontal (`s3`, `s4`), radius `ZodiannRadius.control` (`--r-md`, the 8 px `md` token), 1 px border, text in `ZodiannTextStyles.small` (13 sp, `fs-sm`; `fs-md` is the 14 sp `body`, which the banner does not use), the icon in a 16 px slot nudged down 1 px. The 1 px border is `ZodiannSize.hairline`; the 1 px nudge is a new documented token or a named constant (read `test/architecture/dimension_literals.dart` first; do not reuse `navIconNudge`, which is named for navigation).
  - Neutral: fill `accentSoft`, border `accentLine`. Danger (components.html line 188): fill `dangerSoft`, border `danger` at 40 % opacity. Both: icon `accentStrong` (kit.css `.banner svg`; the inline red on the sheet's danger banner colours the wrapper, not the icon, as the rendered sheet shows), text `text`. If the 40 % is not a token, it becomes `ZodiannStates` or a named constant in the file, per the scanner.
  - The caller picks the icon: the sheet uses `info` for the anchor-after-today message and `alert` for the cap, ΔT and storage ones.
  - The message wraps to any number of lines and grows with the text scale; the banner takes its parent's width.
  - Semantics: one node, `liveRegion: true` so a screen reader announces a banner that appears, the message as its label; the icon excluded. Colour is never the only signal: the icon and the words carry the meaning (NFR-X4).
  - The first consumers are SQR-004's two messages; the ΔT warning (R-2) and storage message (NFR-R1) belong to later tasks and need nothing more from the component.
- **D8. Strings (new ARB keys, EN and HE).** `squareShowToday` "Show up to today" / "הצגה עד היום" and `squareShowNow` "Show up to now" / "הצגה עד עכשיו" (kit.js). the four banner messages below. `count` is an `int` placeholder formatted with `decimalPattern` and `side` an `int` (the copy test pins `3,721` and `61` in both languages). The two English "today" wordings are the component sheet's; the two "now" wordings and all Hebrew wordings are not in the design reference and are fixed here. The Hebrew uses the maqaf (U+05BE) in "מ־{count}".

  | Key | English | Hebrew |
  |---|---|---|
  | `squareShowTodayAnchorAfter` | The anchor is after today, so there is no today cell to show. Move the anchor back to see today. | העוגן מאוחר מהיום, ולכן אין תא שמייצג את היום. הקדימו את העוגן כדי להציג את היום. |
  | `squareShowNowAnchorAfter` | The anchor is after now, so there is no current cell to show. Move the anchor back to see now. | העוגן מוגדר למועד מאוחר יותר מהרגע הנוכחי, ולכן אין תא שמייצג את הרגע הנוכחי. הקדימו את העוגן כדי להציג את הרגע הנוכחי. |
  | `squareShowTodayTooFar` | Today is more than {count} cells from the anchor. The square stopped at the largest size, {side} × {side}. | היום נמצא במרחק של יותר מ־{count} תאים מהעוגן. הריבוע נעצר בגודל הגדול ביותר, {side} × {side}. |
  | `squareShowNowTooFar` | Now is more than {count} cells from the anchor. The square stopped at the largest size, {side} × {side}. | הרגע הנוכחי נמצא במרחק של יותר מ־{count} תאים מהעוגן. הריבוע נעצר בגודל הגדול ביותר, {side} × {side}. |
- **D9. Layout and states** (kit `square.html` line 113, `square.css` line 51). `SquareShowTodayButton` is a `Column(crossAxisAlignment: stretch)`: a `ZodiannButton(variant: ZodiannButtonVariant.accentOutline, icon: ZodiannIcon(ZodiannIcons.target), …)` wrapped in `Align(alignment: AlignmentDirectional.centerStart)` so it keeps its content width (only the banner stretches), and the banner under it with a `ZodiannSpace` gap while one shows. Whether the button fills the width on a phone (`.today-btn { width: 100% }`) and where it sits in the row is ZOD-SQR-019 (note added there). Nothing is shown in numbers mode (the widget returns `SizedBox.shrink()`; D15 of the task set).
- **D10. Hebrew and RTL.** The button label and messages follow the locale; the "61 × 61" numerals stay in order inside Hebrew text (the SQR-003 summary's approach, `ltr` isolate around the numbers if the ICU message needs it; verify in the HE render).
- **D11. Verification scope.** Host only: nothing mounts the button until ZOD-SQR-020. Fidelity is structure plus a by-eye render (EN and HE, graphite and porcelain for the banner) against the component sheet and the screenshot.
- **D12. Subagents.** Sequential, native (`executing-plans`): the tasks build on each other and share files.

## Files

| File | Change |
|---|---|
| `packages/shared_ui/lib/src/widgets/zodiann_banner.dart` | new: `ZodiannBanner`, `ZodiannBannerVariant` |
| `packages/shared_ui/lib/shared_ui.dart` | export it |
| `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` + generated | the keys of D8 |
| `packages/feature_square/lib/src/state/square_derived.dart` | add `squareStepHours` |
| `packages/feature_square/lib/src/state/square_show_today.dart` | new: the pure plan |
| `packages/feature_square/lib/src/state/square_state.dart` | add `SquareController.showUpToToday` and `SquareShowTodayResult` |
| `packages/feature_square/lib/src/controls/square_show_today_button.dart` | new: `SquareShowTodayButton` |
| `packages/feature_square/lib/feature_square.dart` | exports |
| `packages/shared_ui/test/widgets/banner_test.dart`, `banner_sheet_test.dart` (the pattern of `tag_test.dart` and `tag_sheet_test.dart`), `test/l10n/square_show_today_copy_test.dart` | tests |
| `packages/feature_square/test/state/square_show_today_test.dart`, `test/state/square_state_test.dart` (extended), `test/square_show_today_button_test.dart` | tests |
| `docs/development/gann-square/ZOD-SQR-004-...md`, `ZOD-UI-012-...md`, `ZOD-SQR-015-...md`, `ZOD-SQR-019-...md`, `ZOD-SQR-020-...md` Notes, `docs/development/TASKS.md`, `docs/PROGRESS.md` | status and records, after verification only |

## Review Focus

1. The edges of the cap: today is cell 3,721 (fits, 61 × 61, selected, no message), 3,722 (too far, 61 × 61, no selection, message). Cell 1 (anchor is today): 3 × 3, cell 1 selected.
2. Date-and-time mode: the block boundary (now exactly on a 4-hour step), now before the anchor by a minute (anchor-after), and across a clock change (absolute hours, D1 of ZOD-GAN-003).
3. Dates mode uses the anchor's own calendar date and the device zone's date for today; a fake zone ahead of UTC at 23:30 UTC gives tomorrow's cell.
4. The banner hides after any mode, anchor or size change and never shows stale text for the other mode's wording.
5. The banner at 320 dp and text scale 2.0: wraps, no overflow; HE mirrors with the icon at the start side.
6. Numbers mode: nothing drawn and `showUpToToday` changes nothing, including when called directly.

---

### Task 1: The banner (ZOD-UI-012)

**Files:** create `packages/shared_ui/lib/src/widgets/zodiann_banner.dart`; modify `lib/shared_ui.dart`; test `test/widgets/banner_test.dart`, `test/widgets/banner_sheet_test.dart`.

**Interfaces:** Produces `enum ZodiannBannerVariant { neutral, danger }` and `class ZodiannBanner extends StatelessWidget` (`const ZodiannBanner({super.key, required variant, required icon, required message})`).

- [ ] **Step 1: Read** `zodiann_tag.dart`, `tag_test.dart`, `tag_sheet_test.dart` and `zodiann_text_styles.dart` for the conventions (theme extensions, sheet-test harness, that the banner text uses `ZodiannTextStyles.small`, 13 sp).
- [ ] **Step 2: Write failing tests:** neutral decoration is `accentSoft` fill, `accentLine` 1 px border, radius `ZodiannRadius.control`; danger is `dangerSoft` fill and the `danger` border at 40 %; the icon colour (`accentStrong` for both variants, as the rendered sheet shows); the text is the given message in the `small` style (13 sp) and `text` colour; padding, gap and border are asserted against `ZodiannSpace.s3`, `ZodiannSpace.s4` and `ZodiannSize.hairline`, not literals; the icon box is 16 and sits 1 px down; the semantics node has the message as its label and `liveRegion`; a long message wraps at 320 dp and text scale 2.0 with no overflow; in an RTL `Directionality` the icon is at the right; both variants in graphite and porcelain (colours come from the extension, no raw colours in the file).
- [ ] **Step 3: Run** from `packages/shared_ui`: `../../.fvm/flutter_sdk/bin/flutter test --concurrency=2 test/widgets/banner_test.dart`. Expect a compile failure (undefined names).
- [ ] **Step 4: Implement** the widget on the tag's pattern (a `DecoratedBox`, a `Row`, `Semantics(container: true, liveRegion: true, label: message, excludeSemantics: true)`), tokens only. Export it.
- [ ] **Step 5: Run** the tests; expect PASS. Pre-commit gates (root architecture tests, lint, the `shared_ui` suite).
- [ ] **Step 6: By-eye render** of both variants (graphite, porcelain, EN, HE) against `components_dark.png` and `_light.png` (Feedback). Record what was compared. Test fonts draw as boxes, so this compares structure only.
- [ ] **Step 7: Commit** `feat(ZOD-UI-012): add the banner component`.

### Task 2: Strings

**Files:** modify `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb`; regenerate; new `packages/shared_ui/test/l10n/square_show_today_copy_test.dart` (shape of the SQR-003 `square_size_copy_test.dart`).

- [ ] **Step 1: Write a failing copy test** pinning the exact EN and HE text of the six keys of D8, including `squareShowTodayTooFar(3721, 61)` → `Today is more than 3,721 cells from the anchor. The square stopped at the largest size, 61 × 61.`
- [ ] **Step 2: Run it** (`../../.fvm/flutter_sdk/bin/flutter test --concurrency=2 test/l10n/square_show_today_copy_test.dart` in `packages/shared_ui`); expect a compile failure.
- [ ] **Step 3: Add the keys** with descriptions in both ARBs and from `packages/shared_ui` run `../../.fvm/flutter_sdk/bin/flutter gen-l10n` (the command `tool/check_l10n.dart` runs), commit the generated files, then run `D run melos run l10n:check`; expect exit 0. `count` is declared `type: int, format: decimalPattern`, as in the SQR-003 keys.
- [ ] **Step 4: Run** the test and `D run melos run l10n:check`; expect PASS.
- [ ] **Step 5: Commit** `feat(ZOD-SQR-004): add the show up to today strings`.

### Task 3: The pure plan

**Files:** modify `lib/src/state/square_derived.dart`; create `lib/src/state/square_show_today.dart`; test `test/state/square_show_today_test.dart`.

**Interfaces:** Produces `squareStepHours`, the sealed `SquareShowTodayPlan` family and `squareShowTodayPlan(...)` of D2. Consumes `todayCellInDatesMode`, `nowCellInDateTimeMode`, `squareSideForCells`.

- [ ] **Step 1: Write failing tests** (a fixed `nowUtc`, `FixedOffsetTimeZone` and the shared `DstTestZone`): numbers mode is not applicable; dates, anchor 10 days ago gives `Fits(side: 5, cell: 11)` (11 cells: 5 × 5 holds 25), anchor today gives `Fits(3, 1)`; anchor tomorrow is `AnchorAfter`; the cap: cell 3,721 is `Fits(61, 3721)`, 3,722 is `TooFar(3722)`, a 200-year-old anchor is `TooFar`; cell 82 gives side 11 (121 ≥ 82, 81 < 82); every cell 1 to 3,722 in a loop never throws, and every cell 1 to 3,721 gives an odd side `s` with `s*s >= cell` and `(s-2)*(s-2) < cell` (or `s == 3`); a zone ahead of UTC at 23:30 UTC uses the local date (Review Focus 3); date-and-time: now exactly on a block boundary, one minute before the anchor is `AnchorAfter`, a span over the spring clock change counts absolute hours.
- [ ] **Step 2: Run** from `packages/feature_square`: `../../.fvm/flutter_sdk/bin/flutter test --concurrency=2 test/state/square_show_today_test.dart`; expect a compile failure.
- [ ] **Step 3: Implement** the file; no riverpod, no widgets.
- [ ] **Step 4: Run** the test; expect PASS. Run `D test test/architecture` (the purity and ARCH-3 guards).
- [ ] **Step 5: Commit** `feat(ZOD-SQR-004): add the show up to today plan`.

### Task 4: The controller

**Files:** modify `lib/src/state/square_state.dart`; test `test/state/square_state_test.dart`.

**Interfaces:** Produces `SquareShowTodayResult` (holds the plan) and `SquareShowTodayResult showUpToToday()` on `SquareController`. Consumes Task 3.

- [ ] **Step 1: Write failing tests** (a container with the fixed clock and zone overrides, as the SQR-002 controller tests do): Fits sets size, `customSize` true and the selected cell in one state; the previous selection is replaced; a smaller square results when today is near the anchor (D3); TooFar sets 61 and true, keeps the selection and the anchor; AnchorAfter and numbers mode leave the state `==` to before (including `customSize`); the anchor, mode and every other field are unchanged by every outcome; from a different size and selection a listener counts exactly one notification for Fits; when the result equals the current state (size, flag and selection already today's) it counts zero and nothing throws.
- [ ] **Step 2: Run** the file; expect a compile failure.
- [ ] **Step 3: Implement** the method with a single `copyWith`, reading the clock and zone as `anchorToCurrent` does.
- [ ] **Step 4: Run**; expect PASS. Pre-commit gates.
- [ ] **Step 5: Commit** `feat(ZOD-SQR-004): add the show up to today action`.

### Task 5: The button widget

**Files:** create `lib/src/controls/square_show_today_button.dart`; modify `lib/feature_square.dart`; test `test/square_show_today_button_test.dart`.

**Interfaces:** Produces `class SquareShowTodayButton extends ConsumerStatefulWidget` with `const SquareShowTodayButton({super.key, this.onReveal})`, `final ValueChanged<int>? onReveal`. Consumes Tasks 1 to 4.

- [ ] **Step 1: Write failing widget tests** (the `pumpSquare` harness with a fixed clock and zone):
  - Dates mode shows "Show up to today"; date-and-time shows "Show up to now"; numbers shows nothing (no button in the tree).
  - Criterion 1: a past anchor, tap: the size, Custom choice and selected cell are as the plan says; `onReveal` got the cell once, after the state changed; no banner.
  - Criterion 2: a future anchor, tap: the anchor-after banner shows (the sheet text), state unchanged, `onReveal` not called.
  - Criterion 3: an anchor 5,000 days back, tap: size 61, the cap banner with `3,721` and `61 × 61`, no selection change, `onReveal` not called.
  - The button is narrower than the column at 600 dp (the `Align`).
  - Accepted behaviour (D6): an anchor-after banner stays while the clock passes the anchor; a second press recomputes and clears it.
  - Review Focus 4: after a banner shows, changing the mode, the anchor or the size hides it; pressing again after fixing the anchor clears it; the date-and-time wordings differ from the dates ones.
  - Pressing in the 3,721 case selects and shows no banner; the 3,722 case shows it.
  - Semantics: the button's label; the banner is a live region.
  - Hebrew: labels and messages in HE; the numerals keep their order.
  - 320 dp at text scale 2.0: no overflow, the banner wraps.
- [ ] **Step 2: Run** the file; expect a compile failure.
- [ ] **Step 3: Implement** per D5, D6, D9: `ref.watch(squareStateProvider)` for mode and the key; the press calls `ref.read(squareStateProvider.notifier).showUpToToday()`, stores the outcome with the key read after the call, then `onReveal`.
- [ ] **Step 4: Run** the file; expect PASS. Pre-commit gates.
- [ ] **Step 5: By-eye render** (EN, HE, graphite) of the button alone, with each banner, against `02-square-of-nine_dates_desktop_en_dark.png` and the sheet. Record what was compared.
- [ ] **Step 6: Commit** `feat(ZOD-SQR-004): add the show up to today button`.

### Task 6: Verify and document

- [ ] **Step 1: Run every gate:** root `D test test/architecture`; `D run melos run lint`; `F test` in `packages/shared_ui`, `packages/feature_square` and `apps/astro_mobile` (one at a time). Record counts and exit codes.
- [ ] **Step 2: Independent whole-branch review** by a fresh reviewer (`requesting-code-review`); fix Important findings test-first.
- [ ] **Step 3: Update docs after verification only:** tick the criteria that the host evidence covers in both task files. SQR-004 criterion 1 says "scrolls": it is ticked on the host evidence that `onReveal` receives today's cell after the resize and selection (D5), and SQR-004 is set Done (host) with that stated in its status line and Notes. Then the statuses in `TASKS.md`, `PROGRESS.md` (Current Task, Next Recommended, Verification with commands and the head commit, Git State), and the Notes already added to SQR-015, SQR-019 and SQR-020 stay accurate.
- [ ] **Step 4: Commit, push, open the PR** per the workflow (never to `main`, never force); record the PR link in a follow-up commit.

## Open items

None. The shrinking rule (D3), the scroll hand-off and the Done (host) status (D5, Task 6) and the copy (D8) are decided.

## Plan review

### Round 1 (comprehensive): approve after corrections

| ID | Severity | Finding | Action |
|---|---|---|---|
| C1 | Critical | Banner text is `fs-sm` = 13 sp (`ZodiannTextStyles.small`), not 14 sp; checked in `kit.css` | applied (D7, Task 1) |
| I1 | Important | Task 2 did not name the `gen-l10n` command | applied |
| I2 | Important | A button in a stretching Column fills the width | applied (`Align`, test at 600 dp) |
| I3 | Important | Border and 1 px icon nudge must come from tokens, not `navIconNudge` | applied |
| I4 | Important | Notification-count test could pass for the wrong reason | applied (two cases) |
| I5 | Important | A stale anchor-after banner can stay while the clock passes the anchor | applied (accepted in D6, tested) |
| I6 | Important | The scroll hand-off weakened criterion 1 silently | applied (D5 and Task 6 state it) |
| M1 to M5 | Minor | never-throws loop to 3,722; placeholder type and HE copy; single `copyWith`; token-based assertions; D1 wording | applied |

### Round 2 (focused): approve after corrections

All round 1 findings resolved. One Minor (a stale "14 sp" phrase in Task 1 Step 1): applied. Needs user decision: none; the three points it raised (shrinking, scroll status, copy) are decided in D3, D5 and D8.
