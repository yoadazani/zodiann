# ZOD-WHL-020 - Build the degree-crossings filter row

## Metadata

- **ID:** ZOD-WHL-020
- **Category:** [Zodiac Wheel](../README.md#zodiac-wheel) (`zodiac-wheel/`)
- **Phase:** Phase 2
- **Priority:** High
- **Status:** Done
- **Scope:** MVP

## Description

Build the filter controls for the degree table: body, date range (up to 3,660 days), sign, and degree-within-sign.

## Implementation Details

- Fields: Body (default "All except the Moon"), From, To (date range capped at 3,660 days — enforced here as a UI-level validation in addition to the core cap in [ZOD-CRS-004](../computation-engine/ZOD-CRS-004-implement-the-degree-crossing-query-api-range-body-filter-product.md)), Sign ("Any sign" default), Degree (0–29, default 0°).
- Default state on load: all planets (Moon excluded), today through one year ahead.
- Desktop: one row (Body 1.3fr, From, To, Sign, Degree .7fr per MASTER.md's fr-unit layout). Tablet/phone: two columns.

## Design Reference

`design-reference/zodiann/screens/01-zodiac-wheel_desktop_en_dark.png` "Degree crossings" filter row (Body/From/To/Sign/Degree); `design-reference/zodiann/MASTER.md` §7.3 "Degree crossings" bullet for the exact fr-unit column layout and the tablet/phone two-column fallback.

## Acceptance Criteria

- [x] Default filter state matches the spec exactly (all except Moon, today → +1 year).
- [x] Selecting a date range beyond 3,660 days is rejected or clamped with a clear message (NFR-R2).
- [x] Layout matches the fr-unit proportions on desktop and the two-column form on tablet/phone.

## Dependencies

- [ZOD-UI-005](../shared-ui-design-system/ZOD-UI-005-implement-the-input-field-component.md) — Implement the input/field component
- [ZOD-UI-006](../shared-ui-design-system/ZOD-UI-006-implement-the-segmented-control-component.md) — Implement the segmented control component
- [ZOD-CRS-004](../computation-engine/ZOD-CRS-004-implement-the-degree-crossing-query-api-range-body-filter-product.md) — Implement the degree-crossing query API (range, body filter, product limits)

## Specification References

- WH-16
- MASTER.md §7.3

## Notes

- **From ZOD-L10-007 (2026-11-14):** the sign filter's state stores `ZodiacSign` values (JSON `ZodiacSign.name`), never a display name. Labels come from `signName`.
- **From ZOD-CRS-004 (2026-11-29):** read `CrossingQuery.maxSpan`. The span is elapsed time, so local dates 3,660 calendar days apart can be an hour over across a clock change: adjust the end instant. Handle each `CrossingQueryRejectionReason`, `outsideSupportedRange` with the `rangeOutsideSupported` message ([record](../../decisions/ZOD-FND-011-ephemeris-data-file-coverage-range.md), section 10); the default "today to one year ahead" is clamped near 2100 (same record, sections 11 and 12).
- **Start condition (owner decision, 2026-11-29):** this task may start once ZOD-CRS-004 has its implementation, host tests and independent code review passed, even while its criteria 2 and 4 are open (met, `7a57df7`; `fe56900` changed the device test only). Its other dependencies still apply.
- **Done on the host (2026-12-07, code head `f2fed8b`):** the three criteria are verified by host tests only. Nothing mounts the row before [ZOD-WHL-025](ZOD-WHL-025-implement-responsive-wheel-screen-layout-desktop-tablet-phone.md), so there is no device check yet. A range over the limit is rejected with a message, not clamped.
- **Large text (2026-12-20):** at 320 dp and text scale 2.0 the mode bar and step control labels, the Positions table, select values, the timezone label and the Time digits were recorded as open (see `docs/PROGRESS.md`). The segmented-control part is now owned by [ZOD-UI-016](../shared-ui-design-system/ZOD-UI-016-make-the-segmented-control-adaptive-at-large-text-and-narrow-widths.md); the rest (table, selects, timezone label, Time digits) is covered by the large-text criterion of [ZOD-NFR-012](../performance-accessibility-reliability/ZOD-NFR-012-conduct-full-responsive-qa-sweep-portrait-landscape-phone-tablet.md).
- **Reading of the 3,660-day cap:** From and To both count, so the latest accepted To is From plus 3,659 calendar days. Where a clock change makes that range an hour longer than `CrossingQuery.maxSpan`, the end instant is trimmed, not the date.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Zodiac Wheel" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
