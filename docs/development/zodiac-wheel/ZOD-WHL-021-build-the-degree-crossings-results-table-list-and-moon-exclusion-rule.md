# ZOD-WHL-021 - Build the degree-crossings results table/list and Moon-exclusion rule

## Metadata

- **ID:** ZOD-WHL-021
- **Category:** [Zodiac Wheel](../README.md#zodiac-wheel) (`zodiac-wheel/`)
- **Phase:** Phase 2
- **Priority:** Critical
- **Status:** Done
- **Scope:** MVP

## Description

Render the filtered, sorted crossing results, with the "Moon excluded from All" rule enforced end-to-end (not just at the core query level).

## Implementation Details

- Desktop/tablet-landscape: table with columns Local date and time (date + two spaces + time in `text-3`), Body, Sign, Degree, Motion.
- Phone/tablet-portrait: two-line list row — body glyph | date/time over "Body → Sign" | sign glyph, degree, ℞ — per D9's explicit column-count rationale (5 columns don't fit a phone, NFR-C2).
- Rows sorted by time; up to 2,500 shown; a counter shows the true total (e.g., "43 crossings") even when capped.
- A retrograde body crossing the same degree multiple times produces one row per crossing, each separately marked (WH-18).
- The Moon never appears when "All" is selected (WH-20) — selecting the Moon explicitly is the only way to see its rows.
- List fades out at the bottom edge of its scroll area (visual treatment from the mockup).

## Design Reference

`design-reference/zodiann/screens/01-zodiac-wheel_desktop_en_dark.png` (full crossings table, "43 crossings" counter); `design-reference/zodiann/responsive/mobile/zodiac-wheel_mobile_*` for the two-line list variant; `design-reference/zodiann/MASTER.md` §7.3 "Degree crossings" and `DESIGN_DECISIONS.md` D9.

## Acceptance Criteria

- [x] Rows are sorted by time, capped at 2,500, with an accurate true-total counter.
- [x] A known retrograde triple-crossing produces three distinct, individually-marked rows.
- [x] "All" selection never includes the Moon; explicit Moon selection does include it.
- [x] Phone/tablet-portrait renders the two-line list, not the 5-column table (NFR-C2).

## Dependencies

- [ZOD-WHL-020](../zodiac-wheel/ZOD-WHL-020-build-the-degree-crossings-filter-row.md) — Build the degree-crossings filter row
- [ZOD-CRS-004](../computation-engine/ZOD-CRS-004-implement-the-degree-crossing-query-api-range-body-filter-product.md) — Implement the degree-crossing query API (range, body filter, product limits)
- [ZOD-UI-010](../shared-ui-design-system/ZOD-UI-010-implement-the-table-component-header-rows-hover-selected.md) — Implement the table component (header, rows, hover, selected)

## Specification References

- WH-16
- WH-17
- WH-18
- WH-20
- NFR-C2
- DESIGN_DECISIONS.md D9

## Notes

- **From ZOD-WHL-018 (2026-12-06):** the column headings and motion words already exist as shared strings, in English and Hebrew: `tableColumnBody`, `tableColumnSign`, `tableColumnPosition`, `tableColumnMotion`, `motionDirect`, `motionRetrograde`, `motionMean` (kit.js `body`, `sign`, `position`, `motion`, `direct`, `retro`, `mean`); reuse them. The `℞` mark is drawn in `asp-hard` weight 600 in `ZodiannTextStyles.glyph` (see `wheel_positions_table.dart`, `_MotionCell`), and the glyph sizes in the Body and Sign cells are the `ZodiannSize.positions*` tokens (kit `.body-cell`, `.sign-cell`).

- **From ZOD-UI-010 (2026-11-23):** for up to 2,500 rows compose `ZodiannTableHeader` above a `ListView.builder` of `ZodiannTableRow(columns: …, isLast: …)`; `ZodiannTable` is the eager form. Table semantics roles exist only inside `ZodiannTable` (Flutter 3.50 asserts a row without a table parent), so this list has none: give it a labelled list semantics here if it needs them. Long plain cell text ellipsizes on one line; a cell that wraps overrides that.
- **Button touch target (ZOD-UI-004, D3 / U2):** `ZodiannButton` takes max(drawn, 44) layout height and max(drawn width, 44) width. A container sized by its content grows by 6 (small) / 2 (regular) px per side compared with the mockup unless its padding absorbs the margin (e.g. the crossings panel head 56 → 68). Very short labels (small "OK", "1") get transparent side margins.
- **From ZOD-CRS-003 (2026-11-29):** a touch and a leap-second jump are ordinary `Crossing` rows. Round to the second for display only; rounding a jump's moment to the nearest second shows the instant after the leap second. The node's rows are all retrograde, and the table shows them as mean ℞ (spec "Retrograde").
- **From ZOD-CRS-004 (2026-11-29):** call `queryCrossings`. Show `total`, not the row count; never show `CrossingQueryRejected` or `CrossingQueryFailed` as an empty table; a failure holding `OutsideSupportedRange` or `OutOfCoveredRange` uses the ZOD-FND-011 messages. Under filters that always set a degree the 2,500 cap is not reached (estimate, about 1,600 rows at most).
- **Start condition (owner decision, 2026-11-29):** this task may start once ZOD-CRS-004 has its implementation, host tests and independent code review passed, even while its criteria 2 and 4 are open (met, `7a57df7`; `fe56900` changed the device test only). Its other dependencies still apply.
- **From ZOD-EPH-005 (2026-11-30):** take a row's sign and degree from `Crossing.degree`, not by splitting the longitude at the crossing moment, which can sit just below the degree and floor to the one before.
- **From ZOD-EPH-006 (2026-12-01):** the backup source now has the primary's leap-second steps from 1972, a 26 ms step at 1972-01-01, and small steps before it (up to 88 ms, at its delta T joins). A crossing search on the backup near the pre-1972 ones is untested. [Record](../../decisions/ZOD-EPH-006-backup-time-scale.md) section 3.
- **From ZOD-WHL-020 (2026-12-07):** watch `wheelStateProvider.select((s) => s.crossingFilter)` (valid when it was set), build the query with `crossingQueryFor(filter, ref.read(wheelTimeZoneProvider))` and run it in an isolate. Handle `CrossingQueryRejected`: a zone change after the filter was set, or From equal to To on a day the zone skipped entirely (Samoa, 30 December 2011), is rejected as `endBeforeStart` although the dates are not reversed, so do not word the message from that reason alone (`checkCrossingDates` tells an unsupported date apart). Print the Degree column with `wholeDegree`.
- **Done on the host (2026-12-08, code head `3bd14fd`):** the four criteria are verified by host tests only; the retrograde triple crossing uses a synthetic motion. Nothing mounts the panel before [ZOD-WHL-025](ZOD-WHL-025-implement-responsive-wheel-screen-layout-desktop-tablet-phone.md), so there is no device check yet. The row date uses the app's date format and the messages that are not in the kit are owner-approved (plan decisions O1 and O2).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Zodiac Wheel" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
