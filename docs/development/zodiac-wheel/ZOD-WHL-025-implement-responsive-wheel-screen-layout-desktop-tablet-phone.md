# ZOD-WHL-025 - Implement responsive wheel-screen layout (desktop/tablet/phone)

## Metadata

- **ID:** ZOD-WHL-025
- **Category:** [Zodiac Wheel](../README.md#zodiac-wheel) (`zodiac-wheel/`)
- **Phase:** Phase 2
- **Priority:** High
- **Status:** Not Started
- **Scope:** MVP

## Description

Arrange the wheel panel, readout, Time panel, Positions table, and Degree crossings panel per breakpoint.

## Implementation Details

- Desktop: grid `1fr | 470`; wheel panel spans two rows on the start side; Time and Positions stack on the end side; Degree crossings spans full width below.
- Tablet: wheel panel full width with a 250px readout column beside it; Time full width; Positions and Degree crossings side by side (crossings as a list).
- Phone: single column stack — wheel, readout + aspect legend, Time, Positions, Degree crossings.

## Design Reference

`design-reference/zodiann/MASTER.md` §7.1 "Layout" (exact grid/stacking rules per breakpoint); `design-reference/zodiann/screens/01-zodiac-wheel_desktop_*`, `responsive/tablet/zodiac-wheel_tablet*`, `responsive/mobile/zodiac-wheel_mobile_*`.

## Acceptance Criteria

- [ ] Layout matches each breakpoint's screenshot (panel order, grid proportions, column counts).
- [ ] No horizontal page scroll is introduced at any breakpoint (NFR-C2).

## Dependencies

- [ZOD-WHL-001](../zodiac-wheel/ZOD-WHL-001-build-the-wheel-canvas-and-proportion-system.md) through [ZOD-WHL-022](../zodiac-wheel/ZOD-WHL-022-implement-tap-crossing-row-to-navigate-interaction.md)
- [ZOD-WHL-024](../zodiac-wheel/ZOD-WHL-024-build-the-compact-phone-tablet-wheel-drawing-variant.md) — Build the compact (phone/tablet) wheel drawing variant

## Specification References

- MASTER.md §6, §7.1
- NFR-C2

## Notes

- **From ZOD-WHL-010 (2026-12-06):** put `WheelDragModeBar` at the top of the wheel `ZodiannPanel`; it is a `ZodiannPanelHead` (control at the start, hint at the end edge, hint below the control on a phone), so add no second head. On a device, check that a drag started on the wheel in the scrolling phone page turns the wheel and a drag from beside the disc scrolls the page.
- **From ZOD-WHL-009 (2026-12-06):** place `UnderPointerReadout` below the wheel, pass it ZOD-WHL-014's positions, and test that a chip appears on the assembled screen. Kit padding 20 / 24 / 24 with a `line-soft` top rule, a 250 column beside the wheel on tablet, 16 on phone; the aspect legend beside or below. The readout uses a `LayoutBuilder`, so give it no intrinsic-sizing parent. It takes its sizes from the screen's width, not its own.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Zodiac Wheel" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
