# ZOD-L10-004 Logical (Directional) Layout Audit Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential) to implement this plan step by step. Steps use checkbox (`- [ ]`) syntax.

**Goal:** No physical-direction layout property remains in production code outside the two documented exceptions (wheel drawing, square drawing), and a source guard keeps it that way; every screen's Hebrew layout is proven a mirror of its English layout by widget tests (L-5, MASTER.md §13).

**Architecture:** Two parts. (1) A root architecture guard `test/architecture/physical_direction_*` (pure Dart, same pattern as `date_format_single_source_test.dart`: a scanner module + unit tests + an allow-list with a reason per entry + a stale-entry check) finds physical-direction APIs in production code. The violations it finds are converted to the logical equivalent test-first. (2) A Flutter mirror harness in `apps/astro_mobile/test/localization/` pumps each screen under `en` and `he` at the same size and asserts that the layout rectangles of direction-sensitive widgets are mirrored (`x' = W - x - w`), with the canvases and LTR islands excluded.

**Tech Stack:** Dart `package:test` (guard), `flutter_test` (mirror harness). No new dependencies.

**Spec:** `assets/zodiann-specification.md` L-5 (line 571), MASTER.md §13. Task: `docs/development/localization/ZOD-L10-004-audit-and-enforce-logical-directional-layout-properties-app-wide.md`.

## Global Constraints

- Commands run through FVM (`fvm dart …`, `fvm flutter …`); `test/architecture` runs with `fvm dart test test/architecture`, never `flutter test`.
- Test runs follow the project's low-memory rule: one package at a time; after an interrupt, rerun only what is left.
- Acceptance criteria are not changed. No visual redesign: a conversion must render identically in English (LTR) and change only the Hebrew side where it was wrong.
- The wheel canvas and square canvas internals (`feature_wheel/lib/src/canvas/**`, `geometry/**`, `feature_square/lib/src/canvas/**`) are the two exceptions; they are LTR-always by ZOD-WHL-001 and ZOD-SQR-016 and are not touched.
- No physical test device is needed (layout, not rendering performance); if one is used later, the user's no-data-loss rule applies.

## Facts established while planning (2026-12-31)

- All six dependencies (NAV-001, NAV-002, WHL-025, SQR-020, SET-001, DAT-001) are Done; `main` is at `aa0f0c5d` (L10-010 merged).
- A first grep of `apps/*/lib` and `packages/*/lib` finds about 130 candidate lines. By kind:
  - `EdgeInsets.fromLTRB` (about 19: `wheel_screen`, `square_screen`, `settings_screen`, `about_screen`, `saved_squares_screen`, `zodiann_dialog`, `zodiann_toast_host`, `wheel_export_view`, `square_cell_details_parts`, `square_scroller`). Many pass equal left and right, so they are not mirror bugs today but are physical APIs; convert to `EdgeInsetsDirectional.fromSTEB`.
  - `EdgeInsets.only(left:/right:)`: `square_legend.dart:132` and others to be listed by the scanner (`EdgeInsets.only(top/bottom)` alone is direction-free and allowed).
  - `Alignment.centerLeft` and `TextAlign.left/right`: `zodiann_text_field`, `zodiann_select_field`, `square_cell_details_parts`, `about_gann_panel`.
  - `Positioned(left:/right:)`: `wheel_crossing_results.dart:452` (left 0, right 0, symmetric), and `square_axis_frame` (inside a forced-LTR `Directionality`, part of the square exception).
  - `Offset(-1, 0)` in `zodiann_drawer_route.dart:147` (drawer slide); it sits next to RTL handling at line 191 and must be checked, not assumed.
  - `Border(top/bottom: …)` and `Positioned.fill`, `TextDirection.ltr` are direction-free or deliberate and are not violations by themselves.
- Many files wrap numbers, formulas and Latin names in `Directionality(textDirection: TextDirection.ltr)`. These are deliberate "LTR islands" (L-6, L-7), not violations; see Decision D2.
- `design-reference/zodiann/screens/` has `_he_` and `_en_` pairs for the drawer, wheel, square, saved squares, settings and about screens; `responsive/` has tablet and mobile sets.

## Decisions

