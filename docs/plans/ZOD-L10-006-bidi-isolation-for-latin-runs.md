# ZOD-L10-006 Bidi Isolation for Latin Runs Inside Hebrew Text Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential) to implement this plan task by task. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Every Latin-script run and every date, time and offset that sits inside Hebrew text is drawn as its own left-to-right unit, so mixed text never scrambles (L-7, MASTER.md §13), and a test keeps it that way.

**Architecture:** One helper in `shared_ui` (`BidiIsolate`) replaces the five private copies of `_ltr`/`_isolated` that already exist and adds a run finder for static Hebrew sentences. Isolation happens **at render time**, at the widget that draws the string, never in the ARB files and never in `ZodiannLocalizations` itself: the localized Excel export and the kit-exact copy tests read the same strings, and an isolate mark inside a spreadsheet cell is a defect. A sweep over the app's Hebrew screens, with a probe that reads the drawn text and the laid-out glyph positions, finds the sites test-first and stays as the guard.

**Tech Stack:** Flutter 3.50.0 widget tests, `RenderParagraph.getBoxesForSelection`, `shared_ui` (helper), `flutter_riverpod`, bundled fonts.

**Spec:** `assets/zodiann-specification.md` L-7 (line 573); `design-reference/zodiann/MASTER.md` §13 "Isolation"; task file `docs/development/localization/ZOD-L10-006-implement-bidi-isolation-for-latin-runs-inside-hebrew-text.md`; the closing criterion of `docs/development/about/ZOD-ABT-002-build-the-computation-sources-table.md`.

## Global Constraints

- L-7: "Numbers, dates and Latin-script names stay left to right even inside Hebrew text, and they must be isolated in terms of direction to prevent scrambled order in mixed text."
- MASTER §13: wrap every Latin run in a direction isolate (FSI/PDI); a date and time stay LTR as **one** unit (`22.11.26  07:36`); **never** force LTR on a string that also contains Hebrew words.
- Isolate at render time, not in `app_he.arb` or `app_en.arb`: `about_sources_copy_test.dart` and the other copy tests stay valid, and `shared_export_xlsx` keeps reading clean strings (ZOD-ABT-002 Notes, ZOD-ABT-003 Notes).
- English is unchanged **at every site**: a site that is gated on right to left today (the saved row's date-time) stays gated; a site that wraps unconditionally today (the legend's angle list, the wheel's zone label, the Language and region panel's zone) stays unconditional, and its English tests keep their expectations (D6). The new sites (the About cells and the other static sentences) use the gated helpers, so their English text carries no mark. `BidiIsolate.value` is unconditional (D2).
- `flutter` in a command below means the pinned SDK by path, `"$HOME/fvm/versions/3.50.0/bin/flutter"`.
- Use only logical layout properties and no hand-set `Directionality` to simulate Hebrew; Hebrew is driven by `Locale('he')` through the app's own delegates (as in ZOD-L10-004 and ZOD-L10-005).
- Do not weaken the ZOD-L10-004 mirror tests, the ZOD-L10-005 digit-order sweeps or the ZOD-L10-010 date guard.
- Digit script (ZOD-L10-012) and the screenshot suite (ZOD-L10-015) are out of scope.
- Low-memory rule: run one package at a time, `--concurrency=2`; after an interruption rerun only what is left. Pinned SDK by path: `"$HOME/fvm/versions/3.50.0/bin/flutter"`, not `fvm.bat` (the launcher swallows exit codes; read pass or fail from the counts).
- Public repo: no device identifiers in any file (write `-d <device id>`).

## Findings from planning (2026-12-31 to 2027-01-01)

