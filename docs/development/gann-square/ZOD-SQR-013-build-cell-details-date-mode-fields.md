# ZOD-SQR-013 - Build cell details: date-mode fields

## Metadata

- **ID:** ZOD-SQR-013
- **Category:** [Gann Square of Nine](../README.md#gann-square) (`gann-square/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** Done (host; see task notes)
- **Scope:** MVP

## Description

Add the date-block fields that appear only in dates and date-and-time modes.

## Implementation Details

- Full weekday date (plus time in hour mode) on a `bg-raised` block, e.g., "Monday, 31 August 2026."
- Below it, distance from the anchor: "138 days after the anchor" (dates mode) or "204 hours after the anchor" (hour mode).
- Hebrew compass phrases (if localizing direction text) take the adjective form, e.g., "צפונית למרכז" (north of center) — not a literal word-for-word translation (L10N cross-reference).

## Design Reference

`design-reference/zodiann/screens/02-square-of-nine_dates_desktop_en_dark.png` ("Monday, 31 August 2026" / "138 days after the anchor" block); `design-reference/zodiann/MASTER.md` §8.3 "Date block".

## Acceptance Criteria

- [x] Date block appears only in dates/date-and-time modes, never numbers mode.
- [x] "N days/hours after the anchor" value matches ZOD-GAN-003's distance computation exactly.

## Dependencies

- [ZOD-SQR-012](../gann-square/ZOD-SQR-012-build-cell-details-core-fields.md) — Build cell details: core fields
- [ZOD-GAN-003](../computation-engine/ZOD-GAN-003-implement-gann-date-number-mapping-per-mode.md) — Implement Gann date/number mapping per mode

## Specification References

- SQ-18
- MASTER.md §8.3
- MASTER.md §13 (Hebrew compass phrase form)

## Notes

- **From ZOD-L10-007 (2026-11-14):** the Hebrew adjective forms of the compass directions (מערבית, צפון-מערבית …, kit.js `HE_ADJ`) aren't provided by `directionName`. Add screen keys, for example an ICU `select` on `CompassDirection.name`.
- **From ZOD-SQR-012 (2026-12-11):** insert the date block between `SquareCellHead` and `SquareCellRows` in `SquareCellDetails`. The Hebrew adjective forms of the compass directions already exist as `squareCompassTowards`; do not add a second set.
- **From ZOD-SQR-013 (2026-12-12):** **Done (host).** Plan `docs/plans/ZOD-SQR-013-cell-details-date-block.md`. `SquareCellDate` and `squareCellDateLines` in `feature_square`, `longDate` in `shared_ui`; the block agrees with the cell labels (same mapping, zone and step). No device check is possible until ZOD-SQR-020 mounts the panel. Deferred review minors: the narrow-panel test has no date-and-time string and does not assert that the date wraps; the class docs of `SquareCellDate` and `SquareCellDetails` do not say they need the date symbols the Material delegates load.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Gann Square of Nine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