- **D1. Guard first, conversions second.** The scanner is written and unit-tested before any conversion, and its first run on the unmodified tree is the audit baseline (committed as a list in the plan record). Conversions then drive the offender list to the allow-list only.
- **D2. LTR islands are converted, not exempted, where a directional equivalent exists.** Inside a forced `Directionality(ltr)`, `TextAlign.left` becomes `TextAlign.start` and `Alignment.centerLeft` becomes `AlignmentDirectional.centerStart` (identical result, no physical API left). Only where that is impossible (a `Positioned`/`Offset` that the geometry of an LTR-always drawing needs) does the file go to the allow-list with a reason. This keeps the exception list to the two the task names plus proven necessities. If the owner prefers a named third category "LTR island", the allow-list reasons already record it.
- **D3. Mirror verification is geometric, not pixel.** The pixel/screenshot comparison against the `_he_`/`_en_` reference images is ZOD-L10-015's job; this task proves mirroring with rectangles, which is deterministic and needs no goldens.
- **D4. Scope of "app-wide":** production Dart in `apps/*/lib` and `packages/*/lib`. Tests, tools and integration tests are not scanned. The xlsx package is not a Flutter layout and is out of scope (its "left edge" comment is a spreadsheet note).

## Design

**Scanner** (`test/architecture/physical_direction.dart`, using `cleanDartSource` and `topLevelArguments` from `dart_source.dart`, files from `productionSources`). It reports, per file, each use of:
- `EdgeInsets.fromLTRB(`; `EdgeInsets(` with `left:`/`right:`; `EdgeInsets.only(` whose top-level arguments name `left:` or `right:`; `EdgeInsets.fromViewPadding`/`MediaQuery…padding.left|right` used as layout input is reported only for `.left`/`.right` on padding values that are not safe-area reads (see risk R2);
- `Alignment.` and `Alignment(` with a left/right/non-zero-x form (`centerLeft`, `centerRight`, `topLeft`, `topRight`, `bottomLeft`, `bottomRight`, `Alignment(x ≠ 0, …)`);
- `TextAlign.left` / `TextAlign.right`;
- `BorderRadius.only(` with `topLeft/topRight/bottomLeft/bottomRight`; `Border(` / `Border.only(` with `left:`/`right:`; `BorderRadius.horizontal`;
- `Positioned(` with `left:`/`right:` (not `PositionedDirectional`);
- `Offset(` literals used as a slide `Tween` with a non-zero x (drawer route), reported for manual disposition via the allow-list.
Comments and string contents are blanked first, so documentation that says "left" never counts.

**Allow-list** (`physical_direction_sources.dart`): path → reason. Initial entries are the two exceptions' files only; an entry that no longer matches fails (stale-entry check), as in the date guard.

**Mirror harness** (`apps/astro_mobile/test/localization/rtl_mirror_test.dart` plus `test/support/mirror_probe.dart`): `pumpScreen(locale, size)` builds the real screen with the app's own localization and theme; `probe` collects, for a fixed list of finders by widget type or `Key`, the global rect. For each screen the test pumps `en` then `he` at the same size and asserts every probed rect satisfies `heRect.left == W - enRect.right` (±0.5 px). Probed widgets are those whose size does not depend on translated text: top bar, drawer panel, panels (`ZodiannPanel`), tables (`ZodiannTable`), the selected-row edge, segmented control, switch, the screen's scroll area. Text-sized children are checked by alignment instead (a start-aligned text's left edge in `en` is its right edge in `he`, tested with a fixed-width probe widget in the screen's own container). Canvases are excluded from the assertion by finder and instead asserted *unchanged* (same rect and not mirrored), which doubles as the L-5 exception check.

Screens covered: drawer (open, both locales; it must open from the right in `he`), wheel (phone, tablet, desktop widths), square (phone, tablet portrait, tablet landscape, desktop), saved squares, settings, about, plus the shared dialogs, toast and select/text fields.

## Steps