- **Five private copies of the same wrapper exist** and are all left-to-right isolates (U+2066/U+2069): `square_legend.dart:180` (angle lists), `wheel_time_zone_label.dart:26`, `language_region_panel.dart:35` (each also holds the same `_unbreakable` word-joiner helper), `saved_square_row.dart:428` (a date and time, gated on RTL), `about_licenses_panel.dart:29` (three Latin runs of one sentence, by `replaceFirst`). `saved_squares_screen.dart:77` wraps a saved name in a first-strong isolate (U+2068). None is shared.
- **Static Hebrew strings that hold a Latin run** (from `app_he.arb`, by scan): `aboutSourceSwissName` (`Swiss Ephemeris, קובצי JPL`), `aboutMethodTimeValue` (`UTC`, `ΔT`), `aboutLicensesSwissNote`, `aboutNotAdviceText` (`Zodiann`), `actionExportMenuXlsx`, `crossingsExportXlsx` (`Excel`), `actionExportMenuImagePng` (`PNG`), `actionExportMenuPdf` (`PDF`), `deltaTForecastBanner` (`ΔT`), `settingsDataExportHint` (`JSON`), `settingsDataImportNotABackup`, `…NewerVersion`, `…TooManySquares` (`Zodiann`), `settingsDataImportTooLarge` (`MB`), `squareLegendAngleRule` (`i`, `k`). The three other source names (`Moshier`, `astronomy-engine`, `JPL Horizons`) are Latin-only cells.
- **Strings whose placeholders carry Latin text or a date at run time:** the time-zone name and offset (`settingsTimeZoneValue*`, `wheelTimeZoneDevice*`), dates and date-times in examples, ranges and errors (`wheelTimeErrorFormat`, `crossingsError*`, `squareAnchorError*`, `rangeOutsideSupported`, `squareShowTodayTooFar`, `savedAnchorMeta`, `aboutBuildDate`), the version (`drawerVersion`, `aboutVersion`), a file name (`exportPreparing`, `exportSaved`) and a saved square's name (`savedRename`, `savedDelete`, `savedMore`, `savedDeleteDialogTitle`). The exact set that is drawn without isolation is found by Task 2's sweep, not assumed here.
- **The localized Excel export reads the same strings** (`ZodiannLocalizations`). Isolating in the localization layer would put U+2066 to U+2069 in spreadsheet cells. This is why the mechanism is render-time.
- The ZOD-L10-005 probe (`test/support/digit_order_probe.dart`, three byte-identical copies) reads `RenderParagraph.text.toPlainText(includeSemanticsLabels: false)` and `getBoxesForSelection`; this plan's probe works the same way.

## Review Focus

- A Latin run at the **start** of a Hebrew line or cell (`(ΔT)` drawn with its parenthesis on the wrong side; `Swiss Ephemeris, קובצי JPL` with the comma in the wrong place). Pinned in Tasks 1 and 3.
- A Latin run **followed by punctuation** (`PNG)`, `Excel.`, `JSON` at the end of a sentence) and **joined to a Hebrew prefix** by a hyphen (`ל-Excel`, `מ-Zodiann`): the hyphen and the prefix stay outside the isolate. Pinned in Task 1.
- A **saved square name that is Hebrew, Latin, or both** ("Gann 2026 ריבוע"): it must not be forced left to right (MASTER §13). Pinned in Task 4.
- A **zone name that is long** (`America/Argentina/ComodRivadavia`) in a narrow Hebrew line: one unbreakable unit, never split at a slash. Pinned in Task 4 by moving the existing test.
- A date and time that wrap: a date-time is one unit, and a line-aware order check (the ZOD-L10-005 way) passes. Pinned in Task 4.
- **The export stays clean:** no U+2066 to U+2069 in any cell of a Hebrew export. Pinned in Task 5.
- **English unchanged**: the same screens in `en` draw no isolate marks other than the saved-name one. Pinned in Task 2.

## Decisions

