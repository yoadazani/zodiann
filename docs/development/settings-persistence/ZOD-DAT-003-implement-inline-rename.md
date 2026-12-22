# ZOD-DAT-003 - Implement inline rename

## Metadata

- **ID:** ZOD-DAT-003
- **Category:** [Settings & Persistence](../README.md#settings-persistence) (`settings-persistence/`)
- **Phase:** Phase 3
- **Priority:** Medium
- **Status:** Done (host and an Android phone; see task notes)
- **Scope:** MVP

## Description

Implement the inline rename interaction: the name becomes a focused input with a primary Save button replacing the row's normal actions.

## Implementation Details

- Tapping the pencil icon turns the name into a focused text field ([ZOD-UI-005](../shared-ui-design-system/ZOD-UI-005-implement-the-input-field-component.md)) with a primary "Save" button in place of the row's usual Open/rename/delete icons.

## Design Reference

`design-reference/zodiann/screens/03-saved-squares_desktop_en_dark.png` (the "Spring equinox 2026" row shown mid-rename, with the focused input and primary Save button).

## Acceptance Criteria

- [x] Tapping rename matches the reference screenshot's in-place editing treatment exactly.
- [x] Saving the new name updates the stored `SquareConfig` and exits edit mode.

## Dependencies

- [ZOD-DAT-001](../settings-persistence/ZOD-DAT-001-build-the-saved-squares-list-screen.md) — Build the Saved squares list screen
- [ZOD-UI-005](../shared-ui-design-system/ZOD-UI-005-implement-the-input-field-component.md) — Implement the input/field component
- [ZOD-UI-004](../shared-ui-design-system/ZOD-UI-004-implement-the-button-components-primary-secondary-accent-outline-quiet.md) — Implement the button components (primary, secondary, accent-outline, quiet, danger) and their states

## Specification References

- UC10
- MASTER.md §9

## Notes

- **From ZOD-DAT-001 (2026-12-22):** pass `onRename` to `SavedSquareRow` (the pencil button and the phone overflow's Rename item are disabled while it is `null`); the screen builds the rows, so add the callback where `SavedSquaresScreen` creates them. `SquareConfig` accepts a whitespace-only name: trim it and reject a blank one.
- **ZOD-DAT-003 done on the host (2026-12-22; code head `34140e0`):** the name becomes an inline field (36 px, no wider than 380, no visible label; `ZodiannTextField(inline: true)`), a primary Save with the check icon replaces Open, the pencil (which cancels) and the trash stay, as in the reference; Escape cancels from anywhere in the row; Enter or Save stores the trimmed name through `renameSavedSquareProvider` with `updatedAt` set to now (so the row moves to the top), a blank name shows "Enter a name.", an unchanged name closes the edit without a write. The phone uses the same edit with Cancel and Save under the meta line. Criterion 1 was checked by rendering the editing row at 1440 px next to the reference (row height 97 px, input, Save and the shifted "Updated" column match); it was then checked on a phone (2026-12-22, Samsung Galaxy A51 (SM-A515F), Android 13, API 33, arm64, run with `-d <device id>`): the phone layout's Cancel and Save, focus and full selection, blank and whitespace-only validation, an unchanged name, a changed name (stored, later `updated_at`, row moved to the top, kept after a relaunch) and, in landscape, the wide row with Save, pencil and trash. Escape could not be checked there: injected Escape key events do not reach Flutter on that phone (they did not close the drawer either), so it is covered by the host widget tests only. Plan and decisions: `docs/plans/ZOD-DAT-003-inline-rename.md`.
- **For ZOD-DAT-004:** the trash is shown but still disabled (`onDelete` is `null`); `SavedSquaresScreen` already keys each row by square id and clears an edit whose row leaves a loaded list. `SquareStore.save` is an upsert, so a rename of a square deleted meanwhile would recreate it; delete must not run while a row is being renamed, or the rename flow must check the square still exists.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Settings & Persistence" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
