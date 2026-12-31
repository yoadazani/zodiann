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
  - `EdgeInsets.fromLTRB` (about 21 outside the canvases: `wheel_screen`, `square_screen`, `settings_screen`, `about_screen`, `saved_squares_screen`, `zodiann_dialog`, `zodiann_toast_host`, `wheel_export_view`, `square_cell_details_parts`, `square_scroller`). Many pass equal left and right, so they are not mirror bugs today but are physical APIs; convert to `EdgeInsetsDirectional.fromSTEB`.
  - `EdgeInsets.only(left:/right:)`: `square_legend.dart:132` and others to be listed by the scanner (`EdgeInsets.only(top/bottom)` alone is direction-free and allowed).
  - `Alignment.centerLeft` and `TextAlign.left/right`: `zodiann_text_field`, `zodiann_select_field`, `square_cell_details_parts`, `about_gann_panel`.
  - `Positioned(left:/right:)`: `wheel_crossing_results.dart:452` (left 0, right 0, symmetric), and `square_axis_frame` (inside a forced-LTR `Directionality`, part of the square exception).
  - `Offset(-1, 0)` in `zodiann_drawer_route.dart:147` (drawer slide); it sits next to RTL handling at line 191 and must be checked, not assumed.
  - `Border(top/bottom: …)` and `Positioned.fill`, `TextDirection.ltr` are direction-free or deliberate and are not violations by themselves.
- Many files wrap numbers, formulas and Latin names in `Directionality(textDirection: TextDirection.ltr)`. These are deliberate "LTR islands" (L-6, L-7), not violations; see Decision D2.
- `design-reference/zodiann/screens/` has `_he_` and `_en_` pairs for the drawer, wheel, square, saved squares, settings and about screens; `responsive/` has tablet and mobile sets.

## Decisions

- **D1. Guard first, conversions second.** The scanner is written and unit-tested before any conversion, and its first run on the unmodified tree is the audit baseline (committed as a list in the plan record). Conversions then drive the offender list to the allow-list only.
- **D2. L-7 left-pinned values are wrapped in an LTR island, not exempted (owner decision 2026-12-31, option "wrap in LTR island").** The conversion is per site and never blanket. Where the widget itself is already under a forced `Directionality(ltr)` or its `Text` carries `textDirection: ltr` that resolves the same way (`about_gann_panel.dart:93-95`, `square_cell_details_parts.dart:372-376`), `TextAlign.left` becomes `TextAlign.start`. Where it is not (`zodiann_select_field.dart:129-131`, `zodiann_text_field.dart:330-334`, `square_cell_details_parts.dart:101`: only the `Text` is forced LTR, the `Align` is not, and the documented contract is "starts at the physical left also in Hebrew"), the `Align` is wrapped in `Directionality(textDirection: TextDirection.ltr)` and uses `AlignmentDirectional.centerStart`. Each such site gets a failing Hebrew-locale test first (the value's left edge sits at the field's left inset). A plain `centerLeft` to `centerStart` swap without the wrapper is forbidden: it would right-align dates and numbers in Hebrew. At the select field and text field the wrapper applies **only when `widget.ltr` is true** (`widget.ltr ? Directionality(textDirection: ltr, child: align) : align`, with `align` using `AlignmentDirectional.centerStart`); the non-ltr branch is already directional and is unchanged, and a Hebrew non-ltr test proves its value still starts at the right edge. At `square_cell_details_parts.dart:101` the site is a `FittedBox(alignment: …)`, so the wrapper goes around the `FittedBox`. The text-align ternary at `:371-376` (`!ltr ? end : rtl ? left : right`) becomes `!ltr ? end : rtl ? start : end` (with `textDirection` forced LTR, `start` is the physical left and `end` the physical right), asserted in English and Hebrew for both ltr sub-branches. There is no third allow-list category; if the wrapper changes the semantics tree at a site, that is raised to the owner, not allow-listed.
- **D5. Allow-list schema.** `path → {form, expectedCount, reason}`; `reason` is from a closed set: `ZOD-WHL-001` (wheel drawing) or `ZOD-SQR-016` (square drawing). Entries exist only for files the baseline actually flags (a file with no physical API gets no entry; the stale-entry check fails an entry that matches nothing or whose count differs). `square_axis_frame.dart` (`Positioned(left/right)` under a forced LTR `Directionality`, in `layout/`, not `canvas/`) is named explicitly under ZOD-SQR-016 if it stays physical.
- **D6. Out of scanner scope (declared).** Physical keyboard and traversal keys: `wheel_drag_surface.dart` (`LogicalKeyboardKey.arrowLeft/Right`) and `square_board.dart` belong to the exceptions; `zodiann_radio_list.dart:444-446` (`TraversalDirection`) is already RTL-aware. `Rect.fromLTRB` (geometry, e.g. `square_board.dart:192`, `square_labels_layer`) is not a layout inset and is excluded by a fixture. `Offset` slide tweens are not scanned: the drawer route is already directional (`AlignmentDirectional.centerStart` plus `SlideTransition(textDirection:)`), proven by the mirror test, not by the scanner. `MediaQuery` safe-area reads: none use `.padding.left/right` today; no scanner rule.
- **D3. Mirror verification is geometric, not pixel.** Screenshot comparison against the `_he_`/`_en_` reference images is ZOD-L10-015's job and canvas pixel identity between en and he is ZOD-L10-005's (it depends on this task); this task proves mirroring with rectangles, which is deterministic and needs no goldens. Here the canvases are only asserted to keep the same rect and the same child `Directionality`.
- **D7. Reuse of existing he tests.** About 120 test files already pump `Locale('he')` (e.g. `wheel_screen_behaviour_test.dart:94` for panel order). They stay as they are; the mirror harness adds only the cross-locale rectangle comparison and does not repeat their behaviour checks.
- **D4. Scope of "app-wide":** production Dart in `apps/*/lib` and `packages/*/lib`. Tests, tools and integration tests are not scanned. The xlsx package is not a Flutter layout and is out of scope (its "left edge" comment is a spreadsheet note).