- [ ] **1. Scanner and its unit tests (red).** Write `test/architecture/physical_direction_test.dart` fixtures first: each forbidden form is flagged, each directional/neutral form (`EdgeInsetsDirectional.fromSTEB`, `AlignmentDirectional.centerStart`, `EdgeInsets.only(top:/bottom:)`, `EdgeInsets.symmetric`, `PositionedDirectional`, `TextAlign.start`) is not, comments and strings do not count, and the allow-list stale-entry check works. Run; expect failure (module missing). Then write `physical_direction.dart` and `physical_direction_sources.dart` until the unit tests pass.
- [ ] **2. Audit baseline.** Run the guard on the unmodified tree; record the full offender list (file, line, form) in the plan's implementation record. Expect the repo guard test to fail with that list. This is the audit deliverable.
- [ ] **3. Mirror harness, red.** Write `rtl_mirror_test.dart` and `mirror_probe.dart` for one screen first (settings), run, and confirm the test can fail: temporarily change one `EdgeInsetsDirectional` to physical in the screen and see the assertion fail (mutation check, reverted). Then extend to all screens. Any screen that fails now is a real mirror bug found by the audit; list them.
- [ ] **4. Convert, shared UI first.** Per file, in this order (`shared_ui` widgets, then `feature_*` non-canvas files, then `apps/astro_mobile/lib/src`): replace each flagged form by the logical one (`fromLTRB` → `EdgeInsetsDirectional.fromSTEB`, `only(left/right)` → `only(start/end)`, `Alignment.centerLeft` → `AlignmentDirectional.centerStart`, `TextAlign.left` → `start`, `Positioned(left/right)` → `PositionedDirectional(start/end)`). Where the value was already symmetric nothing visible changes. Verify the drawer route's slide offset against `Directionality` explicitly. After each package: run that package's tests, then the guard.
- [ ] **5. Allow-list.** Add only the files that still need a physical API after D2, each with a reason naming ZOD-WHL-001 or ZOD-SQR-016. Guard green; stale-entry check green.
- [ ] **6. Mirror assertions green for all screens;** any failure fixes the layout (test-first), not the assertion.
- [ ] **7. Documentation.** One sentence in `docs/` where architecture guards are listed (find with grep for `date_format_single_source`), an Architecture Conventions line in `docs/PROGRESS.md` ("new layout code uses directional properties; the guard enforces it"), task file status and criteria ticks, `TASKS.md`, PROGRESS (plan path, decisions, verification with commands and head).
- [ ] **8. Code review** of the whole branch by a fresh reviewer, **verification** (below), commit, push, PR.

## Test requirements

- `fvm dart test test/architecture` (all guards, including the new one and its unit tests).
- `fvm flutter test` in `packages/shared_ui`, `packages/feature_wheel`, `packages/feature_square` and `apps/astro_mobile`, one package at a time, to prove the conversions changed no English layout (existing layout tests such as `wheel_screen_layout_test.dart` and the square/saved/settings tests stay green unmodified).
- `fvm dart analyze` and `fvm dart format --set-exit-if-changed` on touched paths.
- The new mirror test passes; its mutation check was seen failing in step 3.

## Review Focus

- A conversion that quietly changes English output (an asymmetric `fromLTRB` whose left and right differ).
- Drawer side and slide direction in `he`; the selected-row edge in the drawer, saved squares and tables.
- Canvases remain unmirrored (the exception is not broken by a global conversion).
- The scanner's false negatives (multi-line `EdgeInsets.only(` with `left:` on a later line, `const` forms, `Alignment(-1, 0)`), and false positives from comments and `SafeArea`/`MediaQuery` reads.
- Allow-list entries are justified and not stale.

## Acceptance mapping

- Criterion 1 (no physical property outside the two exceptions): steps 1, 2, 4, 5; evidence is the guard passing with an allow-list limited to the exception files.
- Criterion 2 (every screen's Hebrew rendering mirrors English): steps 3 and 6; evidence is the mirror test over drawer side, panel order, table column order, text alignment and selected-row edge. Pixel comparison with the design PNGs is left to ZOD-L10-015 (D3); this is stated in the record, not hidden.

## Execution mode

Sequential, native (`executing-plans`). Steps depend on one another and conversions touch shared files; no independent work justifies subagents.

## Risks

- **R1.** The mirror test finds real bugs outside this task's named files (a screen not built with directional widgets). Fixing them is in scope (they are the task); a fix that needs a design decision stops and goes to the owner.
- **R2.** `MediaQuery.padding.left/right` reads (safe area, display cutouts) are physical by nature and correct. The scanner must not flag a read of the system inset; only layout *construction* with physical sides. If the scanner cannot tell them apart reliably, those reads are allow-listed per file with the reason "system inset".
- **R3.** Scanner heuristics on Dart source are approximate; mitigated by fixture tests and by the mirror test, which catches what the scanner misses.
- **R4.** Memory: the Flutter suites are run one package at a time.

## Open decisions

- None blocking. D2 (whether proven-necessary LTR-island uses are a named third allow-list category) is decided as above and flagged for the owner's veto at approval.

## Plan review

_Pending: the plan-reviewer cycle has not run yet._