- **D1 (mechanism).** Render-time helper in `shared_ui`, called by the widget that draws the text. Rejected: (a) isolating in the ARB strings (breaks the kit-exact copy tests, and the export would carry marks); (b) wrapping `ZodiannLocalizations` in a forwarding delegate (the same export problem, and it hides the call sites from the reader); (c) a `Text` subclass used app-wide (a very large edit for strings that mostly hold no Latin run).
- **D2 (which isolate).** Per the task and MASTER §13, a run of **unknown direction** (a saved name, a file name) is wrapped in a first-strong isolate (U+2068 … U+2069): Hebrew stays right to left, Latin left to right, so it is never forced. A **known left-to-right unit** (a Latin literal, a date, a time, an offset, a number list) uses a left-to-right isolate (U+2066 … U+2069), as the existing code does. `BidiIsolate.value` wraps unconditionally (a Hebrew name in an English sentence needs it too; the saved-name site already does); the others wrap only when the ambient direction is right to left.
- **D3 (what counts as a Latin run).** A Latin word (letters `A–Z`, `a–z` and `Δ`, with digits after the first letter), plus the words joined to it by a single space, `.`, `/`, `_`, `-` or `+` that is followed directly by a letter or digit. So `Swiss Ephemeris`, `Asia/Jerusalem`, `github.com/yoadazani/zodiann`, `GNU Affero General Public License`, `UTC+2`, `ΔT`, `MB`. A hyphen **after Hebrew** (`ל-Excel`) is not a joiner, so the prefix stays outside. A word joiner (U+2060) belongs to a run. A match that lies **inside an open isolate** (tracked by depth between U+2066/U+2068 and U+2069, not by the previous character) is left alone (idempotent), so `latinRuns(zoneName(...))` and `⁦Swiss, JPL⁩` come back unchanged. Digits alone are not a run: numbers are ZOD-L10-005's.
- **D4 (the formula sentence).** `squareLegendAngleRule` holds `i` and `k` inside a Hebrew sentence next to `45° × i ÷ k`. The Gann formula block never mirrors (L-6), so the expression is isolated as **one** left-to-right unit with `BidiIsolate.ltrSpan(context, text, RegExp(r'(?<== )[^,]+'))` (the text between `= ` and the first comma), and **then** `latinRuns` wraps the later `k` and `ו-i` (the prefix hyphen stays outside). Test: the exact expected Hebrew string. **Confirmed by the owner (one unit).**
- **D6 (English at the existing sites).** The zone label, the Language and region panel's zone and the legend's angle list wrap in English today and their tests pin it (`wheel_time_zone_label_test.dart`, the panel's `_visible` helper, `square_legend_test.dart`). They move to `ltrAlways` and `zoneNameAlways`, with the same output, so those tests stay as they are. Task 2's English sweep allows exactly these marks and the saved-name isolate, and no others.
- **D7 (a date-time never wraps; criterion 2).** The task's second criterion reads "never splits across a line". An isolate does not stop a break at the space, so a date-time drawn in Hebrew text goes through `BidiIsolate.unit` (no-break spaces inside the isolate). The drawn string differs from the copy by those spaces only; the test at 390 px pins that a long Hebrew sentence with a date-time does not overflow. **Confirmed by the owner (B: never wraps).**
- **D5 (the probe).** A run is isolated when the character before it is U+2066 or U+2068, the one after is U+2069, and the run's glyph boxes read left to right with no other character's box between them. A paragraph with no Hebrew letter is skipped (an English screen has nothing to isolate). A defect the probe finds is fixed at the widget, test-first.

---

### Task 1: The `BidiIsolate` helper

**Files:**
- Create: `packages/shared_ui/lib/src/l10n/bidi_isolate.dart`
- Modify: `packages/shared_ui/lib/shared_ui.dart` (export it, where `date_format_rule.dart` is exported)
- Test: `packages/shared_ui/test/l10n/bidi_isolate_test.dart`

**Interfaces:**
- Produces (all static on `abstract final class BidiIsolate`):
  - `static const String lri = '\u2066', fsi = '\u2068', pdi = '\u2069';`
  - `static String value(String text)` → `fsi + text + pdi`, always (D2).
  - `static String ltr(BuildContext context, String text)` → `lri + text + pdi` when `Directionality.of(context) == TextDirection.rtl`, else `text`.
  - `static String latinRuns(BuildContext context, String text)` → `text` with each Latin run (D3) wrapped as `ltr` does, same gating; idempotent.
  - `static String zoneName(BuildContext context, String name)` → `ltr` of `name` with a word joiner (U+2060) after each `/`.
  - Unconditional variants, for the three sites that wrap in English today (D6): `static String ltrAlways(String text)` and `static String zoneNameAlways(String name)`, the same output as `ltr` and `zoneName` in a right-to-left context.
  - `static String ltrSpan(BuildContext context, String text, Pattern span)` → `text` with the first match of `span` wrapped as `ltr` does (D4); unchanged when nothing matches.
  - `static String unit(BuildContext context, String text)` → `ltr` of `text` with each space inside it replaced by a no-break space (U+00A0), so a date-time never wraps (D7).
  - `static List<String> findRuns(String text)` → the runs D3 finds, in order (for the probe and the tests).

- [ ] **Step 1: Write the failing tests.** Pump a `Directionality(rtl)` and a `Directionality(ltr)` harness and pin, with the exact strings: `latinRuns` on `Swiss Ephemeris, קובצי JPL` gives `⁦Swiss Ephemeris⁩, קובצי ⁦JPL⁩`; on `ייצוא ל-Excel` gives `ייצוא ל-⁦Excel⁩`; on `ייצוא תמונה (PNG)` gives `ייצוא תמונה (⁦PNG⁩)`; on `זמן ארצי (ΔT)` wraps `ΔT` only; on `Asia/Jerusalem (UTC+2)` wraps `Asia/Jerusalem` and `UTC+2` as two runs; on `github.com/yoadazani/zodiann` one run; on `שלום 12` no change; on an already isolated string no change (idempotent); on an empty string the empty string; in `ltr` (English) the text unchanged for every function except `value`. `zoneName(rtl, 'America/Argentina/ComodRivadavia')` has U+2060 after each slash and one isolate pair. `findRuns` returns the runs of the strings above.
  Also: `latinRuns(rtl, zoneName(rtl, 'Asia/Jerusalem'))` and `latinRuns(rtl, '⁦Swiss, JPL⁩')` come back unchanged; `unit(rtl, '12.8.2026 00:00')` and `unit(rtl, '22.11.26  07:36')` hold no ordinary space; `ltrSpan` on the D4 sentence gives the exact expected string; `ltrAlways` and `zoneNameAlways` equal `ltr` and `zoneName` in a right-to-left context and wrap in a left-to-right one.
- [ ] **Step 2: Run** `flutter test test/l10n/bidi_isolate_test.dart` in `packages/shared_ui`. Expected: FAIL (`BidiIsolate` not defined).
- [ ] **Step 3: Implement** the class in `bidi_isolate.dart` with one `RegExp` for D3 (a Latin word, then any number of joiner-and-word pairs, U+2060 included); wrap by `replaceAllMapped`, skipping a match inside an open isolate (depth tracking, D3).
- [ ] **Step 4: Run** the test again. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-L10-006): the BidiIsolate helper`.

### Task 2: The sweep and its probe (finds the sites)

**Files:**
- Create: `apps/astro_mobile/test/support/latin_isolation_probe.dart`, `packages/feature_wheel/test/support/latin_isolation_probe.dart`, `packages/feature_square/test/support/latin_isolation_probe.dart` (byte-identical, each naming the other two, as the digit-order probe does; a package cannot import another's `test/`)
- Create: `apps/astro_mobile/test/localization/latin_isolation_sweep_test.dart`, `packages/feature_wheel/test/layout/latin_isolation_sweep_test.dart`, `packages/feature_square/test/layout/latin_isolation_sweep_test.dart`

**Interfaces:**
- Consumes: `BidiIsolate.findRuns` (Task 1), the screen harnesses the three `digit_order_sweep_test.dart` files already use (`page_harness.dart`, `fake_square_store.dart`, the wheel and square screen pumps).
- Produces: `LatinIsolationReport scanLatinIsolation(WidgetTester tester)` with `int runs`, `List<String> unisolated` (each as `"<run>" in "<paragraph>"`) and `List<String> scrambled` (D5's glyph check), and `Set<String> kinds` (`name`, `zone`, `unit`, `word`, for the floor assertions). The probe recognises a `unit` by a date shape `\d+\.\d+\.\d+` or a time shape `\d:\d\d` that must sit inside an isolate; no-break spaces count as part of the unit. It checks order, not wrapping.

- [ ] **Step 1: Write the probe and one control test per package:** a bare `Text('שמש (ΔT)')` in a right-to-left paragraph reports `ΔT` as unisolated; the same text with `BidiIsolate.latinRuns` reports none; a paragraph with no Hebrew letter is skipped.
- [ ] **Step 2: Write the sweeps.** The same screens and widths as the digit-order sweeps (saved squares, settings, about at 390 and 1440; the wheel screen; the square screen with its legend and details), in `he`, each asserting `unisolated` and `scrambled` are empty **and** a floor on `runs` (a sweep that finds no runs passes vacuously); the about sweep asserts `Swiss Ephemeris`, `JPL Horizons`, `ΔT` are among the runs read. Add one English sweep of the same screens asserting the drawn text holds no U+2066 to U+2069 except the saved-name isolate and the three D6 sites (the legend's angle list, the wheel zone label, the Language and region zone). The probe treats U+2060 as part of a run (D3) and reads only `RenderParagraph` text; tooltips and `Semantics` labels are not read (see Risks).
- [ ] **Step 3: Run each package's sweep** (`flutter test --concurrency=2 test/...`). Expected: FAIL, listing the unisolated runs. **Record the list in the plan's `## Findings from the sweep` (added in this step): it is the binding work list for Tasks 3 and 4** (any site the list names must be fixed or named in a `skip` with the reason).
- [ ] **Step 4: Commit** `test(ZOD-L10-006): the Latin-run isolation sweep and its probe (failing)`. The commit is red by design, on the task branch; the sweeps go green in Task 4.