## Design

**Scanner** (`test/architecture/physical_direction.dart`, using `cleanDartSource` and `topLevelArguments` from `dart_source.dart`, files from `productionSources`). It reports, per file, each use of:
- `EdgeInsets.fromLTRB(`; `EdgeInsets(` or `EdgeInsets.only(` whose top-level arguments name `left:` or `right:` (`only(top/bottom)` alone is direction-free and allowed);
- `Alignment.centerLeft/centerRight/topLeft/topRight/bottomLeft/bottomRight` and `Alignment(x, y)` with a non-zero literal x;
- `TextAlign.left` / `TextAlign.right`;
- `BorderRadius.only(` naming `topLeft/topRight/bottomLeft/bottomRight`, `BorderRadius.horizontal`, `Border(` / `Border.only(` naming `left:`/`right:`;
- `Positioned(` naming `left:`/`right:` (not `PositionedDirectional`).
Comments and string contents are blanked first. Out of scope: D6.

**Allow-list** (`physical_direction_sources.dart`): schema and reasons per D5. The scanner reads arguments with `topLevelArguments`, so a multi-line or ternary form such as `square_legend.dart:132-136` (`EdgeInsets.only(top: …, left: phone ? … : 0, right: …)`) is matched; the fixtures include exactly this shape and a `Rect.fromLTRB` that must not be flagged.

