# ZOD-ABT-004 Build the Gann method explanation block: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; no independent work, see "Execution"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Add the "Gann method" panel to the About screen: a panel head, one sentence of prose on how the spiral runs, the literal formula block (k, j, i, θ), and the three highlight conditions, each beside its swatch. The prose and the head are translated (English and Hebrew). The formula block and the conditions stay left to right in both.

**Architecture:** App layer only (`apps/astro_mobile/lib/src/about/`). One new widget, `AboutGannPanel`, built from `ZodiannPanel` and `ZodiannPanelHead`. The swatch colours, inks and marks come from the functions the Square canvas and `SquareLegend` already paint with (`squareHighlightFill`, `squareHighlightInk`, `squareHighlightMark` in `feature_square`, which the app already depends on), so the About swatches cannot drift from the square.

**Tech Stack:** Flutter 3.50 / Dart 3.14 (FVM), `flutter_test`, melos, gen-l10n.

**Spec / sources:** Specification "Gann spiral" (line 315: the formulas and the three conditions) and L-6 (line 572: the spiral direction never flips); `design-reference/zodiann/_source/about.html` lines 18 to 19 (`.formula`, `.formula code`) and 66 to 76 (the panel); `kit.css` lines 350 to 355 (`.legend .it`, `.sw`, `.sw.axis`, `.sw.diag`, `.sw.eighth`); `screens/05-about-sources_desktop_en_dark.png` and the `he` pair; `docs/plans/ZOD-ABT-003-method-settings-table.md` (the About page conventions this extends).

## Decisions

- **D1: copy is the kit's.** Title: "Gann method" / "שיטת גאן". Prose, English: "1 sits in the center, 2 to its left, and the spiral continues clockwise. The angle is measured from the axis of cell 2." Hebrew: "1 במרכז, 2 משמאלו, והספירלה ממשיכה עם כיוון השעון. הזווית נמדדת מהציר של תא 2." Two keys, `aboutGannTitle` and `aboutGannText`, with `@` descriptions in both ARBs. The task's own example prose ("2 to its left, and the spiral continues clockwise") matches the kit.
- **D2: the formula block is not translated and is a Dart constant, not an ARB string.** It is mathematics, identical in both languages (L-6, the square never mirrors). The text is the kit's, two lines:
  `k = ⌈(√n − 1) ÷ 2⌉    j = n − (2k − 1)² − 1`
  `i = (j − (k − 1)) mod 8k    θ = 45° · i ÷ k`
  This is the specification's `k = ceil((sqrt(n) - 1) / 2), j = n - (2k-1)^2 - 1, i = (j - (k-1)) mod 8k, θ = 45° · i / k` in typographic notation (⌈ ⌉ for ceil, √ for sqrt, ÷ for /, ² for the square, "−" for the minus). Criterion 1 is read as "the same four formulas with the same operands and operators", not the same ASCII characters; the owner confirms this reading at plan approval, and it is recorded in the task Notes. The gap between the two formulas on a line is the kit's three non-breaking spaces (U+00A0) followed by one normal space (`about.html` line 70). The pinned test constant uses exact code points: U+2212 minus, U+00B7 middle dot, U+00B2 superscript two, U+00F7 division sign, U+221A, U+2308/U+2309 and U+03B8. Glyph coverage: all but the brackets are in IBM Plex Sans; U+2308 and U+2309 are only in Noto Sans Symbols, which the `ui()` styles reach through `fontFamilyFallback`, so the brackets render by fallback (checked in Task 3, Risks).
