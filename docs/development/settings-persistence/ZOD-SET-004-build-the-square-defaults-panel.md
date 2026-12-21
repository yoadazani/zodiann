# ZOD-SET-004 - Build the Square defaults panel

## Metadata

- **ID:** ZOD-SET-004
- **Category:** [Settings & Persistence](../README.md#settings-persistence) (`settings-persistence/`)
- **Phase:** Phase 4
- **Priority:** Medium
- **Status:** Done (see task notes)
- **Scope:** MVP

## Description

Build the default-mode, default-size, and date-and-time step-hours controls that seed a newly opened Square screen.

## Implementation Details

- Default mode: Numbers/Dates/Date and time segmented control.
- Default size: 9×9/13×13/17×17/21×21 segmented control.
- Step in date-and-time mode: read/edit row, default 4 hours (feeds `StepHours` default in [ZOD-GAN-003](../computation-engine/ZOD-GAN-003-implement-gann-date-number-mapping-per-mode.md)/[ZOD-XLS-003](../excel-export/ZOD-XLS-003-implement-the-square-sheet-with-the-live-anchor-input-cell.md)).

## Design Reference

`design-reference/zodiann/screens/04-settings_desktop_en_dark.png` "Square defaults" panel.

## Acceptance Criteria

- [x] Opening the Square screen fresh uses these defaults. *(Host: `SquareController.build()` seeds mode, size and step from `squareDefaultsProvider`; the real `bootstrapOverrides` binding and a restart are tested (`bootstrap_square_defaults_test`, `square_defaults_restart_test`). Device: a restarted app opened the Square screen in date and time mode at 9×9 with step 6.)*
- [x] Changing step hours here changes the default `StepHours` for new squares, not existing saved ones. *(A `SquareState` that exists is never rebuilt: the defaults are read once, tested with a changing source and through the real providers. A saved `SquareConfig` carries its own `stepHours`; no saved-squares feature exists yet.)*

## Dependencies

- [ZOD-SET-001](../settings-persistence/ZOD-SET-001-build-the-settings-screen-panel-layout.md) — Build the Settings screen panel layout
- [ZOD-UI-006](../shared-ui-design-system/ZOD-UI-006-implement-the-segmented-control-component.md) — Implement the segmented control component
- [ZOD-UI-016](../shared-ui-design-system/ZOD-UI-016-make-the-segmented-control-adaptive-at-large-text-and-narrow-widths.md) — Make the segmented control adaptive at large text and narrow widths
- [ZOD-SQR-001](../gann-square/ZOD-SQR-001-build-the-mode-switcher-with-state-preservation.md) — Build the mode switcher with state preservation

## Specification References

- SQ-1 through SQ-10 (defaults)
- MASTER.md §9

## Notes

- Plan: [`docs/plans/ZOD-SET-004-square-defaults-panel.md`](../../plans/ZOD-SET-004-square-defaults-panel.md) (two plan-review rounds; owner decisions O1 to O4 and the implementation notes are in it).
- **Decided here (2026-12-21):** the step row is editable (the orb stepper, whole hours 1 to 24, default 4), not the mock's read-only "4 hours"; the step is real Square state (`SquareState.stepHours`), replacing the constant `squareStepHours`; the factory defaults when nothing is saved are Dates, 17×17, 4 hours. Defaults seed a **new** `SquareState` only; a Square screen already opened in the session keeps its values.
- **Specification:** SQ-1, SQ-4, EX-13, the hour-mode formula and the today-cell rule now say `stepHours` × (n−1) with 4 as the default (owner decision); SQ-4 states the 1 to 24 range in Settings.
- **Saved under three keys** (`squareDefaultMode`, `squareDefaultSize`, `squareDefaultStepHours`; `apps/astro_mobile/lib/src/settings/square_defaults_store.dart`). ZOD-SET-007 must fold them into `UserSettings` by reusing those constants and the loader.
- **Shared component changed:** `ZodiannOrbStepper` (ZOD-UI-007) value text now sits in a `Flexible` + `FittedBox(scaleDown)` (found at 320 px and text scale 2.0), and takes an optional `valueTextDirection` (left to right by default) that the panel sets to the language direction, so "4 שעות" reads in order. Natural size and the 44 px button slots are unchanged.
- **Verified:** host, and a phone (see `docs/PROGRESS.md`). Not checked: English on the phone (the phone's language is Hebrew; the Language panel is ZOD-SET-002), the stepper at large text on the phone, the light theme on the phone.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Settings & Persistence" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
