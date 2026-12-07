# ZOD-WHL-021 Degree-Crossings Results Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task (sequential, in the current session). Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Show the crossings that match the filters, as a table on wide screens and a two-line list on tablet and phone, with a true-total counter, computed off the UI thread.

**Architecture:** `feature_wheel` declares an injection provider for "run this query"; the app binds it to `Isolate.run(queryCrossings(...))` over the source chosen at startup. A small `CrossingSearch` runs one query at a time and keeps only the newest request. `WheelCrossingsPanel` composes the head (title and counter), the existing `WheelCrossingFilters` and the results. Nothing mounts the panel on a screen (ZOD-WHL-025).

**Tech Stack:** Flutter 3.50.0 / Dart 3.14.0, `material_ui`, Riverpod, gen-l10n, `dart:isolate`. No new dependency.

**Spec:** `assets/zodiann-specification.md` WH-16, WH-17, WH-18, WH-20, ARCH-1, ARCH-3, NFR-C2, NFR-R2, L-7; `docs/development/zodiac-wheel/ZOD-WHL-021-build-the-degree-crossings-results-table-list-and-moon-exclusion-rule.md` (read its Notes); `design-reference/zodiann/MASTER.md` §7.3; `_source/wheel.html` (`.cross-wrap`, `.xrow`), `_source/kit.css` (`.tbl`, `.body-cell`, `.sign-cell`, `.retro`); `screens/01-zodiac-wheel_*`, `responsive/*/zodiac-wheel_*`; `DESIGN_DECISIONS.md` D9.

## Global Constraints

- Call `queryCrossings`; never the splitter or solver. Never set `allRows`. Show `total`, never the row count.
- A rejection, a failure or an error is never shown as an empty table.
- The Moon exclusion comes from `AllExceptMoon` (the core); the UI adds no second filter.
- Sign and degree of a row come from `ZodiacPosition.fromLongitude(crossing.degree.toDouble())`; never `% 30` in UI code. Degree is printed with `wholeDegree`.
- Every visible string comes from `ZodiannLocalizations`; dates, times and degrees are left to right in Hebrew (L-7). Western digits, 24-hour time.
- Sizes come from tokens (`no_magic_dimensions_test.dart`); colours from theme extensions; sentence case.
- `feature_wheel` keeps one screen-state provider; results are not put in `WheelState` and are never persisted (DATA-2).
- A port is only constructed inside `SupportedRangeEphemeris(` (port-binding guard).
- Never read the machine's time zone in a test: `FixedOffsetTimeZone` or the existing fake zone.
- Run the SDK as `"$HOME/fvm/versions/3.50.0/bin/flutter"` / `dart`, not through `fvm.bat`. Run suites one package at a time. Below, `flutter` and `dart` mean those paths.
- The repository is public: no device identifiers in any file or commit.

## Decisions

Owner decisions (2026-12-07):

- **O1, row date:** the app's format (`formatWheelMoment`: `22/11/2026 07:36` English, `22.11.2026 07:36` Hebrew), not the mockup's `22.11.26`. ZOD-L10-010 later applies the date-order setting.
- **O2, new copy** not in `kit.js`:

| Key | English | Hebrew |
|---|---|---|
| `crossingsCount(count)` | 1 crossing / {count} crossings | מעבר אחד / {count} מעברים |
| `crossingsComputing` | Computing crossings… | מחשבים מעברים… |
| `crossingsNone` | No crossings match these filters. | אין מעברים שמתאימים לסינון. |
| `crossingsFailed` | The crossings could not be computed. | לא ניתן היה לחשב את המעברים. |
| `crossingsDatesNotSearchable` | These dates cannot be searched. Choose other dates. | אי אפשר לחפש בתאריכים האלה. בחרו תאריכים אחרים. |