- **D3: the block stays left to right and left-aligned in Hebrew.** It is wrapped in `Directionality(textDirection: TextDirection.ltr)` with `TextAlign.left`, as the kit's `code { direction: ltr; text-align: left }`. The block's box (raised background, soft line, medium radius, padding s3 by s4, the small role at line height 1.7, the UI font as the kit does, not a monospace) is a rectangle that fills the panel width in both languages. The prose and the head follow the language's direction. The legend row follows the screen's direction (the kit does not force it), so in Hebrew the swatches sit at the right; each condition's `Text` ("i mod 2k = 0") is wrapped in `Directionality(textDirection: ltr)` so the Latin run does not reorder next to a swatch (a local fix for this block; the general bidi isolation of Hebrew prose is still ZOD-L10-006's). Spacing: the panel body keeps `ZodiannPanel`'s default padding (20 desktop, 16 phone); the gap between prose, formula box and legend is `ZodiannSpace.s3`; the legend is a `Wrap` with `spacing: s4` and `runSpacing: s2` (the kit's inline `gap: var(--s2) var(--s4)`), and the swatch-to-text gap is `s2`.
- **D4: the conditions are the specification's three, shown as the kit shows them.** Rows: axis "i mod 2k = 0", diagonal "i mod k = 0", eighth "2i mod k = 0". The task says "Blue/Yellow/Gray swatch-labeled conditions": the swatch is the label (colour plus the `+` and `×` marks the square uses, NFR-X4), as in the mockup; the words "Blue", "Yellow" and "Gray" are not printed, because the app never names the highlight by colour and a colour name would be wrong in the light theme's palette. Each swatch row carries a semantics label made of the existing legend name and the condition (for example "Axes: i mod 2k = 0", from `squareLegendAxis`, `squareLegendDiagonal`, `squareLegendEighth`), so the swatch is not colour-only for a screen reader. No new strings for that.
- **D5: swatches reuse the square's functions.** 22 by 22 (`ZodiannSize.legendSwatch`), radius `ZodiannRadius.legendSwatch`, fill, ink and mark from `squareHighlightFill/Ink/Mark` over `SquareColors` (the same code as `SquareLegend.categorySwatch`). That helper is private to `SquareLegend`; the plan copies its eight lines instead of extracting it, to leave `feature_square` and its tests untouched. If the reviewer prefers an extraction, it is a follow-up, not this task.
- **D6: placement.** The About column stays a single column, as ABT-003 D7: hero, Computation sources, Method settings, **Gann method**, Not advice, Privacy, each 20 apart (`s5`). The kit's two-column desktop grid, with Gann method at the top right, is not built here (see Open decisions).
- **D7: no live data and no computation.** The block is static text and swatches. It does not call `gann_core`. A test checks the three conditions against `gann_core`'s classification instead (Task 1), so the text cannot disagree with ZOD-GAN-002.
- **D8: accessibility.** The panel title is a semantics header (as the other panels). The formula block is one semantics node whose label is the two lines, read left to right; each legend row is a `Semantics(excludeSemantics: true, label: …)`, so the `+` and `×` marks are not read separately (a test with `tester.getSemantics` checks it). Nothing is tappable. Text scales with the system scale and wraps; the formula block wraps inside its box at large scales, never clips.

## Open decisions for the owner

- **Colour words.** The task says "Blue/Yellow/Gray swatch-labeled conditions". D4 follows the mockup (swatch and mark, no colour word). Alternative: print the legend name ("Axes", "Diagonals", "Eighths") beside each condition. Recommendation: the mockup (D4); the semantics label already carries the name.
- **Formula notation.** D2's reading of criterion 1 (typographic notation, same operands and operators). Recommendation: as planned; recorded in the task Notes.