### Task 3: Static Hebrew sentences

**Files:**
- Modify: `apps/astro_mobile/lib/src/about/about_table_panel.dart` (isolate each cell), `about_licenses_panel.dart` (replace `_isolated`/`_latinRuns` by the helper), `about_not_advice*` widget, the export menus (`actionExportMenu*`, `crossingsExportXlsx`), the ΔT banner, the settings data messages and hint; `packages/feature_square/lib/src/legend/square_legend.dart` (`_isolated`, and D4)
- Modify: the comment blocks in `about_sources_panel.dart`, `about_method_panel.dart`, `about_table_panel.dart` that say isolation "is ZOD-L10-006's job"
- Test: the existing widget tests for those widgets, plus the Task 2 sweeps

**Interfaces:**
- Consumes: `BidiIsolate.latinRuns(context, text)`, `BidiIsolate.ltr(context, text)`.

- [ ] **Step 1: Write the failing test for each site the sweep listed** (drawn text of the widget, in `he`, equals the expected isolated string; in `en` equals the ARB string). For the About sources table: the first cell draws `⁦Swiss Ephemeris⁩, קובצי ⁦JPL⁩` and the other three names draw as one isolate each; for the Time row, `UTC` and `ΔT` each isolated. D4: the legend rule draws `45° × i ÷ k` as one unit.
- [ ] **Step 2: Run** them. Expected: FAIL.
- [ ] **Step 3: Apply `BidiIsolate.latinRuns` at the drawing widget** (`Text(BidiIsolate.latinRuns(context, cell))`), delete the private copies, update the stale comments. Do not change any ARB string.
- [ ] **Step 4: Run** the touched widget tests: PASS. Run the Task 2 sweeps: their remaining failures are exactly the Task 4 sites (the full sweep passes only at Task 4 Step 4). Existing tests that find a Hebrew string by `find.text` against the raw ARB value are updated to read the drawn text through a small `drawnText` helper in the same test, not loosened to a substring.
- [ ] **Step 5: Commit** `fix(ZOD-L10-006): isolate the Latin runs in Hebrew sentences`.

