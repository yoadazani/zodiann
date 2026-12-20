# ZOD-UI-017: Radio List Badge That Never Squeezes the Label — Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; see D9). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** In `ZodiannRadioList`, a trailing badge ("Recommended", "Backup") keeps its natural width and never squeezes its option label. The label breaks only at word boundaries. When the label's longest word and the badge do not fit side by side, that row's badge moves below the label, aligned with the label's start edge. At 390 dp and text scale 1.0 nothing changes.

**Architecture:** Each row's content is built inside a `LayoutBuilder`. For a row with a badge, one pure decision — `badgeBeside` — compares three measured widths: the label's longest word, the badge's natural width and the room left of the dot. "Beside" keeps today's widget tree exactly (`Row[dot, gap, Expanded(label), gap, badge]`). "Below" is `Row[dot, gap, Expanded(Column(start)[label, 4 dp, badge])]`. The decision is per row and recomputed on every layout, so a change of width or text scale re-chooses it. Selection, focus, the roving tab stop, arrow keys and semantics live outside the row content and are untouched.

**Tech Stack:** Flutter 3.50.0 (pinned SDK called by path), `material_ui`, `flutter_test`, the ZOD-UI-015 golden harness.

**Spec:** `docs/development/shared-ui-design-system/ZOD-UI-017-keep-the-radio-list-badge-from-squeezing-the-option-label.md`; `design-reference/zodiann/MASTER.md` §10, §14; NFR-C2; ZOD-UI-008 (decision O1: rows touch, no gap).

## Global Constraints

- Branch `task/ZOD-UI-017-radio-badge-no-squeeze` from `main` @ `e06a9d0`. Never commit to `main`; no force-push, no `--no-verify`, no signing bypass; no merge without explicit approval.
- Sequential, in this session. Run one package's tests at a time with the pinned SDK by path (`.fvm/flutter_sdk/bin/flutter`, and `dart` for `test/architecture`); after an interruption, rerun only what did not run.
- The beside form must not change: the existing `states` and `focus` goldens of `ZodiannRadioList` stay byte-identical, and `radio_sheet_test.dart` (the pixel measurements against the design mock at 390 dp) passes unmodified.
- Row height at least 44; no gap between rows (ZOD-UI-008 O1 kept). Dot 18 dp, row padding 8 dp, dot-to-label gap `ZodiannSpace.s3` (12 dp), all unchanged.
- No new public API and no new token beyond what is named in D3: the placement is derived from geometry, not exposed.
- Device work: the owner's physical phone only, no emulator; side-by-side `com.zodiann.app.devicetest` only (`aapt dump badging` first); never touch `com.zodiann.app`; no data loss. Public repo: no device identifiers in files, commits or PR text (`-d <device id>`).
- No approval history in this plan or in `PROGRESS.md`.

## Decisions

