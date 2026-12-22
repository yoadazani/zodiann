# ZOD-DAT-005 - Implement "Open" (load a saved square into the Square screen)

## Metadata

- **ID:** ZOD-DAT-005
- **Category:** [Settings & Persistence](../README.md#settings-persistence) (`settings-persistence/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** Not Started
- **Scope:** MVP

## Description

Implement the action that navigates to the Square screen and restores its state from a saved `SquareConfig`.

## Implementation Details

- Restores mode, anchor (with its saved time-zone offset per DATA-4), size, spiral direction/rotation, and highlight rules exactly.

## Design Reference

No new visual element — this reuses the already-specified Square screen (`gann-square/`) populated from stored state.

## Acceptance Criteria

- [ ] Opening a saved square reproduces an identical square to what was saved, including after a time-zone or DST change since saving (DATA-4).

## Dependencies

- [ZOD-DAT-001](../settings-persistence/ZOD-DAT-001-build-the-saved-squares-list-screen.md) — Build the Saved squares list screen
- [ZOD-SQR-001](../gann-square/ZOD-SQR-001-build-the-mode-switcher-with-state-preservation.md) — Build the mode switcher with state preservation
- [ZOD-NAV-003](../navigation/ZOD-NAV-003-wire-drawer-navigation-to-go-router-routes.md) — Wire drawer navigation to `go_router` routes

## Specification References

- UC10
- DATA-4

## Notes

- **From ZOD-DAT-002 (2026-12-22):** `squareConfigFromState` (in `feature_square`) maps the Square screen state to a `SquareConfig`; this task adds the reverse (config to state; the screen has no highlight or spiral state, so only mode, anchor with its offset, size and step are restored). ZOD-DAT-002 criterion 1 ("reopened reproduces the exact same square") is left open for this task to prove and tick.
- **From ZOD-DAT-001 (2026-12-22):** pass `onOpen` to `SavedSquareRow` (the Open button and the phone overflow's Open item are disabled while it is `null`); the screen builds the rows. The empty-state button already navigates with `context.go(AppRoute.square.path)`.
- 2026-11-12 (per the [ZOD-GAN-003](../computation-engine/ZOD-GAN-003-implement-gann-date-number-mapping-per-mode.md) time-zone decision): "identical / same anchor moment" means the same instant **and** offset. In date-and-time mode, the loaded cells re-display in the device's current zone after travel; dates mode is unchanged.
- **From ZOD-FND-014:** navigating to the Square screen from a feature package needs a feature-accessible route contract. `AppRoute` lives in the app layer, which feature packages never import, so this task (or an earlier NAV task) decides where that contract lives.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Settings & Persistence" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