### Task 4: Dynamic values (names, zones, dates, file names)

**Files:**
- Modify: `packages/feature_wheel/lib/src/time/wheel_time_zone_label.dart`, `apps/astro_mobile/lib/src/settings/language_region_panel.dart` (drop `_ltr` and `_unbreakable` for `BidiIsolate.zoneName` and `ltr`), `apps/astro_mobile/lib/src/saved/saved_square_row.dart` (`_isolated` → `BidiIsolate.ltr`), `saved_squares_screen.dart` (the name isolate → `BidiIsolate.value`), the export toast (`export_controller.dart`: the file name), and every other site in Task 2's list that draws a date, a range, an example, a version or a name
- Test: the existing tests of those widgets, moved to the helper, plus the Task 2 sweeps

**Interfaces:**
- Consumes: `BidiIsolate.value`, `ltr`, `zoneName`; `DateFormatRule.of(context)` (ZOD-L10-010) for the text to isolate, unchanged.

- [ ] **Step 1: Write the failing tests:** a Hebrew saved name (`ריבוע שלי`), a Latin one (`Gann 2026`) and a mixed one (`Gann 2026 ריבוע`) each stay inside one first-strong isolate and keep the quotes of `savedDeleteDialogTitle` on their sides; the long zone name is one unit; a date-time (`12.8.2026 00:00`, and one two-space case) in the saved row and in the wheel time-error example is drawn by `BidiIsolate.unit` (one isolate with no-break spaces; the copy string `savedAnchorText` is unchanged and still holds an ordinary space) with the date before the time on screen; the export toast draws the file name as one isolate; the range error draws its two dates each as a unit. **Also:** a date-time in a Hebrew sentence at 390 px wide, beside a long Hebrew sentence, has its date and its time on the same line (their boxes from `getBoxesForSelection` have equal `top`) and does not overflow (D7). **Update** `apps/astro_mobile/test/saved/saved_square_row_test.dart:158` to expect `עוגן \u206612.8.2026\u00A000:00\u2069`, and every other Hebrew date-time assertion found by grepping `\u2066` in `test/` the same way.
- [ ] **Step 2: Run** them. Expected: FAIL for the new sites; the moved tests keep their old assertions except those that pin a date-time's space (D7).
- [ ] **Step 3: Replace the five private wrappers and apply the helper** at each remaining site the sweep lists. Keep the existing behaviour exactly (D6): the three unconditional sites use `ltrAlways` and `zoneNameAlways`, the saved row stays gated (`unit`).
- [ ] **Step 4: Run** `apps/astro_mobile`, then `feature_wheel`, then `feature_square`, then `shared_ui` with `flutter test --concurrency=2`, one at a time; all three Task 2 sweeps must pass. Expected: exit 0, counts recorded.
- [ ] **Step 5: Commit** `fix(ZOD-L10-006): isolate the names, zones, dates and file names in Hebrew text`.

