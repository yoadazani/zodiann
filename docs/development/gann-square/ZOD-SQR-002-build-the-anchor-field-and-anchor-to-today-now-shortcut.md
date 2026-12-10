# ZOD-SQR-002 - Build the anchor field and "Anchor to today/now" shortcut

## Metadata

- **ID:** ZOD-SQR-002
- **Category:** [Gann Square of Nine](../README.md#gann-square) (`gann-square/`)
- **Phase:** Phase 3
- **Priority:** Critical
- **Status:** Done (host; see task notes)
- **Scope:** MVP

## Description

Build the mode-dependent anchor input (hidden in numbers mode) and its shortcut button.

## Implementation Details

- Dates mode: date field, "Anchor to today" button. Date-and-time mode: date+time-to-the-minute field, "Anchor to now" button. Numbers mode: no anchor field at all (center is always 1) — per DESIGN_DECISIONS D15.
- Default anchor: today at 00:00.
- Shortcut button sets the field to the current moment (matching field precision for the mode).

## Design Reference

`design-reference/zodiann/screens/02-square-of-nine_dates_desktop_en_dark.png` "Anchor" field + "Anchor to today" button; `design-reference/zodiann/DESIGN_DECISIONS.md` D15 for the numbers-mode-hides-anchor rule (explicitly does **not** resolve the related open Excel numeric-anchor question, which stays open per §6).

## Acceptance Criteria

- [x] Anchor field and shortcut button are hidden entirely in numbers mode.
- [x] Default anchor on first open is today at 00:00.
- [x] Shortcut button correctly sets today/now depending on mode.

## Dependencies

- [ZOD-UI-005](../shared-ui-design-system/ZOD-UI-005-implement-the-input-field-component.md) — Implement the input/field component
- [ZOD-UI-004](../shared-ui-design-system/ZOD-UI-004-implement-the-button-components-primary-secondary-accent-outline-quiet.md) — Implement the button components (primary, secondary, accent-outline, quiet, danger) and their states
- [ZOD-SQR-001](../gann-square/ZOD-SQR-001-build-the-mode-switcher-with-state-preservation.md) — Build the mode switcher with state preservation

## Specification References

- SQ-5
- DESIGN_DECISIONS.md D15

## Notes

- Hand-off from ZOD-SQR-001: the anchor joins `SquareState` in `feature_square` (the screen's one provider, ARCH-3), and `SquareController.setMode` must keep it across a mode switch. The field reads `mode` from `squareStateProvider`; ZOD-SQR-001 adds no visibility helper.

- 2026-11-12 (product-owner decision, during ZOD-GAN-003 planning): in **date-and-time mode** the anchor field shows the anchor in the **device's current time zone**, so it always matches the center cell. Follow ZOD-GAN-003's time-zone rule: cells are shown in the device zone, with absolute steps. Example: after travelling to London, a saved `1.11.2026 00:00 (+02:00)` anchor shows as `31.10.2026 22:00`. In **dates mode** the field shows the anchor's own calendar date, which is unaffected by travel.

- Plan: [`docs/plans/ZOD-SQR-002-anchor-field.md`](../../plans/ZOD-SQR-002-anchor-field.md). Verified on the host only: nothing mounts the field until ZOD-SQR-020.
- Built: `SquareState.anchor` (an `OffsetDateTime`, always present, kept across every mode switch), `SquareController.setAnchor` and `anchorToCurrent`, `squareClockProvider` and `squareTimeZoneProvider` (injection providers on the Square's ARCH-3 allowlist), the pure `square_anchor.dart` and `square_anchor_text.dart`, and `SquareAnchorField`.
- Rules: in dates mode a typed date is that day at 00:00 (any time of day is dropped); date-and-time mode reads typed text as device wall-clock time and refuses a time the zone skips; a skipped local midnight gives the instant of the clock change (the first valid time of that day); anchor years 0001 to 9999 and nothing narrower (FND-011); the calendar and time pickers open from the field's icon, as the wheel's field does, with the wheel's wording for the non-kit strings.
- The text formats are an interim copy of the wheel's; ZOD-L10-010 centralises them.
- The field's width and the row's wrapping belong to ZOD-SQR-019 and ZOD-SQR-020; this field sizes itself (210 dp desktop, 190 dp tablet, flexible on a phone) and puts the button under the input at large text.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Gann Square of Nine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