**Mirror harness** (`apps/astro_mobile/test/localization/rtl_mirror_test.dart` plus `test/support/mirror_probe.dart`): `pumpScreen(locale, size)` builds the real screen with the app's own localization and theme; `probe` collects the global rect of each probed widget. For each screen the test pumps `en` then `he` at the same size and asserts every probe satisfies `heRect.left == W - enRect.right` (±0.5 px). Full-width containers are symmetric about the centre and prove nothing alone, so the probe list is of **direction-sensitive children**, identified by `Key` or type (keys are added to production widgets only where no unique type finder exists):
- top bar: the menu button and the trailing actions;
- drawer: opens at the right edge in `he` (panel rect and slide start off the right edge), item icon versus label, the selected-row edge marker (the widget that draws it is named when the harness is written);
- `ZodiannTable`: first and last column cell of one row (column order), and the selected-row edge;
- wheel and square screens: first versus second panel in the two-column layouts (start-side panel), phone, tablet and desktop widths (square also tablet landscape);
- saved squares row: leading versus trailing parts; settings row: label versus control; about: panel and its start-aligned text block, a fixed-width probe `SizedBox` placed inside the container so the text's start edge is measured against a known box;
- switch and segmented control: leading and trailing segments;
- select field, text field, dialog, toast: start-side content and the L-7 pinned values (which must **not** mirror: the value's left edge stays at the field's left inset in both locales).
Canvases (wheel and square) are asserted unchanged: same rect and the same child `Directionality` in both locales (pixel identity is ZOD-L10-005, D3). The mutation check in step 3 mutates an **asymmetric** inset (a leading icon's or start-only padding), and the plan record names which one.

Screens covered: drawer (open, both locales; it must open from the right in `he`), wheel (phone, tablet, desktop widths), square (phone, tablet portrait, tablet landscape, desktop), saved squares, settings, about, plus the shared dialogs, toast and select/text fields.

## Steps

Commands use the pinned SDK by path (`.fvm/flutter_sdk/bin/dart`, `.fvm/flutter_sdk/bin/flutter`) because the FVM launcher swallows exit codes; read pass or fail from the output counts, not the exit code. Each step ends in a commit `type(ZOD-L10-004): …`; no commit leaves a guard red (the repo-scan test lands in the same commit as the conversions that make it green).

- [ ] **1. Scanner and unit tests.** Write `test/architecture/physical_direction_test.dart` first (fixtures: each forbidden form flagged, including the multi-line ternary `only(top:, left: phone ? … : 0, right:)`; `EdgeInsetsDirectional.fromSTEB`, `AlignmentDirectional.centerStart`, `only(top/bottom)`, `symmetric`, `PositionedDirectional`, `TextAlign.start`, `Rect.fromLTRB` not flagged; comments and strings ignored; allow-list count and stale-entry check). Run `.fvm/flutter_sdk/bin/dart test test/architecture/physical_direction_test.dart`; expected RED: load failure, `physical_direction.dart` not found. Implement `physical_direction.dart` and `physical_direction_sources.dart` (empty list); expected GREEN. Commit `test(ZOD-L10-004): physical-direction scanner and its unit tests`.
- [ ] **2. Audit baseline.** Write the repo-scan test `physical_direction_source_test.dart` locally, run it on the unmodified tree, expected RED: offenders listed per file and form. Save the list into the plan's implementation record (the audit deliverable). Do not commit the repo-scan test yet.
- [ ] **3. Mirror harness, red.** Write `rtl_mirror_test.dart` and `mirror_probe.dart` (probe list in Design), settings screen first. From `apps/astro_mobile`: `.fvm/flutter_sdk/bin/flutter test test/localization/rtl_mirror_test.dart`. Prove it can fail: change one **asymmetric** `EdgeInsetsDirectional` (a leading icon's or start-only padding) to its physical form, see the named assertion fail, revert; record which inset. Extend to all screens; failures are real mirror bugs to list. Commit the harness; the mirror test is not a guard, but a screen that fails is held as `skip` with its reason until step 5 so no commit is red.
- [ ] **4. L-7 pinning tests.** Hebrew-locale tests for `zodiann_select_field`, `zodiann_text_field` (hint and value) and `square_cell_details_parts.dart:101`: the value's left edge sits at the field's left inset in `he` (they pass today and must keep passing after the conversion; a temporary plain `centerStart` swap without the wrapper is the mutation proof: run once to see them fail, then revert), plus the non-ltr Hebrew field case and both ltr sub-branches of the cell-details text alignment. Commit.
- [ ] **5. Convert, shared UI first.** Per file in this order: `shared_ui`, then `feature_*` non-canvas files, then `apps/astro_mobile/lib/src`, apply the logical form (`fromLTRB` to `EdgeInsetsDirectional.fromSTEB`, `only(left/right)` to `only(start/end)`, `Positioned(left/right)` to `PositionedDirectional`, `TextAlign.left` to `start` only where D2 allows, L-7 sites wrapped per D2). After each package run that package's tests (one at a time), then the guard. Commit per package.
- [ ] **6. Allow-list and repo scan.** Add allow-list entries only for what the baseline still flags (D5) and commit the repo-scan test with them; expected GREEN with entries matching counts. Mirror tests green for all screens; any failure is fixed in the layout (test-first), not in the assertion.
- [ ] **7. Documentation.** Add one Architecture Conventions line to `docs/PROGRESS.md` (new layout code uses directional properties; `physical_direction_source_test.dart` enforces it, allow-list per D5), task file status and criteria ticks, `docs/development/TASKS.md`, PROGRESS (plan path, decisions, verification with commands and code head).
- [ ] **8. Whole-branch independent review**, fix findings test-first, **verification** (below), push and PR per Section 8 of the workflow.

## Test requirements

- `.fvm/flutter_sdk/bin/dart test test/architecture` (all guards, including the new one and its unit tests).
- `fvm flutter test` in `packages/shared_ui`, `packages/feature_wheel`, `packages/feature_square` and `apps/astro_mobile`, one package at a time, to prove the conversions changed no English layout (existing layout tests such as `wheel_screen_layout_test.dart` and the square/saved/settings tests stay green unmodified).
- `fvm dart analyze` and `fvm dart format --set-exit-if-changed` on touched paths.
- The new mirror test passes; its mutation check was seen failing in step 3.

## Review Focus

- A conversion that quietly changes English output (an asymmetric `fromLTRB` whose left and right differ).
- Drawer side and slide direction in `he`; the selected-row edge in the drawer, saved squares and tables.
- Canvases remain unmirrored (the exception is not broken by a global conversion).
- The scanner's false negatives (multi-line `EdgeInsets.only(` with `left:` on a later line, `const` forms, `Alignment(-1, 0)`), and false positives from comments.
- Allow-list entries are justified and not stale.

## Acceptance mapping

- Criterion 1 (no physical property outside the two exceptions): steps 1, 2, 5, 6; evidence is the repo-scan test green with an allow-list holding only ZOD-WHL-001 and ZOD-SQR-016 entries, plus the step 4 L-7 tests.
- Criterion 2 (every screen's Hebrew rendering mirrors English): steps 3 and 6; evidence is the mirror test over drawer side, panel order, table column order, text alignment and selected-row edge. Pixel comparison with the design PNGs is left to ZOD-L10-015 (D3); this is stated in the record, not hidden.

## Execution mode

Sequential, native (`executing-plans`). Steps depend on one another and conversions touch shared files; no independent work justifies subagents.

## Risks

- **R1.** The mirror test finds real bugs outside this task's named files (a screen not built with directional widgets). Fixing them is in scope (they are the task); a fix that needs a design decision stops and goes to the owner.
- **R2.** A conversion that adds a `Directionality` wrapper may alter the semantics tree or focus order at the L-7 sites; the existing semantics tests for those widgets must stay green, otherwise raise to the owner (D2).
- **R3.** Scanner heuristics on Dart source are approximate; mitigated by fixture tests and by the mirror test, which catches what the scanner misses.
- **R4.** Memory: the Flutter suites are run one package at a time.

## Open decisions

- None. D2 was decided by the owner on 2026-12-31 (wrap in an LTR island).

## Plan review

### Round 1 (verdict: needs user decision, now resolved)

- **C1 (Critical)** D2's "identical result" is false for the select field, text field and square cell number (the `Align` is not under a forced LTR `Directionality`): **applied**; D2 rewritten per site, plus step 4 red tests.
- **I1** allow-list schema inconsistent: **applied** (D5: closed reasons, counts, `square_axis_frame.dart` named).
- **I2** mirror harness could pass vacuously: **applied** (probe list of direction-sensitive children, asymmetric mutation check).
- **I3** scanner gaps: **applied** (`Offset` and MediaQuery dropped, D6, multi-line fixtures, `Rect.fromLTRB` fixture, count 21).
- **I4** no commands or commit steps, red repo-wide guard: **applied** (exact commands, pinned SDK by path, repo-scan test lands with its conversions, commit per step).
- **I5** overlap with ZOD-L10-005 and L10-015: **applied** (D3).
- **M1** reuse of existing he tests: **applied** (D7). **M2** real documentation target: **applied** (PROGRESS Architecture Conventions). **M3** this record.
- **N1 (needs user decision):** the owner chose "wrap in LTR island" on 2026-12-31; recorded as D2.

### Round 2 (verdict: approve after corrections; focused on the revision)

- **I1** wrapper only on the `widget.ltr` branch: **applied** (D2, step 4). **I2** `TextAlign.right` branch: **applied** (D2, step 4). **I3** stale acceptance mapping: **applied**.
- **M1** step 4 renamed, mutation proof described: **applied**. **M2** MediaQuery clause in Review Focus: **applied** (removed where present). **M3** skipped screens, no red commits: **applied**. **M4** `FittedBox` site named: **applied**.
- No Critical findings, no open items, nothing needing a user decision.

## Implementation record

- **Audit baseline (step 2, before any conversion):** 37 uses in 18 production files: `fromLTRB` x21 (about, saved squares, settings, square, wheel screens, export view, square cell details, scroller, dialog, toast host); `only(left/right)` in the square legend; `Alignment.centerLeft` in the select field, text field and cell number; `TextAlign.left/right` in about_gann_panel and the cell details row; `Positioned(left/right)` x4 in the square axis frame and x1 in the crossing fade.
- **Correction to R2 and the reviewer's grep:** five screens read system insets (`padding.left`/`padding.right` from `MediaQuery.paddingOf`). They are physical by nature, so they became `padding.copyWith(top: 0)` rather than `fromSTEB`, which would have swapped a cut-out's side in Hebrew.
- **Deviation from the Design section:** the wheel drawing sits in a panel that moves to the other side in Hebrew, so its probe is `exact` (it mirrors with the panel) plus an assertion that the drawing's own `Directionality` stays ltr, not an "unchanged rect". The square probe is the scroller viewport, not the board, which is wider than the screen. The vertical position is not compared (heights follow translated text).
- **Mutation record:** step 3: forcing ltr at `settings_row.dart:302` (an asymmetric, direction-dependent layout) failed the `first row label` probe at 834 and 1440; step 4: a plain `centerStart` swap at `select_field:130`, `text_field:333`, `details_parts:101` failed the pinning tests. Both reverted.
- **Allow-list:** only `square_axis_frame.dart` (4 `Positioned(left/right)`, ZOD-SQR-016; the compass west and east are physical). The wheel crossing fade was converted.
- **Drawer, top bar, table, dialog, toast:** covered by their existing RTL tests in `packages/shared_ui/test/widgets` (D7); no duplicate was written. `mirror_probe.dart` is copied into three test folders (app, wheel, square), as a shared test-support package would be out of scope.
- **Known limits (Minor, not blocking):** the guard does not see `rtl ? a : b` hand-mirroring or forced `Directionality(ltr)` (for example `wheel_crossing_results.dart:225`, which works); an `Alignment(` whose first argument contains a nested comma is not flagged.

### Code review (whole branch, fresh reviewer)

No Critical findings, no regressions. **Important:** several mirror probes were symmetric and could not fail (about page, full-width panels): **applied** (start-sensitive probes for About, Saved squares, the legend, controls and details; the loose vertical check removed). **Minor:** scanner gaps (`Positioned.fromRect`, `RelativeRect.fromLTRB`, `FractionalOffset`): **applied**; stale comment in `_Row`: **applied**; PROGRESS stale: **applied**; the axis-frame allow-list entry kept (the spec names the square drawing as an exception); the duplicated probe file and the guard's blind spot: recorded.