### Task 5: The export stays clean, and a guard against a new private wrapper

**Files:**
- Test: `packages/shared_export_xlsx/test/export/no_isolate_marks_test.dart` (or the existing localized-export test file, if it already builds a Hebrew workbook; read it first)
- Test: `apps/astro_mobile/test/architecture/bidi_isolate_source_test.dart`

- [ ] **Step 1: Write the tests.** (a) A Hebrew workbook built by the localized export has no U+2066 to U+2069 in any cell, sheet name, header or note. (b) Scan `lib/**.dart` of `apps/astro_mobile` and of `../../packages/*` (reached from `apps/astro_mobile/test`), excluding the generated `l10n/*.dart`: the patterns `\\u206[6-9]`, `0x206[6-9]` and `0x2060` appear only in `packages/shared_ui/lib/src/l10n/bidi_isolate.dart`; the scan fails listing any other file. A control test feeds the scanner a string holding each pattern.
- [ ] **Step 2: Run** them. Expected: (a) PASS (nothing reaches the export), (b) PASS after Tasks 3 and 4; if it fails, a private copy is left: remove it.
- [ ] **Step 3: Commit** `test(ZOD-L10-006): the export carries no isolate marks; one home for the marks`.

### Task 6: Verification on the host and on a phone, and the documents

**Files:**
- Modify: `docs/development/localization/ZOD-L10-006-…md` (status, ticks, notes), `docs/development/about/ZOD-ABT-002-…md` (criterion 2 ticked, status Done), `docs/development/TASKS.md`, `docs/PROGRESS.md`, this plan

- [ ] **Step 1: Host verification.** For `apps/astro_mobile`, `packages/feature_wheel`, `packages/feature_square`, `packages/shared_ui`, `packages/shared_export_xlsx`, one at a time: `flutter test --concurrency=2`, `flutter analyze`, `dart format --set-exit-if-changed .`. Record exit codes and counts, and the commit they cover.
- [ ] **Step 2: Phone check** (physical phone only; the side-by-side test app `com.zodiann.app.devicetest`; never overwrite or remove the installed app; no data loss). In Hebrew open About (the sources table, the Time row, the licenses note), the time-zone label on the wheel, Settings, a saved square with a Latin name and a Hebrew one, and an export toast. Compare each with its `design-reference/zodiann/screens/*_he_*` screenshot (`05-about-sources_desktop_he_*` and the others of the About screen). If no phone is available, say so in the record and leave criterion 1's phone clause open; do not tick it.
- [ ] **Step 3: Independent review** of the whole branch by a fresh reviewer (Section 5 step 5 of the workflow); resolve the Important findings test-first.
- [ ] **Step 4: Update the documents** after verification: tick the two task criteria on the evidence, close ZOD-ABT-002 criterion 2 (its status Done) and ZOD-ABT-003's note that the Time row is isolated, update `TASKS.md` and `PROGRESS.md` (Current Task, Completed Tasks, Verification, Git State, Next Recommended Task). Keep approval history out of the documents.
- [ ] **Step 5: Commit, push, open the PR** per the workflow (Section 8), stage only this task's files (the untracked `apps/astro_mobile/tool/ui016_preview.dart` and `ui017_preview.dart` are not this task's and stay unstaged), scan the diff for device identifiers first.

## Findings from the sweep

Task 2 run (2027-01-01), before any fix. The binding work list for Tasks 3 and 4; each line is a run the probe read in a Hebrew paragraph and found outside an isolate.