- **D1 (per row).** Each row decides alone. The dot column stays aligned in every row, and a row with a short label keeps its badge beside it while its neighbour's badge drops. A uniform list-wide switch (as the segmented control does) is not needed: rows share no thumb.
- **D2 (the rule, measured not guessed).** Let `content = rowWidth - radioDot - s3` (the room right of the dot and its gap). Let `badgeW` be the badge's natural one-line width, `wordW` the label's longest unbreakable chunk, `gap = s3`. The badge sits **beside** the label iff `wordW + gap + badgeW <= content + 0.01`; otherwise **below**. This is the task's "label could not keep its words whole in the width the badge leaves"; it also covers "would wrap mid-word". A label that fits on one line beside the badge passes trivially (`wordW` is at most its width). A row without a badge never moves anything.
- **D2a (measurement, from the UI-016 device finding).** In a room narrower than a word, the engine reports `minIntrinsicWidth` as the width of the pieces it broke the word into (22.9 dp for an 88.2 dp word on the owner's phone). So `wordW` and `badgeW` both come from a layout **without a width limit** (`TextPainter.layout()` then `minIntrinsicWidth` / `width`). Inputs match the rendered `Text`: the same style, `Directionality`, `MediaQuery.textScalerOf` and `Localizations.maybeLocaleOf`. A private helper `_measure` lives in `zodiann_radio_list.dart`; UI-016's `SegmentLabelMeasurer` is `@visibleForTesting` and is not reused from outside its library. No cache: only badged rows measure, two small layouts each, per layout pass.
- **D2b (system fonts).** `LayoutBuilder` re-runs its builder when its widget updates or its constraints change, not when installed fonts change. The list state listens to `PaintingBinding.instance.systemFonts` and calls `setState`, as UI-016 does (listener added in `initState`, removed in `dispose`), so a font change re-chooses placement.
- **D3 (below form).** `Column(crossAxisAlignment: start, mainAxisSize: min)[label, SizedBox(height: ZodiannSpace.s1), badge]` inside the `Expanded` slot, so the badge's start edge is the label's start edge (left in English, right in Hebrew). The label gets the full `content` width and wraps only at word boundaries. The 4 dp (`s1`) gap between label and badge has no mock; it is an existing spacing token, no new constant. The badge may itself wrap at a word boundary only if it is wider than `content` (a single word wider than the whole row cannot be helped; see D4).
- **D4 (unavoidable case).** If `wordW > content` (one unbreakable chunk wider than the whole row), the label breaks inside that word and the row cannot honour the rule. None of the real labels in EN or HE reaches this at 320 dp and text scale 2.0 (Step 0 of Task 1 measures it and records it); the test for it only asserts that nothing throws and the row stays at least 44 dp.
- **D5 (dot alignment).** The dot stays vertically centred on the whole content block, as it is today for a wrapped label. No mock exists for the below form. Open item O1: whether the owner prefers the dot beside the label's first line in the below form; the golden and the device check show it before merge.
- **D6 (semantics unchanged).** Label and badge stay the same `Text` widgets, and the row's `semanticLabel` / `semanticHint` come from `ZodiannPressable` exactly as now. A test compares the semantics tree between beside and below rows for the same options.
- **D7 (expected placement in tests is computed independently).** The test oracle works the expected placement out from rendered facts (scratch unbounded `TextPainter`s for the real strings, and the known 18 + 12 dp), never by calling the widget's own helper, and states the same rule in plain arithmetic. A monotonicity property (less width or more scale never moves a badge from below back beside) and exact-boundary tests (the list width at which a given row flips, pumped one dp either side) pin the rule. This avoids the UI-016 trap where tests and implementation agreed with each other and were both wrong.
- **D8 (what "whole" means in tests).** Helper `expectEveryRowWhole(tester)`, over every row: (a) the label paragraph's `size.width >= unbounded minIntrinsicWidth - 0.5` (no mid-word break; measured with an unbounded scratch layout, the same way the widget measures, because a narrow-room reading is unreliable); (b) the badge paragraph is on one line (`size.height` equals one line of the same style) and `size.width >= unbounded width - 0.5`; (c) badge rect inside the list rect; (d) no overlap of label and badge rects; (e) row height at least 44; (f) `tester.takeException() == null`. RED proof: it fails on the unmodified widget at 320 dp / 2.0 (Task 1 Step 2).
- **D9 (execution).** Sequential: one widget, its tests, one golden case; no independent work.

## Review Focus

1. **The measurement trap (D2a):** the helper and the oracle must both read the longest word from an unbounded layout. A mutation that measures inside the narrow room must fail a test.
2. **Hebrew:** badge below aligned to the right (start) edge; Latin runs ("Swiss Ephemeris", "astronomy-engine") inside Hebrew labels; arrow keys still mirror.
3. **Live change** of width or text scale with the list mounted: placement re-chosen per row, selection and focus survive (rows are keyed by value), no exception.
4. **Mixed rows:** a list where one badged row is beside and another is below; the dot column stays aligned; a badge-less row is unaffected.
5. **The existing "a long label wraps" test (width 170)** asserts the old beside placement and must be rewritten, strictly (D8), not loosened.

## File Structure

| Path | Responsibility |
|---|---|
| `packages/shared_ui/lib/src/widgets/zodiann_radio_list.dart` | Modify: per-row `LayoutBuilder`, `_measure`, below form, fonts listener, class doc |
| `packages/shared_ui/test/widgets/radio_badge_layout_test.dart` | Create: placement matrix, whole-row helper, below-form geometry, RTL, live change, interaction and semantics in the below form |
| `packages/shared_ui/test/widgets/radio_list_test.dart` | Modify: rewrite `'a long label wraps, the row grows, nothing overflows'` (line ~842) for the new rule; the other tests stay |
| `packages/shared_ui/test/goldens/specs/inputs_specs.dart` | Modify: add case `badge_below` to `radioListSpec` |
| `packages/shared_ui/test/goldens/images/ZodiannRadioList/*`, `MANIFEST.sha256`, `UPDATES.md` | Add 4 PNGs (1 case x 4 combos), manifest and log entry, via `tool/goldens/update.dart` only |
| `docs/development/...ZOD-UI-017...md`, `docs/development/TASKS.md`, `docs/PROGRESS.md`, this plan | Status, evidence, verification record |

No consumer outside `shared_ui` builds a `ZodiannRadioList` yet (ZOD-SET-006 will), so Task 4 runs the other packages as a regression check only.

## Task 1: Failing tests, then the placement rule and the below form

**Files:** create `radio_badge_layout_test.dart`; modify `zodiann_radio_list.dart`, `radio_list_test.dart`.

**Interfaces:** produces a private `_measure` and the below form; tests consume the real options from `radio_sheet_test.dart` (EN: "Swiss Ephemeris, data files" + "Recommended", "Swiss Ephemeris, built-in (Moshier)", "astronomy-engine" + "Backup"; HE: "Swiss Ephemeris, קובצי נתונים" + "מומלץ", "Swiss Ephemeris, מובנה (Moshier)", "astronomy-engine" + "גיבוי"), copied into the new file (a test file does not import another test's constants), using the existing `pumpInApp`-style harness and `loadBundledFonts`.

- [ ] **Step 0: Measure.** With a scratch widget test (not committed) print, for every real option row, `wordW`, `badgeW` and the placement the rule gives, for list widths {270, 320, 390} x scale {1.0, 1.5, 2.0} x EN/HE. 270 stands for a 320 dp screen minus the Settings panel's side padding; read the real padding from `ZodiannSpace` and the ZOD-SET-001 panel layout and use that number if it differs. Record the table under "Measured placement table" in this plan. The tests and the golden take their widths and expected placements from it. If no real row goes below at 320 / 2.0, say so and use a named synthetic label for the golden only.
- [ ] **Step 1: Write failing tests** in `radio_badge_layout_test.dart`:
  - `'beside at 390 dp and text scale 1.0 for every real row, EN and HE'` (badge right of the label in LTR, left in RTL; widget tree has the badge as a direct `Row` child, as today).
  - `'every row is whole at every scale and width, EN and HE'`: loop the table; `expectEveryRowWhole` (D8) and `placement == oracle` (D7) for each row.
  - `'below: the badge is under the label, start-aligned, 4 dp apart'` (LTR: `badge.left == label.left`; RTL: `badge.right == label.right`; `badge.top - label.bottom == 4`; row height `== 8 + label + 4 + badge + 8` and at least 44; dot centred on the block).
  - `'boundary: one dp either side of the flip width'` for one EN and one HE row (below at `flip - 1`, beside at `flip`), flip width computed from scratch unbounded measurements.
  - `'monotonic: less room never moves a badge back beside'` over the table, per row.
  - `'mixed rows: one badge beside, one below, dots aligned, a row without a badge unchanged'`.
  - `'a word wider than the row throws nothing and keeps the row at least 44'` (D4; a synthetic 30-character word at 120 dp).
  - `'semantics are the same beside and below'` (label, hint = badge, checked, radioGroup).
  - `'tap, Enter, Space and arrow keys work with every badge below; arrows wrap and mirror in Hebrew'` (320 dp, scale 2.0).
  - `'a width or scale change re-chooses per row; selection and focus survive'` (390/1.0 → 320/2.0 → 390/1.0, same `FocusNode`, same selected value, same dot `State`).
  - `'a system fonts change re-chooses'` (notify `PaintingBinding.instance.systemFonts` with a placement-relevant change faked by a scaler change is not enough; assert only that the listener rebuilds: pump, `systemFonts.notifyListeners()` is protected, so assert via a `LayoutBuilder` rebuild count using the test binding's `handleSystemFontsChanged`-equivalent; if the binding exposes no way, drop this test and keep D2b covered by the review).
  In `radio_list_test.dart` replace `'a long label wraps, the row grows, nothing overflows'` (width 170) with the rule's outcome: no exception, whole words (D8a), row taller than 44, badge whole and not overlapping the label.
- [ ] **Step 2: Run** `flutter test test/widgets/radio_badge_layout_test.dart test/widgets/radio_list_test.dart` in `packages/shared_ui`. Expected: the 320 / 2.0 whole-row test, the below-geometry test, the boundary, mixed-rows, interaction and live-change tests FAIL (mid-word breaks, badge beside); the 390 / 1.0 test and semantics test PASS. Confirm the 320 / 2.0 failure message names a broken word or a cut badge, i.e. the helper detects the defect the owner saw ("Swi / ss / Eph / em / eris").
- [ ] **Step 3: Implement** `_measure`, the per-row `LayoutBuilder` with the D2 rule, the D3 below form (beside stays byte-for-byte today's tree) and the D2b listener.
- [ ] **Step 4: Run** the two test files plus `radio_sheet_test.dart`. Expected: PASS, with the sheet measurements unmodified. Mutation checks, each must fail a test: measure `wordW` inside the narrow room; drop the `gap` from the rule; always beside; always below; align the below badge to the wrong edge in RTL.
- [ ] **Step 5: Commit** `feat(ZOD-UI-017): keep the radio badge from squeezing the label`.

## Task 2: Golden spec

**Files:** modify `inputs_specs.dart`; generated PNGs, manifest, log.

- [ ] **Step 1:** add case `badge_below` to `radioListSpec`: a list at the table's below width, text scale 2.0 applied by wrapping the build in a `MediaQuery`, with the real EN or HE option set chosen from the case's language (check the `combo` field names in `golden_harness.dart` first). The existing `states` and `focus` cases are untouched. Run `golden_coverage_guard_test.dart` and the runner: expected FAIL (missing goldens).
- [ ] **Step 2:** generate only these with `dart run tool/goldens/update.dart --reason "ZOD-UI-017 badge below case" --only ZodiannRadioList --flutter <pinned flutter.bat>` in `packages/shared_ui` (Windows host, `docs/ui-goldens.md`). `states` and `focus` must report no change.
- [ ] **Step 3:** inspect the 4 new PNGs (dark and light, EN and HE: RTL mirrored, badge start-aligned, no clipping, dark differs from light, EN from HE). Run the `shared_ui` golden tests and `dart test test/architecture` (manifest). `git status` shows only added PNGs, manifest and log.
- [ ] **Step 4: Commit** `test(ZOD-UI-017): add the badge-below golden of the radio list`.

## Task 3: Regression

- [ ] **Step 1:** grep the tests of every package for assertions about the radio row's tree or the badge position (`ZodiannRadioList`, `Recommended`, `radio-dot`); none outside `shared_ui/test` is expected.
- [ ] **Step 2:** one package at a time: full `packages/shared_ui` tests, then `packages/feature_wheel`, `packages/feature_square`, `apps/astro_mobile`, then `dart test test/architecture` at the root; `dart format --set-exit-if-changed` and `flutter analyze` on `shared_ui`. A golden elsewhere changes only through the update tool, with a log entry; a test is never loosened. Expected: PASS.
- [ ] **Step 3:** update the `ZodiannRadioList` class doc (the badge "on the end edge" becomes: beside the label when the label's words fit, otherwise below it, start-aligned).

## Task 4: Review, device check, documentation

- [ ] **Step 1:** whole-branch independent review by a fresh reviewer (`requesting-code-review`); fix Critical and Important findings test-first.
- [ ] **Step 2:** device check on the owner's Galaxy A51 at about 320 dp (density 540), text scale 2.0, EN and HE: a throwaway `apps/astro_mobile/tool/ui017_preview.dart` (not committed) showing the real option set, built as the side-by-side `com.zodiann.app.devicetest` (`flutter build apk --debug -PzodiannDeviceTest=true`; `aapt dump badging` shows that package before `adb install`), screenshots, then restore font scale, density and locale. Record results without device identifiers; claim no iOS, tablet or screen-reader verification. The owner confirms the below look (O1).
- [ ] **Step 3:** after verification set the task Status and `TASKS.md` row to Done, tick the criteria with evidence (commands, results, commit), update `PROGRESS.md` (Current Task, Verification, Git State, Next Recommended Task). Commit `docs(ZOD-UI-017): record the implementation and verification`; push; open the PR; record the PR link in a follow-up commit.

## Open items for the owner

- **O1:** the dot position in the below form (D5) and the 4 dp label-to-badge gap (D3) have no mock; both are shown in the golden and on the phone before merge.

## Measured placement table

(Filled in by Task 1 Step 0.)

## Self-review

- Spec coverage: criterion 1 (Task 1 beside tests, untouched `states`/`focus` goldens, unmodified `radio_sheet_test.dart`), 2 (the whole-row matrix at 320, 2.0, EN and HE, plus 44 dp), 3 (below-geometry test), 4 (interaction, semantics, arrow tests), 5 (matrix at scales 1.0, 1.5, 2.0 and widths 320, 390, plus the golden), 6 (Task 4 Step 2).
- Placeholder scan: the one unfilled part is the measured table, by design (Step 0 produces it).
- Consistency: the rule in D2, the oracle in D7 and the helper in D8 use the same three widths; D2a and D8a both read the longest word from an unbounded layout.

## Plan review

(Filled in by the plan-review cycle.)
