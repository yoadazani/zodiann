# ZOD-WHL-008 - Build the aspect legend

## Metadata

- **ID:** ZOD-WHL-008
- **Category:** [Zodiac Wheel](../README.md#zodiac-wheel) (`zodiac-wheel/`)
- **Phase:** Phase 2
- **Priority:** Low
- **Status:** Done (see task notes)
- **Scope:** MVP

## Description

Build the small legend explaining the three chord colors, positioned beside the readout on desktop and below it on phone.

## Implementation Details

- Three rows: Conjunction (amber line swatch), Sextile/Trine (turquoise), Square/Opposition (red) — exact labels from the mockup.
- Responsive placement per MASTER.md §7.1 (beside readout on desktop, below on phone).

## Design Reference

`design-reference/zodiann/screens/01-zodiac-wheel_desktop_en_dark.png` (legend beside the "Under the pointer" readout, bottom-right of the wheel panel); `design-reference/zodiann/DESIGN_DECISIONS.md` D7 for rationale (keeps chords readable without opening About).

## Acceptance Criteria

- [x] Legend matches the reference screenshot's three rows, colors, and copy.
- [x] Responsive placement (beside on desktop, below on phone) matches `responsive/mobile/zodiac-wheel_mobile_*`.

## Dependencies

- [ZOD-WHL-007](../zodiac-wheel/ZOD-WHL-007-render-aspect-chords-on-the-inner-disc.md) — Render aspect chords on the inner disc
- [ZOD-UI-003](../shared-ui-design-system/ZOD-UI-003-implement-spacing-radius-elevation-and-sizing-tokens.md) — Implement spacing, radius, elevation, and sizing tokens

## Specification References

- WH-6
- DESIGN_DECISIONS.md D7
- MASTER.md §7.1

## Notes

- **From ZOD-ASP-001 (2026-12-01):** take the three swatch colours from `AspectColors.colorFor` (`shared_ui`), the same mapping the chords use.
- **Done 2026-12-06 (host).** `AspectLegend` (three rows, swatch colours from `AspectColors.colorFor`, names from `aspectName`, the pair joined by the new `aspectLegendPair` string) and `WheelReadoutPanel` (the readout with the legend beside it on desktop, level with its bottom edge, and below it on tablet and phone; owner decision 2026-12-06: this task owns the placement). Plan: `docs/plans/ZOD-WHL-008-aspect-legend.md`.
- **Criteria 1 and 2, scope note:** verified by widget tests and by comparison with Chrome's measurement of the kit's legend and readout (`test/fixtures/aspect_legend/`, EN and HE at 1440, 1000 and 390). That is **not an on-device verification**: nothing mounts the legend on a screen before ZOD-WHL-025, which carries the on-device check.
- **Differences from the kit:** on a phone whose content is narrower than the three labels need (about 327 px; large text included) the rows stack, where the kit overflows; rows are 17 px high, the kit's 17.4.
- **For ZOD-WHL-025:** place `WheelReadoutPanel(longitudes: …)`; it holds the readout and the legend. Padding, the `line-soft` rule and the 250 px tablet column stay with the screen.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Zodiac Wheel" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