- **About (`AboutScreen`, 390 and 1440 wide):** `1.0.0` in `גרסה 1.0.0` (the version, Task 4); `Swiss Ephemeris` and `JPL` in the first source cell; `UTC` and `ΔT` in the Time row; `Zodiann` in the not-advice paragraph (Task 3).
- **Settings:** `JSON` in `קובץ JSON אחד…` (the data-export hint, Task 3). The zone row was already isolated.
- **Saved squares:** `Gann` in the row name `Gann 2026 ריבוע` (the name has no isolate, Task 4). Dates and times were already isolated.
- **Wheel (`WheelScreen`):** `ΔT` in the forecast banner (Task 3). The zone label was already isolated (its own widget test covers the zone; the wheel harness has no zone-name override).
- **Square:** `i` and `k` in the legend angle rule (Task 3, D4); the time `20:00` in `יום רביעי, 2 בדצמבר 2026, 20:00` (the details long date-time: only the time is isolated, the Hebrew date words are not forced, Task 4).
- English: About draws no mark, saved squares only the name isolate, settings only the zone (these pass now and stay).
- Not reached by these sweeps (the settings/import messages with `Zodiann` and `MB`, the export menus, the export toast, the range and example errors): covered by their own widget tests in Tasks 3 and 4, and by the phone check.

## Acceptance mapping

| Criterion | Task |
|---|---|
| 1. Every Latin run inside a Hebrew sentence (About sources, the time-zone label, and the rest) renders isolated, matching the `_he_` screenshots | 2, 3, 4 (host sweep), 6 (phone against the screenshots) |
| 2. A date/time string never splits across a line or a direction boundary | 4 (the 390 px same-line and no-overflow test, D7), 2 (the probe checks order only) |
| ZOD-ABT-002 criterion 2 | 3, 6 |

## Risks and open items

- Subagents: none. The tasks share one helper and its tests (sequential dependency), so native execution is recommended.
- The sweep can only prove what it reaches: a string drawn only by an unusual path (a dialog, a toast) is covered only if the sweep opens it. Task 2 opens the dialogs and the toast the Hebrew screens can reach; the phone check covers the rest.
- A third-party widget (the licence page, a system dialog) is not ours to isolate.
- The probe reads only `RenderParagraph` text. Tooltips, `Semantics` labels and text drawn by other means are not read; Task 2 lists any tooltip that holds a Latin run, and the phone check covers the rest.
- Owner decisions D4 (one unit) and D7 (never wraps) are confirmed.

## Execution results

All six tasks are done on the host; the phone check is done for four screens. Code head `1d92cc54`. The counts and commands are in PROGRESS, Verification.

**Rulings made during execution** (each with what it costs if wrong):

1. The mechanism (D1): one `BidiIsolate` helper plus a probe-driven audit, applied where the text is drawn. Cost: a string drawn by a path no sweep reaches stays unisolated; the architecture test and the per-site tests narrow this, the sweeps cannot prove it.
2. `DateFormatRule.shown`: a context-free, Hebrew-only wrapper for dates and times in running text, so message builders need no context. English text stays as formatted. Cost: a date built without the rule is not isolated; the date-order guard test catches a hand-built date.
3. `BidiIsolate.valueFor` gates a name's isolate on a Hebrew screen (the saved-row name), while `value` always wraps (the page title). Cost: none for users; the plan text that calls the saved-name isolate "allowed in English" is now only true of the title.
4. The export toast file name is isolated on `localeName == 'he'`, not on `Directionality`, because the controller has no context. Cost: a second gating rule; both agree on every supported locale.
5. The wheel sweep cannot override the zone name, so the zone label is covered by its own widget test, not by the sweep.
6. Some Task 3 and 4 production edits were made before their dedicated tests, because the sweeps found them first; the tests were added after and each was checked to fail on bare text.
7. "Copied text" (user-visible item 7) is not applicable: the app has no clipboard, selectable text or selection area. The backup JSON and the Excel export carry raw strings and are pinned mark-free.
8. The English allow-list stays: the zone label, the Language and region zone, the legend angle lists and the page title name.
9. Two assertions that pinned raw Hebrew strings were updated deliberately (the range and example messages now carry the isolated date).

**Independent review (one fresh reviewer, round 1 of 2).** No Critical. One Important, fixed test-first in spirit: the no-wrap claim was only checked in a 260 px box with the test font; it is now also checked on the real saved rows at 390 px with the bundled fonts at text scale 1, 2 and 3 (`latin_isolation_dynamic_test.dart`). No second round was needed.