- **O3:** one new injection provider, `wheelCrossingSearchProvider`, with a named ARCH-3 allowlist entry.
- **O4, the backup source's Pluto race** (PROGRESS, open since ZOD-EPH-006): the vendored library publishes a Pluto cache segment before filling it, so two isolates at once can get a wrong Pluto position silently. When the backup is chosen, startup fills the four segments its covered range uses, on the main isolate, before any query can run (Task 1). A native lock stays a possible later hardening.

Plan decisions:

- **P1, the panel is this task's.** `WheelCrossingsPanel` = `ZodiannPanel` (head: title, counter) + `WheelCrossingFilters` + results. ZOD-WHL-025 places the panel instead of building a head. No Export button: it belongs to ZOD-XLS-013 / ZOD-XLS-010, and a button that does nothing is not shipped.
- **P2, one query at a time.** `Isolate.run` cannot be cancelled, and Swiss native calls are serialized across isolates (the backup library's are not: O4), so while one query runs only the newest next one is remembered, and a superseded answer is dropped. Progress and Stop stay with ZOD-NFR-001.
- **P3, while computing** the area says so and shows no old rows and no counter, so rows never stand under filters they do not answer.
- **P4, the counter** shows for every successful answer, including `0 crossings` (with `crossingsNone` below), and for no other state.
- **P5, messages:** rejected → if `checkCrossingDates` says `outsideSupportedRange`, `rangeOutsideSupported(first, last)`, else `crossingsDatesNotSearchable`. Failed → `CrossingEphemerisFailure(OutsideSupportedRange)` is `rangeOutsideSupported`, `CrossingEphemerisFailure(OutOfCoveredRange)` is `rangeDataUnavailable`, the other failures and a thrown error are `crossingsFailed`.
- **P6, table iff view width > `ZodiannBreakpoints.desktop` (1100)**, else the list (kit `max-width: 1100px`; MASTER §7.1; the 1194 px tablet-landscape reference shows the table).
- **P7, the scroll area** is at most 590 high including the table header, which stays above the scrolling rows. The 64 px fade to `surface` takes no touches and shows only while there are rows further down, so the last row is readable at the end (the kit's mockup is static).
- **P8, row time:** the instant is rounded to the nearest second (`crossingDisplayInstant`), then written with `formatWallDate` and the new public `formatWallTime` (both in `wheel_time_format.dart`) over `localWallClock`, which drops the seconds as the time field does. ZOD-WHL-022 sets the time to the same instant so field and row agree.
- **P9, motion:** the node is `meanRetrograde` (`℞ Mean`); otherwise `Crossing.retrograde` decides. The list shows `℞` for both retrograde kinds, as the phone positions table does.
- **P10, rows are read-only.** The tap is ZOD-WHL-022's.
- **P11, no new Chrome measurement tool.** Column edges and the list row height are pinned to numbers read from the committed kit CSS and reference screenshots.
- **P12, the arrow** is in the translation (`{body} → {sign}` English, `{body} ← {sign}` Hebrew): arrows do not mirror by themselves.

## Review Focus

1. Changing filters several times while a query runs: only the last filter's rows ever appear, and only one query runs at a time (Task 2).
2. A query that fails, is rejected or throws: a message, never an empty table or an endless "Computing" (Tasks 2 and 4).
3. Leaving the screen while a query runs: the late answer does nothing and does not throw (Task 2).
4. 320 px phone, text scale 2.0, long names (`כוכב חמה`, `Sagittarius`): no overflow, date and degree stay left to right (Task 3).
5. Scrolling to the end of a long list: the last row is fully readable and not hidden under the fade (Task 3).

---

### Task 1: Run a query off the UI thread

**Files:**
- Create: `packages/feature_wheel/lib/src/crossings/crossing_search_provider.dart`
- Modify: `packages/feature_wheel/lib/feature_wheel.dart`, `apps/astro_mobile/lib/src/di/ephemeris_wiring.dart`, `test/architecture/wheel_single_provider.dart`, `packages/ephemeris_astronomy/lib/src/astronomy_ephemeris.dart` (its Threading comment)
- Test: `apps/astro_mobile/test/di/crossing_search_wiring_test.dart`

**Interfaces:**
- Produces:

```dart
/// Answers one degree-crossing query without blocking the UI.
typedef WheelCrossingSearch =
    Future<CrossingQueryResult> Function(CrossingQuery query);

/// Unbound it throws a StateError naming bootstrapOverrides.
final Provider<WheelCrossingSearch> wheelCrossingSearchProvider;
```

- [ ] **Step 1: Write the failing test.** Plain `test` (a real isolate), with `ephemerisOverrides(FakeEphemerisDependencies(...).dependencies)` and a `ProviderContainer.test`. Query: `SingleBody(Body.sun)`, `DateTime.utc(2000)` to `DateTime.utc(2000, 1, 10)`, `degreeInSign: 0`.
  - `swiss: true` → `isA<CrossingQuerySuccess>()`
  - `backup: true` → `isA<CrossingQuerySuccess>()`
  - neither → `CrossingQueryFailed` whose failure is `CrossingEphemerisFailure` holding `OutOfCoveredRange`
  - a range starting 1899-06-01 → `CrossingQueryRejected(outsideSupportedRange)`
  - off the UI thread (ARCH-1): the test's own `EphemerisDependencies` with a Swiss source that counts `calcUt` / `calcTt` in a field. After a successful search the main isolate's instance still counts 0; asking `wheelEphemerisProvider` for the Sun then raises it.
  - Pluto warm-up (O4): a backup source that records its calls. After `ephemerisOverrides` alone it was asked `Body.pluto` at `DateTime.utc(1900, 1, 2)`, `utc(1960)`, `utc(2040)`, `utc(2090)`. With the primary chosen the backup is not opened. A backup whose warm-up call throws gives source `none`, the Sun from `ephemerisPortProvider` is `OutOfCoveredRange`, and startup does not throw.
- [ ] **Step 2: Run** `cd apps/astro_mobile && flutter test test/di/crossing_search_wiring_test.dart`. Expected: FAIL, `wheelCrossingSearchProvider` undefined.
- [ ] **Step 3: Declare the provider** and export it. Add to `injectionProviders`: `'wheelCrossingSearchProvider': 'runs the crossing query off the UI thread, bound by the app (ZOD-WHL-021)'`.
- [ ] **Step 4: Bind it in `ephemerisOverrides`.** A top-level function, so the isolate closure captures only what it sends (the two sources, the leap-second table, the query; never `EphemerisDependencies`):

```dart
Future<CrossingQueryResult> _searchInIsolate(
  SwissCalculationSource swiss,
  BodyStateSource? backup,
  LeapSecondTable leapSeconds,
  CrossingQuery query,
) => Isolate.run(
  () => queryCrossings(
    SupportedRangeEphemeris(
      backup == null
          ? SwissEphemeris(source: swiss, leapSeconds: leapSeconds)
          : AstronomyEphemeris(source: backup, leapSeconds: leapSeconds),
    ),
    query,
    leapSeconds: leapSeconds,
  ),
);
```

The isolate never calls `setEphePath`: the path set at startup is process-wide (`swiss_ephemeris_concurrency_test.dart`).
- [ ] **Step 5: Warm the cache** in `ephemerisOverrides`, inside the existing `try` that opens the backup, as `final opened = dependencies.openBackupSource();`, then the loop on `opened`, and only then `backup = opened; active = ActiveEphemerisSource.backup;`, so a failure leaves the source unbound:

```dart
// ZOD-WHL-021: the library publishes a Pluto cache segment before filling
// it, so fill every segment of the covered range here, while this is the
// only isolate calling it.
for (final year in [DateTime.utc(1900, 1, 2), DateTime.utc(1960),
    DateTime.utc(2040), DateTime.utc(2090)]) {
  opened.bodyState(Body.pluto, year);
}
```

Reword the adapter's "Threading" comment: calls from several isolates are safe for Pluto only after those segments are filled, which the app does at startup.
- [ ] **Step 6: Run** the new test, `flutter test test/di`, and from the root `dart test test/architecture`. Expected: PASS.
- [ ] **Step 7: Commit** `feat(ZOD-WHL-021): run the crossing query in an isolate`.

### Task 2: One query at a time

**Files:**
- Create: `packages/feature_wheel/lib/src/crossings/crossing_search.dart`
- Test: `packages/feature_wheel/test/crossings/crossing_search_test.dart`

**Interfaces:**
- Consumes: `WheelCrossingSearch`.
- Produces:

```dart
/// What the results area shows.
sealed class CrossingSearchState { const CrossingSearchState(); }
final class CrossingSearchComputing extends CrossingSearchState {}
final class CrossingSearchDone extends CrossingSearchState {
  final CrossingQueryResult result;
}
final class CrossingSearchError extends CrossingSearchState {}

final class CrossingSearch extends ChangeNotifier {
  CrossingSearch(WheelCrossingSearch run);
  CrossingSearchState get state;      // computing until the first answer
  void request(CrossingQuery query);  // newest wins
  // dispose(): later answers are ignored
}
```

- [ ] **Step 1: Write the failing tests** with a runner that records each query and returns a `Completer` future:
  - `request(a)` → state computing, runner called once with `a`.
  - `request(a); request(b); request(c)` → one call; complete `a` → state still computing, second call is `c` (`b` never runs); complete `c` → `Done` with `c`'s result.
  - `request(a); request(b)`; fail `a` → state stays computing and `b` runs; complete `b` → `Done` with `b`'s result.
  - after `Done`, `request(d)` → computing at once.
  - the runner's future fails → `Error`; a following `request` runs again.
  - a runner that throws synchronously → `Error`.
  - `dispose()` then completing the running future → no throw, no notification, no further call even with a pending request.
- [ ] **Step 2: Run** `cd packages/feature_wheel && flutter test test/crossings/crossing_search_test.dart`. Expected: FAIL, class undefined.
- [ ] **Step 3: Implement** `CrossingSearch` (a running flag, one pending query slot).
- [ ] **Step 4: Run** the same command. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-021): keep one crossing query in flight`.

### Task 3: The table and the list

**Files:**
- Create: `packages/feature_wheel/lib/src/crossings/crossing_row.dart` (the values of one row), `wheel_crossing_results.dart` (table, list, scroll area, fade), `packages/feature_wheel/lib/src/table/glyph_cells.dart`
- Modify: `packages/feature_wheel/lib/src/table/wheel_positions_table.dart` (use the moved cells), `lib/feature_wheel.dart`, `lib/src/time/wheel_time_format.dart` (`formatWallTime`), `packages/shared_ui/test/l10n/screen_copy_test.dart`, `packages/shared_ui/lib/src/theme/tokens/zodiann_dimensions.dart`, `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb` and the generated files
- Test: `packages/feature_wheel/test/crossings/crossing_row_test.dart`, `wheel_crossing_results_test.dart`

**Interfaces:**
- Produces:

```dart
/// timeUtc rounded to the nearest second (P8).
DateTime crossingDisplayInstant(Crossing crossing);
BodyMotion crossingMotion(Crossing crossing);          // P9; body.hasConstantMeanRetrograde first
ZodiacPosition crossingPosition(Crossing crossing);    // sign and degree

/// `07:36`, in wheel_time_format.dart; formatWallClock uses it too.
String formatWallTime(DateTime wall);

/// The rows, in the order given. Needs a bounded width; rows is non-empty.
class WheelCrossingResults extends ConsumerWidget {
  const WheelCrossingResults({Key? key, required List<Crossing> rows});
}
```

- `glyph_cells.dart` holds `GlyphBox`, `BodyNameCell(body:)`, `SignNameCell(sign:, showName:)` (nullable sign, as today) and `MotionCell(motion:)`, moved unchanged from the positions table and not exported from the package.
- New strings: `crossingsColumnDateTime` ("Local date and time" / "תאריך ושעה מקומיים", kit `localDateTime`), `crossingsRowMove(body, sign)` (P12). Column headings reuse `tableColumnBody`, `tableColumnSign`, `crossingsFilterDegree`, `tableColumnMotion`. Add kit `localDateTime` → `crossingsColumnDateTime` to `screen_copy_test.dart`.
- New tokens in `ZodiannSize`: `crossingListMaxHeight = 590`, `crossingFadeHeight = 64`, `crossingRowPaddingBlock = 10`, `crossingRowLineGap = 2`, `crossingRowGlyph = 18`, `crossingRowGlyphBox = 26`, `crossingRowEndGap = 6`; table flexes, declared `static const double` (`ZodiannTableColumn.flex` is `double?`), `crossingTableDateFlex = 345`, `crossingTableBodyFlex = 292`, `crossingTableSignFlex = 305`, `crossingTableDegreeFlex = 177`, `crossingTableMotionFlex = 271`.

**Layout:**
- Both forms: `ConstrainedBox(maxHeight: crossingListMaxHeight)` around a min-size `Column`; the rows are a `Flexible(ListView.builder(shrinkWrap: true, padding: EdgeInsets.zero))` (without it the list takes the screen's `MediaQuery` padding: the app shell draws behind the top bar), so they stay lazy and a short list takes only its height.
- Table: `ZodiannTableHeader` above `ZodiannTableRow(columns:, isLast:)`. Date cell: date, two spaces, time in `text3`, laid out left to right.
- The date and the time are never cut or broken inside: each scales down (`FittedBox(fit: BoxFit.scaleDown)`), aligned `AlignmentDirectional.centerStart`, in the table cell and the list, so in Hebrew they sit at the right edge. Table cell: one `FittedBox` around one `Text.rich` (date, two spaces, time). List: a `Wrap` of two `FittedBox`es, date then time, so the line breaks only between them. LTR is set with `Text.textDirection`, not with a `Directionality` around the `FittedBox`.
- List (kit `.xrow`): padding 10 / `s4`, column gap `s3`, `line-soft` rule under every row but the last. Body glyph (18 in a 26 box, body colour) | date and time (body style, 500, time `text3`) over `crossingsRowMove` (12, `text2`) | sign glyph (`positionsSignGlyph`, element colour), degree (500), `℞`. Text wraps rather than overflows.
- Each row is one semantics node. Glyphs are excluded from semantics, except that the table's cells keep their current labels; the list's `℞` speaks `motionRetrograde` or `motionMean`.
- Fade: a bottom-aligned `IgnorePointer` gradient from transparent to `surface`, present only while the scroll metrics report `extentAfter > 0` (listen to `ScrollMetricsNotification` and `ScrollNotification`).
- Times are shown in `ref.watch(wheelTimeZoneProvider)`.

- [ ] **Step 1: Write the failing `crossing_row_test.dart`:**
  - `crossingDisplayInstant` of `…07:36:59.700Z` is `…07:37:00Z`; of `…07:36:59.400Z` is `…07:36:59Z`; of `2016-12-31T23:59:59.999999Z` is `2017-01-01T00:00:00Z`.
  - node with `retrograde: true` or `false` → `meanRetrograde`; Mercury `true` → `retrograde`; Mercury `false` → `direct`.
  - degree 240 → Sagittarius 0; degree 359 → Pisces 29; degree 0 → Aries 0.
- [ ] **Step 2: Write the failing `wheel_crossing_results_test.dart`** (zone UTC+2; rows built by hand):
  - widths 390 and 1000 and 1100: no `ZodiannTableHeader`, the row shows `Sun → Sagittarius` and `0°`; widths 1101 and 1440: header labels `Local date and time`, `Body`, `Sign`, `Degree`, `Motion` (NFR-C2).
  - a crossing at 05:36Z on 2026-11-22 shows `22/11/2026` and `07:36` in English, `22.11.2026` and `07:36` in Hebrew, and in Hebrew the Hebrew body and sign names joined by `←`.
  - in `RuleZone.israel2026()` a July crossing shows UTC+3 local time and a December one UTC+2.
  - motion: table shows `Direct`, `℞ Retrograde`, `℞ Mean`; the list shows `℞` on the last two only.
  - rows appear in the given order.
  - each form: one semantics node per row; the list's `℞` is spoken as `Retrograde` or `Mean`.
  - under `MediaQuery` padding top 80 and bottom 34, the first row starts directly under the header (table) and at the top of the area (list).
  - at view 1440, panel width 1392 placed at x 24: header label left edges are within 4 px of 41, 386, 678, 983, 1160 (`01-zodiac-wheel_desktop_en_dark.png`).
  - list at 390: a row is 61 ± 3 high.
  - 2,500 rows: the area is 590 high and fewer than 40 rows are built; 3 rows: the area is shorter than 590.
  - fade present at the top of a long list; after scrolling to the end it is gone and the last row's rect lies inside the area; no fade for 3 rows; a drag starting on the fade scrolls the list.
  - Review Focus 4: width 320, text scale 2.0, Hebrew and English, Mercury in Sagittarius: no exception; the date and the time are each one line; date and degree are laid out LTR; in Hebrew the date's right edge equals the second line's right edge.
  - width 1101, text scale 2.0: the whole date and time are painted, with no ellipsis.
- [ ] **Step 3: Run** `cd packages/feature_wheel && flutter test test/crossings`. Expected: FAIL, symbols undefined.
- [ ] **Step 4: Move the cells** to `glyph_cells.dart` and run `flutter test test/table`. Expected: PASS, unchanged tests.
- [ ] **Step 5: Add the strings and tokens**, run `cd packages/shared_ui && flutter gen-l10n`, then implement `crossing_row.dart` and `wheel_crossing_results.dart`.
- [ ] **Step 6: Run** `cd packages/feature_wheel && flutter test`, `cd packages/shared_ui && flutter test test/l10n`, and from the root `dart test test/architecture`. Expected: PASS.
- [ ] **Step 7: Commit** `feat(ZOD-WHL-021): draw the crossings as a table or a list`.

### Task 4: The panel, its states and the counter

**Files:**
- Create: `packages/feature_wheel/lib/src/crossings/wheel_crossings_panel.dart`
- Modify: `lib/feature_wheel.dart`, both ARB files and the generated files, `packages/shared_ui/test/l10n/screen_copy_test.dart`
- Test: `packages/feature_wheel/test/crossings/wheel_crossings_panel_test.dart`, `packages/feature_wheel/test/support/crossing_ports.dart`, `crossings_harness.dart` (add `pumpCrossingsPanel`)

**Interfaces:**
- Consumes: `WheelCrossingFilters`, `crossingQueryFor`, `checkCrossingDates`, `crossingDateBounds`, `CrossingSearch`, `WheelCrossingResults`, `wheelCrossingSearchProvider`.
- Produces: `class WheelCrossingsPanel extends ConsumerStatefulWidget { const WheelCrossingsPanel({Key? key}); }` — needs a bounded width.
- New strings: `crossingsTitle` ("Degree crossings" / "מעברי מעלות", kit `crossings`; add it to `screen_copy_test.dart`) and the O2 table, whose ARB descriptions say they are owner-approved exceptions to the kit-only copy rule, as `rangeDataUnavailable`'s does. `crossingsCount` is an ICU plural (`=1`, `other`) with `count` an int, `decimalPattern`.

**Behaviour:** `rangeOutsideSupported` takes `formatWallDate` of `crossingDateBounds(zone)`'s two dates. The state owns a `CrossingSearch` over `ref.read(wheelCrossingSearchProvider)` and disposes it. It watches only the filter (`ref.listenManual(wheelStateProvider.select((s) => s.crossingFilter), …, fireImmediately: true)`) and requests `crossingQueryFor(filter, ref.read(wheelTimeZoneProvider))`; nothing else triggers a query. The panel is `ZodiannPanel(bodyPadding: EdgeInsets.zero, clipBehavior: Clip.antiAlias, head: ZodiannPanelHead(title:, meta: counter or null))` over a column of `WheelCrossingFilters` and the results area. A state that is not "rows" is one centred line (small, `text2`, padding `s5`) marked as a live region.

**Test ports** (`crossing_ports.dart`): an `EphemerisPort` from `longitude(days)` and `speed(days)` since `DateTime.utc(2026)`, recording the set of bodies asked. It applies `normalizeDegrees` to the longitude. Do not use `FakePort` for queries: it steps by the hour.

- [ ] **Step 1: Write the failing tests.** The runner in most tests is `(q) async => queryCrossings(port, q)`; assert once that the recorded query has `allRows == false`. "Rows say Moon" is looked for inside `WheelCrossingResults` only (the body field says it too).
  - **Moon exclusion (criterion 3):** linear port `longitude = d`, `speed = 1`. Default filter → bodies asked are exactly `AllExceptMoon().included`, no row says `Moon`. Choose `Moon` in the body menu → bodies asked since are `{Body.moon}`, rows say `Moon`. Back to "All except the Moon" → the Moon is not asked and no row says it.
  - **Retrograde triple crossing (criterion 2):** `x = d − 60`, `longitude = 15 + x(x² − 900)/20000`, `speed = (3x² − 900)/20000`. Zone UTC+2 (the first crossing solves to a hair before midnight UTC). Filter: Mercury, 21/01/2026 to 11/04/2026, Aries, 15° → counter `3 crossings`, three rows dated 31/01, 02/03, 01/04/2026 in that order, motion Direct, ℞ Retrograde, Direct.
  - **Cap and counter (criterion 1):** a runner answering 2,500 hand-built rows with `total: 3412` → counter `3,412 crossings`, the list's item count is 2,500.
  - `total: 1` → `1 crossing` / `מעבר אחד`; `total: 0` → `0 crossings` and `crossingsNone`, no table.
  - computing: an unanswered runner → `crossingsComputing`, no counter; after a later filter change the old rows are gone until the new answer.
  - messages (P5), each with no counter and no table: rejected `endBeforeStart` with in-range dates → `crossingsDatesNotSearchable`; with a mutable fake zone, set From and To to 31/12/1899 under UTC−1, switch the zone to UTC+2, change the degree, and have the runner answer `Rejected(outsideSupportedRange)` → `rangeOutsideSupported`; failure `OutOfCoveredRange` → `rangeDataUnavailable`; `OutsideSupportedRange` → `rangeOutsideSupported`; `CrossingUnexplainedJump` → `crossingsFailed`; a throwing runner → `crossingsFailed`.
  - playback and a pointer drag (`play()`, `setPointerLongitude`) cause no further query.
  - removing the panel while the runner is unanswered, then answering → no exception.
- [ ] **Step 2: Run** `cd packages/feature_wheel && flutter test test/crossings/wheel_crossings_panel_test.dart`. Expected: FAIL.
- [ ] **Step 3: Add the strings, regenerate, implement the panel.**
- [ ] **Step 4: Run** `flutter test` in `packages/feature_wheel`, `flutter test test/l10n` in `packages/shared_ui`, and from the root `dart test test/architecture`. Expected: PASS.
- [ ] **Step 5: Commit** `feat(ZOD-WHL-021): add the degree-crossings panel`.

### Task 5: Verify, hand off, record

**Files:** Modify the task files of ZOD-WHL-021, 022, 025, ZOD-NFR-001, ZOD-L10-010, ZOD-XLS-013; `docs/development/TASKS.md`; `docs/PROGRESS.md` (also close the open Pluto item under Blockers, saying how and that no device run covers it).

- [ ] **Step 1: Run, one at a time, with that SDK folder on `PATH`:** `dart run melos run lint`, then `dart run melos run test:prepare`, then `flutter test` / `dart test` for `shared_ui`, `feature_wheel`, `apps/astro_mobile`, `astro_core`, `ephemeris_astronomy`, and `dart test test/architecture` at the root. Expected: exit 0 each.
- [ ] **Step 2: Independent whole-branch review** (`superpowers:requesting-code-review`); fix important findings test-first.
- [ ] **Step 3: Write the hand-off notes:**
  - ZOD-WHL-025: place `WheelCrossingsPanel` (replaces the ZOD-WHL-020 note about a head and `WheelCrossingFilters`); device check: the real isolate search with the Swiss files, a drag staying smooth during a long query, the nested scroll of the list inside the phone page, a real retrograde triple crossing, both languages. Keep the panel's state across layout changes (a stable key): "one query at a time" holds per panel, and a remount starts another.
  - ZOD-WHL-022: add the tap to `WheelCrossingResults` rows; set the time to `crossingDisplayInstant`, which differs from its criterion's "exact crossing moment" by up to 0.5 s (022 settles it); decide whether playback pauses.
  - ZOD-NFR-001: the isolate call is `_searchInIsolate` in `ephemeris_wiring.dart`; one query at a time (`CrossingSearch`). The `Isolate.run` part of its description is done; progress and Stop remain.
  - ZOD-L10-010: rows format through `formatWallDate` and `formatWallTime`.
  - ZOD-XLS-013: the Export button goes in this panel's head `end`.
- [ ] **Step 4: Update the task status** (criteria ticked on host evidence only, saying so), `TASKS.md` and `PROGRESS.md` (commands, results, code head).
- [ ] **Step 5: Commit, scan `git log -p origin/main..HEAD` for device identifiers and personal data, push, open the PR**, record its link.

## Execution notes

Sequential, in the current session: Tasks 2 to 4 build on each other's interfaces, so no subagent split is justified.

## Risks

- O4 covers the Pluto cache (four segments, 1900 to 2100). A source scan found it is the only mutable global of the library written on the paths the shim uses (the others: the user-star table, the delta T function pointer, `Astronomy_Constellation`'s locals). No device run covers concurrent calls.
- The isolate search is proven on the host with fake sources only. The real native libraries inside an isolate through this path are checked on a device at ZOD-WHL-025.
- On a phone the 590 px list scrolls inside the scrolling page; reaching the page from the end of the list needs a second drag outside it. The design shows only a still frame. ZOD-WHL-025 checks it on a device.
- ZOD-CRS-004's speed criterion is still open: a 3,660-day query has been timed only on one fast phone.

## Plan review

**Round 1 (plan-reviewer, on `a52c67f`): Needs user decision.**

| ID | Severity | Finding | Done |
|---|---|---|---|
| C1 / D1 | Critical | the background query can race the UI thread in the backup library (Pluto) | owner chose the startup warm-up (O4); applied in Task 1 |
| I1 | Important | the inner `ListView` would take the top bar's height as padding | applied |
| I2 | Important | no test showed the query runs off the UI thread | applied |
| I3 | Important | a superseded query that fails was untested | applied |
| I4 | Important | large text and Hebrew could cut or misalign the date | applied |
| M1 to M11 | Minor | time formatter, DST case, node case, flex type, semantics test, Hebrew wording, kit copy test, test recipes, outside-bounds recipe, hand-offs, a needless test file | all applied |

**Round 2 (focused, `a52c67f..01f7b93`): Approve.** No Critical or Important finding. Six Minor, all applied: the scale-down arrangement of date and time, the order of the warm-up assignments and its test, the outside-bounds recipe, the shared_ui and architecture test runs, the audit wording, the P8 wording.

Open items: none.
