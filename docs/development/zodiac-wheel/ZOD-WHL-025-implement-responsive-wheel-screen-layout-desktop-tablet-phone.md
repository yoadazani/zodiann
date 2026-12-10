# ZOD-WHL-025 - Implement responsive wheel-screen layout (desktop/tablet/phone)

## Metadata

- **ID:** ZOD-WHL-025
- **Category:** [Zodiac Wheel](../README.md#zodiac-wheel) (`zodiac-wheel/`)
- **Phase:** Phase 2
- **Priority:** High
- **Status:** Done (see task notes)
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

- [x] Layout matches each breakpoint's screenshot (panel order, grid proportions, column counts). *(Host: the panels' x, y and width, and the wheel, Time and Positions heights, are within 4 px (5 px vertical) of Chrome's measurement of the kit at 1440, 1180, 1101, 1000, 834 and 699, and renders at 1440, 834 and 390 were compared with the screenshots by eye. Known differences are listed in `test/fixtures/wheel_screen/README.md` and PROGRESS. Not compared on a device.)*
- [x] No horizontal page scroll is introduced at any breakpoint (NFR-C2). *(Host: no sideways scroll view and no overflow at 320, 390, 700, 834, 1099, 1100, 1180, 1440 and 1920, and at 320 with text at 2.0. Not checked on a device.)*

## Dependencies

- [ZOD-WHL-001](../zodiac-wheel/ZOD-WHL-001-build-the-wheel-canvas-and-proportion-system.md) through [ZOD-WHL-022](../zodiac-wheel/ZOD-WHL-022-implement-tap-crossing-row-to-navigate-interaction.md)
- [ZOD-WHL-024](../zodiac-wheel/ZOD-WHL-024-build-the-compact-phone-tablet-wheel-drawing-variant.md) — Build the compact (phone/tablet) wheel drawing variant

## Specification References

- MASTER.md §6, §7.1
- NFR-C2

## Notes

- **From ZOD-WHL-017 (2026-12-07):** on a device, check that 110 ms playback keeps up (each tick computes eleven positions, the aspects and the layout; not measured), that leaving the real wheel screen and backgrounding the app pause it, and the play button's look. The play slot is filled, so the ZOD-WHL-016 condition on it is met.
- **From ZOD-WHL-016 (2026-12-07):** place `WheelTransportRow` under `WheelStepControl`; it already holds the zone label. Do not ship its empty play slot without ZOD-WHL-017. Keep at least 4 px unclipped around the row for the focus ring. With large text and a long zone name the label wraps into a tall narrow column (no overflow); no design covers this.
- **From ZOD-WHL-015 (2026-12-07):** place `WheelStepControl` between the date field row and the transport row. Its 44 px slot already adds 2 px above and below the 40 px track, so take them out of the panel's gap below it. At tablet width it sits beside the field. Check it on a device (it is verified on the host only).
- **From ZOD-WHL-007 (2026-12-06):** the aspect chords are verified on the host only (screen-level tests and a Chrome-render comparison); this task carries the on-device check of ZOD-WHL-007 criterion 3 once `WheelScreen` is routed. Keep the "positions unavailable" line (ZOD-WHL-014) wherever the wheel is placed: a body without a position has no chord, and that line is how the chart is shown to be partial.
- **From ZOD-WHL-018 (2026-12-06):** mount `WheelPositionsTable(results: …)` in its own `ZodiannPanel` with `clipBehavior: Clip.antiAlias` and a head "Positions" with the meta "11 bodies" (neither string exists yet; the panel head is this task's). Pass it the same `Map<Body, EphemerisResult>` `WheelScreen` computes through `WheelPositionsCache` (never ask the port again, and do not read `wheelLongitudes` for it: the table needs the speeds). The table needs a bounded width and no `IntrinsicHeight`. It picks its layout from `MediaQuery.sizeOf(context).width` (compact density at 1100 and below, phone below 700), so mount it under the screen's own `MediaQuery`. Test that its rows appear on the assembled screen and that the selected row follows the pointer. Its on-device and screenshot match (ZOD-WHL-018 criterion 3) can only be checked once this task mounts it.

- **From ZOD-WHL-010 (2026-12-06):** put `WheelDragModeBar` at the top of the wheel `ZodiannPanel`; it is a `ZodiannPanelHead` (control at the start, hint at the end edge, hint below the control on a phone), so add no second head. On a device, check that a drag started on the wheel in the scrolling phone page turns the wheel and a drag from beside the disc scrolls the page.
- **From ZOD-WHL-009 (2026-12-06):** place `UnderPointerReadout` below the wheel, pass it ZOD-WHL-014's positions, and test that a chip appears on the assembled screen. Kit padding 20 / 24 / 24 with a `line-soft` top rule, a 250 column beside the wheel on tablet, 16 on phone; the aspect legend beside or below. The readout uses a `LayoutBuilder`, so give it no intrinsic-sizing parent. It takes its sizes from the screen's width, not its own.
- **From ZOD-WHL-008 (2026-12-06):** place `WheelReadoutPanel(longitudes: …)` instead of `UnderPointerReadout`; it already puts the aspect legend beside the readout (desktop, level with its bottom edge) or below it (tablet, phone), from the view width. It adds none of the panel padding, the `line-soft` rule or the 250 column. Its on-device and screenshot match (ZOD-WHL-008 criteria 1 and 2) can only be checked once this task mounts it.

- **From ZOD-WHL-006 (2026-12-07):** ℞ is verified on the host only; check it on a device once the wheel screen is mounted.
- **From ZOD-WHL-019 (2026-12-07):** pass `WheelPositionsTable` results computed from `WheelState.moment` and rebuilt in the same frame as the state changes (a row tap reads its target after the next frame). Check on a device: the row tap, the turn, and reduced motion.
- **From ZOD-WHL-020 (2026-12-07):** place `WheelCrossingFilters` directly under the crossings panel head with `bodyPadding: EdgeInsets.zero` and a bounded width (the row has its own padding and bottom rule). Device check: the menus, the keyboard (including whether it offers "." for Hebrew dates), the date picker and both languages. Also check whether the From and To dates are cut off on a 320 px phone with large text (estimated in review, not measured).
- **From ZOD-WHL-021 (2026-12-07):** place `WheelCrossingsPanel`: it is the whole crossings panel (head, counter, filters, results), so this replaces the ZOD-WHL-020 note about a head and `WheelCrossingFilters`. It needs a bounded width. Give it a stable key so its state survives layout changes: "one query at a time" holds per panel, and a remount starts another. Device check: the real background search with the Swiss files, a wheel drag staying smooth during a long query, the list scrolling inside the phone page, a real retrograde triple crossing, and both languages.
- **From ZOD-WHL-022 (2026-12-08):** give `WheelCrossingsPanel` a `wheelKey` on the wheel panel, created once in the screen's `State`. Use one non-lazy vertical page scroll view (`SingleChildScrollView`, not `ListView`), or the wheel is unmounted far down the page and nothing scrolls; the panel scrolls the scroll view nearest the wheel, so put no sideways one between them. Do not remove the top `MediaQuery` padding between the shell and the panel: it is taken as the top bar's height. Device check: the tap, the scroll under the top bar in both languages, reduced motion, and whether the positions table reads the crossed degree (it may read one arcminute short).
- **From ZOD-WHL-024 (2026-12-08):** check the compact wheel on a device: glyph size (about 14.9 px at 390, 12 px at 320), the body labels (about 10.5 / 8.4 px) and degree numbers (about 7.7 / 6.2 px), the 16° spread, and the ℞ label overlap. At exactly 1100 the wheel is compact while `ZodiannBreakpoint` (readout, aspect legend) says desktop, so the tablet layout there would put the desktop readout row in the 250 column: handle it.
- **Done 2026-12-09 (host), device checks 2026-12-10, code head `b1432a2`.** Plan: `docs/plans/ZOD-WHL-025-responsive-wheel-screen.md`. The screen is mounted at `/wheel`. Device checks were run on the phone (details and findings in `docs/PROGRESS.md`, "Device checks (WHL-025)"): the phone, tablet and desktop widths, frame timing, reduced motion, the date picker in Hebrew and English (which led to bundling the Material icon font), 320 dp at text scale 2.0, the English locale, the filter menus and a by-eye comparison of the compact wheel. TalkBack and the hardware keyboard were checked by the user and are recorded as the user's report. Still open: at 320 dp with text scale 2.0 some labels and table columns are ellipsized or cut, and at 360 and 375 dp the English aspect legend stacks (decisions recorded in PROGRESS). Host verification at this head: `packages/feature_wheel` 938 passed, 7 skipped; `packages/shared_ui` 1043 passed; `apps/astro_mobile` 386 passed; `dart test test/architecture` 335 passed; analyze clean. At exactly 1100 px the page is the desktop layout with the compact drawing (MASTER §6; the kit's CSS makes 1100 a tablet), which settles the ZOD-WHL-024 note about the readout in the 250 px column. The Degree crossings head has no Export button yet (ZOD-XLS-013).

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Zodiac Wheel" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