**Deferred minors** (not fixed, not decided by the owner):

- The probe's `scrambled` check cannot fail for word runs (the bidi algorithm draws Latin letters in order) and has no control test; the isolate-depth check is the real guard.
- The probe would accept a whole Hebrew sentence wrapped in an LTR isolate; `ltrSpan`'s `[^,]+` on the legend rule is pinned only by the exact string test.
- Sweep floors are weaker than planned: the About sweep asserts a run count, not the named runs; the square sweep does not assert a date-time `unit`; the wheel sweep does not open the crossings results; there is no English sweep in the wheel and Square packages; one English allow-list test is nearly empty.
- Only `latinRuns` is idempotent; `value`, `ltr`, `unit`, `zoneName` and `ltrSpan` nest if applied twice (no call site does).
- The Latin-run expression is ASCII-only and splits tokens that start with a digit (`2D`, `17x17`) and `UTC+5:30`; none is reached by a current string.
- The toast file name uses an LTR isolate where decision D2 says a first-strong one; harmless because the name is always Latin.
- Isolate marks now reach the Square cell semantics labels (through `shown`); harmless for screen readers, not stated in the plan.
- The architecture scan does not cover `packages/ephemeris_*`; the Hebrew crossings workbook has no mark-free test (clean by construction).
- Two assertions are looser than they could be (`rtl_mirror_test` accepts a bare or isolated `A`; `about_sources_panel_test` uses `textContaining`).

**Phone check, completed:** the Saved squares list and the export toast were checked on the phone in a second run (`integration_test/bidi_saved_export_test.dart`); both passed, and criteria 1 and 2 are ticked. See PROGRESS, Verification.

## Plan review

### Round 1 (plan-reviewer)

Verdict: needs user decision. No Critical finding.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I1 | Important | The helper's English gating contradicted three wrappers that wrap in English today and their tests | Applied: D6, `ltrAlways` and `zoneNameAlways`, the constraint reworded, Task 2's English allow-list |
| I2 | Important | D4 had no mechanism | Applied: `ltrSpan`, the span rule and a test in Task 1 and D4 |
| I3 | Important | Idempotence missed the `zoneName` output (U+2060) | Applied: depth tracking, U+2060 in a run, two tests |
| I4 | Important | Task 3 Step 4 could not pass | Applied: the expected state is stated; the full sweep passes at Task 4 |
| I5 | Important | Criterion 2 had no mechanism or failing test | Applied as D7 with `unit` and a 390 px test; the owner chose "never wraps" |
| M1 | Minor | Task 3 and 4 file lists were vague | Applied: the Task 2 findings list is binding |
| M2 | Minor | The probe reads only paragraphs | Applied: Risks |
| M3 | Minor | The Task 5 scan was underspecified | Applied |
| M4 | Minor | Commands lacked the pinned path | Applied: one constraint line |
| M5 | Minor | Task 2 commits a red test | Applied: stated |

User decisions: criterion 2 (D7: never wraps) and D4 (one unit) confirmed by the owner; English marks at the three sites resolved as D6 (the reviewer's recommendation (a)).

### Round 2 (plan-reviewer, focused on the revision)

Verdict: approve after corrections. No Critical finding; round 1's I1 to I5 and M1 to M5 resolved.

| ID | Severity | Finding | Done |
|---|---|---|---|
| I6 | Important | D7 changes the drawn saved-row string, but Task 4 kept "old assertions" and did not name `saved_square_row_test.dart:158` | Applied: Task 4 Steps 1 and 2 name the update and pin the unchanged copy string |
| M6 | Minor | Stale wording in this block and in Risks | Applied |
| M7 | Minor | "is one left-to-right isolate" for a date-time | Applied: "drawn by `BidiIsolate.unit`" |
| M8 | Minor | The 390 px test sat outside the failing-test step | Applied: moved into Step 1 |
| M9 | Minor | Criterion 2 mapped to the probe, which checks order only | Applied: mapped to Task 4's test |
| M10 | Minor | The 390 px test needed a concrete assertion | Applied: date and time boxes have equal `top` |
| M11 | Minor | How the probe recognises a `unit` | Applied |
| M12 | Minor | Sample date used two spaces | Applied in Task 4 (`12.8.2026 00:00`, plus one two-space case); Task 1's `unit` test takes the same two strings |

Open items: none. Both rounds are done.