- **Two-column desktop grid.** The mockup shows About as two columns on desktop (tables left, Gann method, notes and licenses right) and one column below 1000 px. ABT-003 D7 deferred that to this task "and the layout task that builds it", but no separate layout task exists in `TASKS.md`. Recommendation: keep one column now (the whole About page, including ABT-007's licenses, then rearranges once), and do the grid as its own small change after ABT-007. Alternative: build the grid here, which also moves the already merged panels. Default if you do not choose: one column.

## Scope

In: `about_gann_panel.dart`, the panel on `AboutScreen`, the two strings (both ARBs and regenerated l10n), tests, the ABT-004 task Notes and status, `TASKS.md`, PROGRESS.
Out: the two-column grid, any change to `feature_square`, `gann_core` or `shared_ui`, bidi isolation of Latin runs in Hebrew prose (ZOD-L10-006), the licenses list (ZOD-ABT-007).

## Execution

Sequential, native (`executing-plans`). No independent work: the copy, the panel and the screen all edit the same ARB pair and the same About files.

## Tasks

### Task 1: Copy and the condition check (tests first)

- [ ] `apps/astro_mobile/test/about/about_gann_copy_test.dart`: via `lookupZodiannLocalizations` for `Locale('en')` and `Locale('he')`, `aboutGannTitle` and `aboutGannText` equal the kit's strings exactly (D1); the Hebrew text contains Hebrew letters and no ASCII word except digits.
- [ ] In the same file, a test of D7 that states the specification's meaning through the angle, not by restating the classifier: for k from 1 to 12 and every n from (2k−1)²+1 through (2k+1)² (the whole ring), with `cell = spiralCell(n)`, `classifyHighlight(cell)` is axis exactly when `cell.angle % 90 == 0`, diagonal exactly when `cell.angle % 45 == 0` and not `% 90`, eighth exactly when `cell.angle % 22.5 == 0` and not `% 45`; and `cell.stepsFromAxis` satisfies the printed conditions `i mod 2k = 0`, `i mod k = 0`, `2i mod k = 0` for the same cells. (`spiralCell`, `classifyHighlight` and `HighlightCategory` are exported from `gann_core`.)
- [ ] Run `flutter test test/about/about_gann_copy_test.dart` in `apps/astro_mobile`. Expected: compile failure, `aboutGannTitle` and `aboutGannText` are not defined on `ZodiannLocalizations`. The whole file fails to compile, so the D7 test runs only once the keys exist; put the D7 test in its own file, `test/about/about_gann_classification_test.dart`, so it can be run green on its own first.
- [ ] Add the two keys with `@` descriptions to `packages/shared_ui/lib/l10n/app_en.arb` and `app_he.arb`, after the `aboutMethod*` keys. Run `flutter gen-l10n` in `packages/shared_ui` and keep the regenerated `zodiann_localizations*.dart`. Run the copy test (pass), `melos run l10n:check`, and `dart test test/architecture/arb_keys_test.dart` at the repo root. Commit (`feat(ZOD-ABT-004): …`).

### Task 2: The panel (TDD)

Tests first in `test/about/about_gann_panel_test.dart` (`pumpAt` from `test/support/page_harness.dart`, `loadPlexFonts`).

- [ ] Title, prose and the formula block text equal the pinned strings of D2 (a constant in the test, written out from the specification's formulas, not imported from the widget); the three condition strings; find each condition string first; the swatch in the same row must equal `squareHighlightFill/Ink/Mark` of its category in the graphite and the porcelain theme: `i mod 2k = 0` is axis (mark `+`), `i mod k = 0` is diagonal (`×`), `2i mod k = 0` is eighth (no mark); the three fills are pairwise different. Mutation proof: swap two categories in the widget, see the test fail, restore, and record it.
- [ ] Each condition `Text` sits under an `ltr` `Directionality` in the Hebrew build; the legend row's semantics label is the same condition text in both builds, with only the legend name translated; `tester.getSemantics` finds no separate `+` or `×` node. Spacing values of D3 are asserted in the layout test.
- [ ] The formula block is left to right in the Hebrew build: its `Directionality` is `ltr`, its text is left-aligned, and its left edge is the panel's content start on the left (not the right); the prose and the head follow `rtl`; the legend's first swatch is at the right of the row in Hebrew and at the left in English.
- [ ] Layout at 1440, 834 and 390 wide: the block's box fills the panel's content width; the legend wraps rather than overflows at 390 and at text scale 2; no overflow exception at any of them; the block's box uses the raised background and soft border of the theme.
- [ ] Semantics: the panel title is a header; each legend row has the label of D4; the formula block's label is the two lines.
- [ ] Run `flutter test test/about/about_gann_panel_test.dart`. Expected: compile failure, `about_gann_panel.dart` not found (RED; covers every test above).
- [ ] Implement `class AboutGannPanel extends StatelessWidget` (`const AboutGannPanel({super.key})`) with private `_FormulaBlock`, `_ConditionRow` and `_Swatch`. Run the panel test: pass. Commit.

### Task 3: The screen, then visual and device verification

- [ ] Tests first in `test/about/about_screen_test.dart`: the blocks run hero, sources, Method settings, Gann method, Not advice, Privacy, each 20 apart, equal widths; the Gann panel keeps the 1180 cap and the phone gutter 16; the Hebrew screen shows the Hebrew prose and the English-letter formula block.
- [ ] Run the about screen test. Expected: the block-order and Gann-text tests fail (the panel is not on the screen yet).
- [ ] Add `const SizedBox(height: ZodiannSpace.s5), const AboutGannPanel()` after `AboutMethodPanel` in `AboutScreen`; update its class comment. Run the about tests, then `screen_switch_test.dart` and `app_router_test.dart`. Commit.
- [ ] Throwaway render under `test/` (deleted, never committed; leave the two untracked `ui016/ui017` previews alone). Compare with the desktop en dark and the he dark and he light mockups (including which side the legend swatches sit on in Hebrew, since the kit does not force the legend's direction; and that the ⌈ ⌉ brackets, drawn from Noto Sans Symbols by fallback, are not tofu and sit at a sensible height beside Plex; a poor look is recorded as a deviation): head, prose size and colour, the formula box, the swatch size, marks and gap, the legend spacing. Because the screens are two-column, compare the panel's inside, not its position.
- [ ] On the physical Android phone with the `com.zodiann.app.devicetest` build (no emulator; never replace the installed app): scroll About in Hebrew dark; confirm the formula stays left to right and left-aligned, the swatches sit at the right, and nothing clips. English cannot be switched on the device until ZOD-L10-003; record it as host-verified.

### Task 4: Verification and documentation

- [ ] Run, one package at a time (low memory; the pinned SDK called by path, since the FVM launcher swallows exit codes): `flutter test` in `apps/astro_mobile` (about, l10n and router tests, then the whole package), `flutter test` in `packages/shared_ui` (l10n tests), `dart format --set-exit-if-changed` and `flutter analyze` for both, `dart test test/architecture` and `dart run tool/check_l10n.dart` at the root, and `dart run melos run lint`; record the exit codes, the counts and the commit they cover.
- [ ] Documentation, only after verification: ABT-004 task file Status Done and Notes (the D2 reading of criterion 1, D4 on the colour names, D5, the open grid decision); `TASKS.md`; PROGRESS (plan path, decisions, verification with commands and head commit, Git State, Next Recommended Task).
- [ ] Independent whole-branch review by a fresh reviewer; fix important findings test-first. Commit, push, open the PR; record the link.

## Risks

- Criterion 1 can be read two ways (typographic notation versus the specification's ASCII). The plan chooses the kit's notation and asks the owner at approval; the conditions are tied to `gann_core` by a test.
- The swatch drawing is a copy of `SquareLegend`'s private helper; if that changes, the About swatches follow only through the shared style functions (colours, marks), not through geometry. A test compares colours and marks, not size.
- Hebrew prose renders unisolated for its digits until ZOD-L10-006; the digits "1" and "2" are neutral, so the risk is small.
- An iOS render is not verified (no macOS access).
- The ⌈ ⌉ brackets are not in Plex Sans and come from Noto Sans Symbols by fallback; they may sit at a different height (Task 3 checks it).
- The one-column placement differs from the mockup on desktop until the grid is built (Open decisions).

## Plan review

### Round 1

- Verdict: needs user decision (no Critical finding).
- I1 applied (RED steps with expected failure, l10n regeneration and check commands, root architecture and lint commands, Tasks 1 to 4). I2 applied (D7 test states the meaning through the angle over the whole ring; no restating of the classifier). I3 applied (row-to-category mapping, pairwise-different fills, mutation proof). I4 applied (`ltr` `Directionality` per condition, semantics label equal across builds). I5 applied (code points, three NBSP plus one space, bracket fallback, Task 3 check, Risks line). I6 applied (padding and gaps pinned in D3).
- M1 applied (D2 wording). M2 applied (commit points, commit recorded with verification). M3 applied (`Semantics(excludeSemantics)` and a semantics test). M4 applied (Task 3 compares the Hebrew legend side).
- N1 (colour words), N2 (formula notation) and N3 (grid) are listed under Open decisions for the owner, each with a recommendation. Not resolved by the orchestrator.

### Round 2 (revision `75b5c160`)

- Verdict: needs user decision (no Critical or Important finding). Round 1 findings I1 to I6 and M1 to M4 confirmed resolved. The reviewer ran a scratch check of the D7 test over k = 1 to 12 (no mismatches; `angle` and `stepsFromAxis` are non-null for every n in a ring; the floating-point `% 22.5` comparison is exact) and confirmed the consumed contracts exist.
- M1 applied (the D7 test moves to its own file so it can be run green on its own; the compile failure is stated correctly). M2 applied (the Task 2 RED run now follows the last test bullet).
- Open items: the three owner decisions (colour words, formula notation, two-column grid).

### Independent whole-branch review (after implementation)

- Verdict: approve. No Critical or Important finding. Checked the formula and the conditions against the specification operand by operand, the LTR and RTL behaviour, the screen-reader semantics, kit fidelity, the ARB parity and the scope.
- Minor, applied: the swatch is asserted inside its own row, the fills are pinned to the colour tokens apart from the style functions, the mark size (11) is asserted, and a comment is reflowed. Noted, not changed: the long screen-test name; the formula label reads the symbols by the screen reader's own dictionary (the plan's typographic default).
- Verification on the host and on a phone is recorded in PROGRESS (code head `5c8fc42`).
