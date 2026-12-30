# ZOD-L10-010: One date-format rule: the English date order and Hebrew's fixed format

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (default, sequential, native) to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax.

**Goal:** Every date the app shows, and every date the user types, goes through one utility that reads the interface language and the English date order, so English month/day/year changes only English dates and Hebrew stays day.month.year.

**Architecture:** A pure value `DateFormatRule` (language plus `DateOrder`) in `shared_ui` formats and parses fields, cells and the long date. Widgets get it from `DateFormatRule.of(context)`, which reads the `Localizations` locale and a new `DateOrderScope` (an `InheritedWidget` in `shared_ui`, no new dependency) that the app fills from `dateOrderProvider`. Non-widget callers receive a rule as an argument. The two interim copies (`feature_wheel/.../wheel_time_format.dart`, `feature_square/.../square_anchor_text.dart`) lose their formatters and regular expressions and keep only their result types and zone logic.

**Tech Stack:** Flutter, Riverpod (app layer only), `intl` (long date), ARB localization.

**Spec:** `assets/zodiann-specification.md` L-7, L-12, L-13, SQ-3/SQ-4, EX-1; `design-reference/zodiann/MASTER.md` §8.2 and §13 ("Date formats"); task `docs/development/localization/ZOD-L10-010-implement-the-english-date-order-setting-and-hebrews-fixed-format.md`.

## Global Constraints

