# ZOD-SET-001 - Build the Settings screen panel layout

## Metadata

- **ID:** ZOD-SET-001
- **Category:** [Settings & Persistence](../README.md#settings-persistence) (`settings-persistence/`)
- **Phase:** Phase 4
- **Priority:** High
- **Status:** Done (see task notes)
- **Scope:** MVP

## Description

Assemble the Settings screen's panel grid and per-row layout convention (label+hint at the start, control at the end, long controls stacking below).

## Implementation Details

- Two columns on desktop (Language and region / Appearance / Square defaults / Your data on the start column; Wheel and computation on the end column); one column on tablet and phone.
- Row convention: label + hint at the start side, control at the end side; long controls (body chips, orb steppers, ephemeris radios) stack below the label instead of squeezing into the row.

## Design Reference

`design-reference/zodiann/screens/04-settings_desktop_en_dark.png` (full two-column layout); `design-reference/zodiann/responsive/tablet/settings_tablet_*` for the single-column breakpoint; `design-reference/zodiann/MASTER.md` §9 "Settings".

## Acceptance Criteria

- [x] Panel grouping and column count match the breakpoint-specific screenshots.
- [x] Long controls stack below their label rather than overflowing the row, matching the reference layout.

## Dependencies

- [ZOD-UI-014](../shared-ui-design-system/ZOD-UI-014-implement-the-hairline-panel-component.md) — Implement the hairline panel component
- [ZOD-NAV-003](../navigation/ZOD-NAV-003-wire-drawer-navigation-to-go-router-routes.md) — Wire drawer navigation to `go_router` routes

## Specification References

- MASTER.md §9

## Notes

- **Verified by measurement, not by pixels.** Criterion 1 is proved by geometry tests against rectangles derived from `settings.html` (556-wide columns at x 154 to 710 and 730 to 1286 at 1440; one column from 1099 down), not by comparing screenshots. The on-device look check (plan step 6) is **not done**; it needs the owner's approval to install a build on the phone.
- **Criterion 2** is proved for the layout rules (a segmented control below its label on a phone, a wrapping block, the real controls at 320 px and 2.0 text scale). The real chips, orb steppers and ephemeris radios are placed by ZOD-SET-006, which owns the evidence that they match the reference.
- The panel bodies are empty (heads only) until ZOD-SET-002 to 006.
- Plan: `docs/plans/ZOD-SET-001-settings-panel-layout.md`.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Settings & Persistence" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