- Branch `task/ZOD-L10-010-implement-the-english-date-order-setting-and-hebrews-fixed-format` (from `main` @ `432aa0f1`, after PR #198); never commit to `main`; no force-push, no `--no-verify`.
- Feature packages never import the app layer (ARCH-3); `astro_core` and `gann_core` stay pure Dart (ARCH-2).
- Western digits, 24-hour time in both languages (L-13); dates and times are laid out left to right inside Hebrew text (L-7), unchanged.
- T-FMT-1 (`packages/gann_core/test/accuracy/t_fmt_1_date_format_test.dart`) must pass unchanged: cell dates `d.m.yy`, no leading zero, two-digit year.
- Strings in ARB, both languages, one key each; `flutter gen-l10n` output is committed; the missing-translation-key test (ZOD-L10-014) stays green.
- No public-repo device identifiers in any doc or commit; device checks, if run, on the physical phone only, side by side, never touching the installed app. After an interrupted run, run only what is left, one package at a time; call the pinned SDK by path (`../../.fvm/flutter_sdk/bin/flutter`).
- Leave the untracked `apps/astro_mobile/tool/ui016_preview.dart` and `ui017_preview.dart` unstaged.

## Facts established while planning (2026-12-30)

- `DateOrder { dayMonthYear, monthDayYear }` is in `packages/shared_ui/lib/src/l10n/date_order.dart`; `dateOrderProvider` (`apps/astro_mobile/lib/src/settings/date_order_store.dart`) holds it, default day-first, backed up, reset by "Delete all data".
- Today every date site derives `hebrew` from `Localizations.localeOf(context).languageCode == 'he'` and passes `hebrew:` down. Formats now: wheel/anchor fields English `dd/mm/yyyy`, Hebrew `d.M.yyyy`; cells `d.m.yy` in both languages (`gann_core` `formatCellDate`); long date from the ARB pattern `longDatePattern` (`EEEE, d MMMM y`).
- Date display and parse sites: `feature_wheel` (`wheel_time_format.dart`: `formatWheelMoment`, `formatWallClock`, `formatWallDate`, `formatWallTime`, `wheelRangeMessage`, `parseWheelMoment`, `parseWallDate`; consumers `wheel_time_field.dart`, `wheel_notice_banner.dart`, the five `crossings/` files); `feature_square` (`square_anchor_text.dart`: `formatAnchorDate`, `formatAnchorDateTime`, `parseAnchorDate`, `parseAnchorDateTime`; `square_anchor_field.dart`; `square_cell_label.dart` → `SquareLabelCache`; `square_cell_details_text.dart` → `longDate`); app (`saved_square_text.dart`, `save_current_square.dart`'s `defaultSquareName`, `export_controller.dart` → `crossingExportTable`, `about_hero`'s build date).
- `SquareLabelKey` (`square_label_cache.dart`) decides when cell text is rebuilt; it has no language or order today because cell text never depended on either.
- ARB `example` strings are metadata only; the error-message examples are built from `DateTime.utc(2026, 11, 9)` through the formatters and follow the rule by themselves.
- The xlsx workbook's number formats (`d.m.yyyy`, `d.m.yy`, EX-1) are Excel display formats, not app text, and stay fixed.

## Decisions

- **D1 (rule shape):** `DateFormatRule({required bool hebrew, DateOrder order = dayMonthYear})`, immutable, with `==`/`hashCode`. `bool get monthFirst => !hebrew && order == monthDayYear`. This is the one place that applies "Hebrew ignores the order" (criterion 3).
- **D2 (how it reaches features):** `DateOrderScope` (`InheritedWidget`, `shared_ui`) carries the order; `DateFormatRule.of(context)` depends on it and on `Localizations`. The app wraps the tree in it from `ref.watch(dateOrderProvider)` in `app.dart`'s `builder`. Without a scope (tests, previews) the order is day-first. Chosen over a Riverpod provider in `shared_ui` (adds a dependency) and over threading a parameter through every widget.
- **D3 (formats):** Fields: Hebrew `d.m.yyyy`; English day-first `dd/mm/yyyy`; English month-first `mm/dd/yyyy`. Time `HH:mm`. Cells (owner decision): Hebrew and English day-first `d.m.yy`; English month-first `m.d.yy` (dots and no leading zero kept). Long date (owner decision): Hebrew and English day-first as today; English month-first `Monday, August 31, 2026` through a new ARB pattern key.
- **D4 (cell function):** `gann_core` `formatCellDate(date, {bool monthFirst = false})`. The default keeps every existing call and T-FMT-1 byte-identical; the rule calls it with `monthFirst`. (One implementation of the two-digit year and the no-leading-zero rule.)
- **D5 (parsing):** Parsing moves into the rule: `parseDate(String)` and `parseDateTime(String)` return the fields (`({int year, int month, int day})?`, plus hour and minute) for a real calendar date, hours 0 to 23, minutes 0 to 59, years 0 to 9999 (the features keep rejecting year 0 and out-of-range instants as today: the wheel answers `MomentOutsideSupportedRange`, the anchor `AnchorMalformed`), else null. English accepts `1 or 2 digits / 1 or 2 digits / 4 digits`; Hebrew `.` separators; the order decides which group is the month. Each feature keeps its own result type and zone logic (skipped time, supported range) on top.
- **D6 (live change):** When the rule changes (not on a moment tick), the wheel field, the anchor field and the crossings date fields **discard typed-but-uncommitted text**: the controller is set to the held value formatted in the new rule and the field's error state is cleared. Parsing therefore never sees text written under an old rule. How: (a) each field stores the last `DateFormatRule` it saw and acts only when the new rule `!=` the stored one (a text-scale or other dependency change keeps typed text and focus); (b) the wheel field's rule-change path bypasses `_syncText`'s focused-while-playing guard and follows `_showMoment` (set `_canonical`, set the controller text, clear `_failure`); the anchor field reuses its `_showAnchor` idiom; (c) `WheelCrossingFilters` tracks the `DateFormatRule` instead of the locale and does what its locale branch does now: clear `_badFrom`/`_badTo` and apply the pending `_from`/`_to` after the frame (a valid typed date not yet applied is applied, as on a language change today); `CrossingDateField` has no error state of its own. This also discards typed text on a **language** change in the wheel and anchor fields (the rule includes `hebrew`); that is intended and tested. `monthFirst` is added to every place the square's cell text is cached or reused: `SquareLabelKey` (constructor, `==`, `hashCode`), `SquareLabelCache` (field, `key` getter, `hasSameLayoutAs`, the `squareCellLabel` call), and `SquareCellLabels` (screen-reader labels, `isFor`).
- **D7 (exceptions, recorded in the task file):** About's build date stays `YYYY.MM.DD` (a build stamp, year-first, unambiguous). The saved square's default name is stored, editable text: its date stays in the order in force when it was saved (owner decision). The crossings export text follows the setting (it matches the screen); the xlsx number formats stay fixed.
- **D8:** `parseBuildDate`, backups (ISO), file names and `toIso8601String` uses are machine formats, not displayed dates, and are out of scope.

## Design

`packages/shared_ui/lib/src/l10n/date_format_rule.dart` (new), exported from `shared_ui.dart`:

```dart
final class DateFormatRule {
  const DateFormatRule({required this.hebrew, this.order = DateOrder.dayMonthYear});
  factory DateFormatRule.of(BuildContext context);   // Localizations + DateOrderScope
  final bool hebrew; final DateOrder order;
  bool get monthFirst;
  String formatDate(DateTime wall);          // field date
  String formatDateTime(DateTime wall);      // field date, space, HH:mm
  String formatTime(DateTime wall);          // HH:mm
  String formatCellDate(DateTime date);      // gann_core formatCellDate(monthFirst:)
  String longDate(ZodiannLocalizations l, DateTime wall);
  ({int year, int month, int day})? parseDate(String text);
  ({int year, int month, int day, int hour, int minute})? parseDateTime(String text);
}
class DateOrderScope extends InheritedWidget { /* order */ }
```

The `ZodiannDates.longDate` extension is removed; `longDate` lives on the rule (ARB: `longDatePatternMonthFirst`, English `EEEE, MMMM d, y`, Hebrew the same value as `longDatePattern`, never used).

## Steps

### Task 1: `gann_core` cell date with an order switch

**Files:** Modify `packages/gann_core/lib/src/dates/cell_format.dart`; test `packages/gann_core/test/dates/cell_format_test.dart` (T-FMT-1 file untouched).
**Produces:** `String formatCellDate(DateTime date, {bool monthFirst = false})`.

- [ ] Write the failing test: `formatCellDate(DateTime.utc(2024,1,4), monthFirst: true) == '1.4.24'`; `DateTime.utc(2005,1,5)` → `'1.5.05'`; `DateTime.utc(2024,11,14)` → `'11.14.24'`; a non-UTC date still throws `ArgumentError` with `monthFirst: true`.
- [ ] Run `cd packages/gann_core && ../../.fvm/flutter_sdk/bin/dart test test/dates/cell_format_test.dart`; expect FAIL (no such parameter).
- [ ] Implement the named parameter; the default path stays as is. Update the library comment that said ZOD-L10-010 "wraps this formatter".
- [ ] Run that file and `../../.fvm/flutter_sdk/bin/dart test test/accuracy/t_fmt_1_date_format_test.dart`; expect PASS.
- [ ] Commit `feat(ZOD-L10-010): cell dates can be month-first`.

### Task 2: `DateFormatRule`, `DateOrderScope`, long date (`shared_ui`)

**Files:** Create `packages/shared_ui/lib/src/l10n/date_format_rule.dart`, `date_order_scope.dart`; modify `long_date.dart` (delete the extension and its file if empty), `date_order.dart` (doc comment), `lib/shared_ui.dart`, `lib/l10n/app_en.arb`, `app_he.arb` (+ regenerate); tests `packages/shared_ui/test/l10n/date_format_rule_test.dart` (new), `square_cell_date_copy_test.dart` (adjust to the rule).
**Produces:** the API in Design.

- [ ] Write failing tests (asymmetric date 4 Jan 2024 `12:05`, plus 31 Aug 2026 for the long date), table over {he, en-dmy, en-mdy}:
  - `formatDate`: `4.1.2024` / `04/01/2024` / `01/04/2024`; `formatDateTime`: `… 12:05` appended; `formatCellDate`: `4.1.24` / `4.1.24` / `1.4.24`.
  - `longDate`: Hebrew `יום שני, 31 באוגוסט 2026` under **both** orders; English dmy `Monday, 31 August 2026`; English mdy `Monday, August 31, 2026`.
  - Hebrew with `order: monthDayYear` equals Hebrew with `dayMonthYear` for every method (criterion 3).
  - `parseDate`: round-trips `formatDate` for every rule; en-mdy `12/31/2026` → 2026-12-31, `31/12/2026` → null (month 31); en-dmy `31/12/2026` ok; `29/02/2025` null; `0/1/2026` null; `1.4.2024` null in English, `1/4/2024` null in Hebrew; `parseDateTime` rejects hour 24 and minute 60 and accepts `4/1/2024  9:05` (one or more spaces, one-digit hour).
  - `DateFormatRule.of`: a widget test builds `Localizations` he and en with and without `DateOrderScope(order: monthDayYear)`; a scope change rebuilds the dependent widget.
- [ ] Run `cd packages/shared_ui && ../../.fvm/flutter_sdk/bin/flutter test test/l10n/date_format_rule_test.dart`; expect FAIL (undefined).
- [ ] Add the ARB key `longDatePatternMonthFirst` with a `@` description in both files (the Hebrew value equals `longDatePattern`, and its description says Hebrew ignores the order so the key is never used there); run `flutter gen-l10n` for the package and commit the output.
- [ ] Implement the rule (D1, D3, D5) and the scope (`updateShouldNotify` on order change); `longDate` uses `DateFormat(pattern, l.localeName)` as today.
- [ ] Export both; update `square_cell_date_copy_test.dart` to call the rule; run the whole `shared_ui` suite one file group at a time; expect PASS (missing-key test included).
- [ ] Commit `feat(ZOD-L10-010): the date-format rule and the date-order scope`.

### Task 3: `feature_wheel` uses the rule

**Files:** Modify `packages/feature_wheel/lib/src/time/wheel_time_format.dart`, `wheel_time_field.dart`, `notices/wheel_notice_banner.dart`, `crossings/crossing_date_field.dart`, `crossing_export_table.dart`, `wheel_crossings_panel.dart`, `wheel_crossing_filters.dart`, `wheel_crossing_results.dart`; tests `test/time/wheel_time_format_test.dart`, `test/crossings/crossing_export_table_test.dart`, `test/time/wheel_playback_screen_test.dart` and `test/state/wheel_state_test.dart` where they call a changed signature, plus new `test/time/wheel_date_order_test.dart`.
**Produces:** `formatWheelMoment(DateTime utc, LocalTimeZone zone, {required DateFormatRule rule})`, `formatWallClock(DateTime, {required DateFormatRule rule})`, `wheelRangeMessage(l10n, zone, {required DateFormatRule rule})`, `parseWheelMoment(String, LocalTimeZone, {required DateFormatRule rule})`, `crossingExportTable(rows, l, zone, {required DateFormatRule rule})`; `formatWallDate`/`formatWallTime`/`parseWallDate` are deleted in favour of `rule.formatDate`/`formatTime`/`parseDate`. `ParsedMomentResult` types stay.

- [ ] Write failing tests: (a) `parseWheelMoment` under en-mdy: `01/04/2024 12:05` is 4 Jan 2024, under en-dmy it is 1 Apr; `13/01/2024 …` is `MalformedMoment` under mdy; skipped time and out-of-range still classified; (b) `crossingExportTable` row text follows the rule (`01/04/2024  12:05` mdy, `4.1.2024  12:05` he, Hebrew identical under both orders); (c) widget test: wheel time field shows `04/01/2024 …`, a rebuild under a scope with `monthDayYear` shows `01/04/2024 …` without retyping, the error message example (built from 9 Nov 2026) reads `11/09/2026 12:00`; with a Hebrew locale it stays `9.11.2026 12:00`; (d) a wheel field with typed `13/01/2024 10:00` plus a scope flip shows the held value in the new order and no error; the same with the field focused while playing; a text-scale change keeps typed text and focus (the existing `wheel_time_field_test.dart` case stays as the regression) while an order flip discards it; a language change with typed text does too; the crossings filters: flip the order after a malformed From was typed, the error disappears and the field shows the held filter date in the new order, and a valid unapplied typed date is applied; a year-`0000` input keeps today's `MomentOutsideSupportedRange` (check `wheel_time_format_test.dart`); filters' error example and the panel's range bounds follow the rule.
- [ ] Run each new test; expect FAIL.
- [ ] Replace `hebrew` booleans with `DateFormatRule.of(context)` in widgets (resolve in `didChangeDependencies` where a field caches it; on a rule change apply D6: set the controller to the formatted held value and clear the failure); move nothing but signatures in the zone logic (`utcFromLocalWallClock`, `formatUtcOffset` stay).
- [ ] Run `feature_wheel` tests; expect PASS (run the playback and crossings groups separately, memory).
- [ ] Commit `feat(ZOD-L10-010): the wheel's dates follow the date-format rule`.

### Task 4: `feature_square` uses the rule

**Files:** Modify `packages/feature_square/lib/src/state/square_anchor_text.dart`, `controls/square_anchor_field.dart`, `canvas/square_cell_label.dart`, `canvas/square_label_cache.dart`, `canvas/square_canvas.dart`, `details/square_cell_details_text.dart`, `details/square_cell_details_parts.dart` (the second `squareCellDateLines` caller), `board/square_cell_labels.dart`, `board/square_board.dart`, `canvas/square_cell_semantics.dart` (if it builds labels); tests `test/state/square_anchor_text_test.dart`, `test/square_anchor_field_test.dart`, the cell-label and details tests, `test/board/square_cell_labels_test.dart`, `test/canvas/square_cell_semantics_test.dart`, new `test/canvas/square_label_cache_date_order_test.dart`. Update the stale comment naming ZOD-L10-010 in `square_cell_label.dart`.
**Produces:** `parseAnchorDate(String, LocalTimeZone, {required DateFormatRule rule})`, `parseAnchorDateTime(...)` likewise; `squareCellLabel({... required DateFormatRule rule})` (cells use `rule.formatCellDate`, time `formatCellTime`); `squareCellDateLines(l, {..., required DateFormatRule rule})`; `SquareLabelKey` and `SquareLabelCache` take `rule` (D6 lists every place `monthFirst` enters, including `hasSameLayoutAs`, so `adoptFrom` never carries cells laid out under the other order); `SquareCellLabels(..., rule)` with `isFor(..., required bool monthFirst)`, and `SquareBoard` passes `DateFormatRule.of(context)`; `formatAnchorDate/DateTime` deleted (callers use `rule.formatDate/formatDateTime`).

- [ ] Write failing tests: anchor parse/format round-trip under each rule with 4 Jan 2024; `squareCellLabel` (dates, datetime) gives `4.1.24` day-first and `1.4.24` month-first, Hebrew `4.1.24` under both; details long date English mdy `Monday, August 31, 2026`; cache test: build a cache day-first and lay out cell 1, create a second cache with `monthFirst: true` and the same other inputs, assert `adoptFrom` returns false and the entry's label reads `1.4.24`; a canvas widget test flips the scope and reads the painted label text; `SquareCellLabels` built day-first is not reused by `isFor(monthFirst: true)`, and month-first cell 2's label reads `Monday, August 31, 2026`; a field with typed `13/01/2024` plus a scope flip shows the held anchor in the new order; anchor field widget test flips the scope and the text changes from the held anchor, with the error example following.
- [ ] Run; expect FAIL. Implement (the canvas resolves `DateFormatRule.of(context)` where it builds the key). Run `feature_square` tests (the canvas performance and golden-free tests as they exist); expect PASS.
- [ ] Commit `feat(ZOD-L10-010): the square's dates follow the date-format rule`.

### Task 5: App wiring and the remaining app dates

**Files:** Modify `apps/astro_mobile/lib/src/app.dart` (inside the existing `builder`, wrap `child!`, inside the `Theme`, in `DateOrderScope(order: ref.watch(dateOrderProvider))` so dialogs and overlay routes see it), `saved/saved_square_text.dart`, `saved/saved_square_row.dart`, `saved/save_current_square.dart`, `export/export_controller.dart`, `settings/date_order_store.dart` (lines 16, 53, 56), `settings/language_region_panel.dart` (line 25), and in `shared_ui` `date_order.dart` (lines 2 to 3) and `long_date.dart` (line 9): update the doc comments that say ZOD-L10-010 will decide or apply; tests `test/saved/saved_square_text_test.dart`, `export` tests that call `crossingExportTable`, new `test/localization/date_order_end_to_end_test.dart`.
**Produces:** `savedAnchorText(SquareConfig, {required DateFormatRule rule})`, `savedUpdatedText(DateTime, LocalTimeZone, {required DateFormatRule rule})` (uses `rule.formatCellDate`), `defaultSquareName(state, l, {required DateFormatRule rule})`; the export controller builds its rule from `l.localeName` and `ref.read(dateOrderProvider)`.

- [ ] Write failing tests: saved meta and "Updated" under each rule (en-mdy anchor `01/04/2024`, updated `1.4.24`); `defaultSquareName` under mdy; export text under mdy; the save-name dialog (a `showDialog` route) shows the default name's date in the current order; end-to-end widget test (pumps the real `ZodiannApp` with an in-memory store): set the order to month/day/year through the Settings panel, then the wheel field, a square cell, the cell details long date and a saved row's meta all show month-first; switch the interface to Hebrew and all show day.month.year while the saved order stays `mdy`.
- [ ] Run; expect FAIL. Implement. Run the `astro_mobile` test groups one at a time (saved, export, settings, localization); expect PASS.
- [ ] Commit `feat(ZOD-L10-010): the app's dates follow the date-format rule`.

### Task 6: Guard, documents, verification

**Files:** New `test/architecture/date_format_single_source_test.dart` (run from the repo root with `.fvm/flutter_sdk/bin/dart test test/architecture`); task and index files; `docs/PROGRESS.md`.

- [ ] Add the guard test, reusing `test/architecture/production_sources.dart` (`isProductionPath`) and, like `l10n_references.dart`, a helper with its own unit test proving each pattern flags a sample and each allow-list entry is needed: no file under `packages/*/lib` or `apps/astro_mobile/lib` outside `shared_ui/lib/src/l10n/date_format_rule.dart` and `gann_core/lib/src/dates/cell_format.dart` builds a date string by hand (patterns: `DateFormat(`, `.day}.`, `padLeft(2` next to `.month`, `'dd/mm`), with an allow-list entry for `build_date.dart`, ISO/file-name code and the xlsx styles, each with a reason. Run it; expect PASS after Tasks 1 to 5 (and FAIL if a hand-built date is reintroduced; confirm by a temporary violation).
- [ ] Run verification (record command, result and commit): `../../.fvm/flutter_sdk/bin/dart test` for `gann_core` (T-FMT-1 explicitly), `flutter test` for `shared_ui`, `feature_wheel`, `feature_square`, `shared_export_xlsx` (unchanged, regression), `astro_mobile` (by group), `.fvm/flutter_sdk/bin/dart test test/architecture` from the root, `fvm dart run melos run l10n:check` (new ARB key, regenerated output), the pinned analyze and `format --set-exit-if-changed` per package (or `fvm dart run melos run lint`), plus the new tests listed above by name.
- [ ] Optional device check on the physical phone (side-by-side test app only): set month/day/year, see the wheel field, a cell and the details. Record it as run or not run.
- [ ] Independent whole-branch review by a fresh reviewer; resolve Important findings test-first.
- [ ] Update the task file (tick the three criteria only with evidence; record D7 exceptions and the long-date decision, replacing its "Notes" TODOs), `TASKS.md` status, `PROGRESS.md` (current task, plan path, decisions D1 to D8, verification, git state). Mark ZOD-SQR-013's long-date interim note and the two INTERIM file headers resolved.
- [ ] Push, open the PR, record the PR link.

## Test requirements

- Matrix {Hebrew, English day-first, English month-first} × {field date, field date-time, cell date, long date} with 4 Jan 2024 (asymmetric); Hebrew equal under both orders.
- Parse round-trip under each rule; cross-order inputs rejected where the month is out of range; real-date checks (29 Feb, month 13, hour 24, minute 60).
- Live change: wheel field, anchor field, crossings date field, cell labels (cache) and saved rows update when the order flips, without losing the held value.
- T-FMT-1 and the existing `cell_format_test.dart` unchanged and green.

## Review Focus

1. A user types `12/31/2026` into a field while the order is day-first (or the reverse): clear malformed-date message whose example is in the current order, field text untouched.
2. The order or language flips while a field has focus or unsaved typed text: the typed text is discarded, the held value is shown in the new rule and the error is cleared; no stale cached cell text on the square.
3. English month-first with ambiguous dates (4 Jan vs 1 Apr): export, saved meta and details agree with the screen.
4. Hebrew with `mdy` saved: nothing changes anywhere, including the Settings control staying enabled.
5. A saved square named under one order keeps that name after the order changes (documented, not a bug); import of a backup with `dateOrder: mdy` shows month-first at once.

## Acceptance mapping

- Criterion 1 (every date, one rule): Tasks 3 to 5 plus the guard test of Task 6; exceptions listed in D7.
- Criterion 2 (T-FMT-1): Task 1; `formatCellDate` default path unchanged; run in Task 6.
- Criterion 3 (English only): Task 2 table (Hebrew equal under both orders), Task 5 end-to-end.

## Execution mode

Sequential, native (`executing-plans`). No subagents: the tasks share one new interface and edit overlapping signatures; the only independent gate is the whole-branch review.

## Risks

- Signature churn across two packages and many tests: mitigated by doing it package by package with the suite run after each.
- Cell label cache not invalidated: covered by the key change and its test.
- A hand-built date left behind: the guard test.
- Memory on this machine: run test groups one package at a time.

## Open decisions

None. Owner decisions already taken: saved square default names keep the order they were saved with; month-first cells `m.d.yy`; month-first long date; build date stays `YYYY.MM.DD`; crossings export follows the setting.

## Plan review

### Round 1 (comprehensive) — verdict: needs user decision (one item), no Critical

- **I1 (Important), screen-reader cell labels missing:** applied. `SquareCellLabels`, `SquareBoard`, `square_cell_semantics.dart` and `square_cell_details_parts.dart` added to Task 4 with `isFor(monthFirst:)` and tests.
- **I2 (Important), `adoptFrom` carries cells across an order change:** applied. D6 lists every place `monthFirst` enters (`SquareLabelKey` `==`/`hashCode`, `SquareLabelCache` field, `key`, `hasSameLayoutAs`); Task 4 has the explicit `adoptFrom` and canvas tests.
- **I3 (Important), live-change rule contradicted itself:** applied. D6 now says a rule change discards typed-but-uncommitted text and shows the held value in the new rule; Task 3 and Task 4 tests added.
- **I4 (Important), bare `dart` commands:** applied. Pinned SDK paths, `melos run l10n:check` and `lint` added.
- **M1** guard test reuses `production_sources.dart` and has its own scanner test: applied. **M2** Hebrew ARB description: applied. **M3** year 0: applied (rule accepts year 0; features keep today's classification; test added). **M4** stale comments: applied (file lists). **M5** scope placement inside the `Theme`, dialog test: applied.
- **D-A (needs user decision), saved default name:** the owner chose to keep the date in the order in force when it was saved; recorded in D7 and the open decisions.

### Round 2 (focused) — verdict: approve after corrections, no Critical, nothing needing a user decision

- **I5 (Important), the crossings filters hold the error and pending-date state keyed on locale:** applied. D6(c) and Task 3 test (d): the filters track the `DateFormatRule`, clear `_badFrom`/`_badTo` and apply pending dates post-frame; the malformed-From case is tested.
- **I6 (Important), detecting "rule changed" and the playback guard:** applied. D6(a) and (b): each field stores its last rule and acts only on inequality; the wheel field's rule-change path bypasses the focused-while-playing guard; tests for text scale (regression), focused-while-playing and language change added.
- **M6** (stale Review Focus 2): applied. **M7** (typed text is also discarded on a language change): applied, stated as intended in D6 and tested.
- Open items: none. Cycle complete (two rounds).

## Implementation record

All six tasks are done on the branch; code head `b599fe02`. Commands, results and the phone check are in `docs/PROGRESS.md` ("Verification", entries for ZOD-L10-010).

- **Rulings:** `squareCellLabel` takes `bool monthFirst` (cell text depends on nothing else); `SquareLabelCache` and `SquareLabelKey` default `monthFirst` to `false`, production callers pass it; `SquareCellLabels` takes the rule in its constructor and `isFor(monthFirst:)`; the `ZodiannDates.longDate` extension was removed and the long date lives on the rule.
- **TDD note:** Tasks 1 and 2 were red first. For Tasks 3 to 5 the production code was written before the new tests; their red was shown afterwards by mutation (disabling the rule-change handling fails 4 tests, removing `monthFirst` from the label key and `isFor` fails 3).
- **Independent review:** one fresh reviewer. Critical: the image export's own tree had no `DateOrderScope` (fixed: `imageExportTree`, test `image_export_date_order_test`). Important: the crossings pending-date test asserted nothing (replaced, fails under mutation); the guard missed `.day.toString()` and `format*Date` (patterns added). Minors then fixed: a tab or non-breaking space between date and time parses (a line break does not); the saved default-name path is tested in the real save dialog; a Numbers-mode label cache survives an order flip; the stale doc comment; the date expressions are built once. The Material date picker keeps Flutter's native locale-based order on purpose (owner instruction); no acceptance criterion requires otherwise.
- **Scope kept:** no change to About's build date, the Excel styles, or the saved-square default-name behaviour.
