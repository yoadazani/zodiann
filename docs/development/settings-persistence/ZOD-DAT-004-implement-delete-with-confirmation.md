# ZOD-DAT-004 - Implement delete (with confirmation)

## Metadata

- **ID:** ZOD-DAT-004
- **Category:** [Settings & Persistence](../README.md#settings-persistence) (`settings-persistence/`)
- **Phase:** Phase 3
- **Priority:** Medium
- **Status:** Done (host and an Android phone; see task notes)
- **Scope:** MVP

## Description

Implement the delete action on a saved square, gated by the shared confirmation dialog.

## Implementation Details

- Trash icon opens the confirmation dialog ([ZOD-UI-013](../shared-ui-design-system/ZOD-UI-013-implement-the-dialog-component.md)); confirming removes the `SquareConfig` from storage and the list.

## Design Reference

`design-reference/zodiann/screens/03-saved-squares_desktop_en_dark.png` (trash icon in each row); dialog follows the same pattern as `04-settings_delete-dialog_desktop_en_dark.png`.

## Acceptance Criteria

- [x] Deleting requires confirmation; canceling leaves the square untouched.
- [x] Confirmed delete removes the square from both the list and persistent storage.

## Dependencies

- [ZOD-DAT-001](../settings-persistence/ZOD-DAT-001-build-the-saved-squares-list-screen.md) — Build the Saved squares list screen
- [ZOD-UI-013](../shared-ui-design-system/ZOD-UI-013-implement-the-dialog-component.md) — Implement the dialog component

## Specification References

- UC10

## Notes

- **From ZOD-DAT-001 (2026-12-22):** pass `onDelete` to `SavedSquareRow` (the trash button and the phone overflow's Delete item are disabled while it is `null`); the screen builds the rows. After a delete, `ref.invalidate(savedSquaresProvider)` refreshes the list and counter.
- **From ZOD-UI-013 (2026-11-23):** open it with `showZodiannDialog<T>(context, builder: ...)` returning a `ZodiannDialog(title:, message:, actions:)`; the caller localizes every string and builds the `ZodiannButton`s. Escape, a scrim tap and the back button complete the future with `null` and run no callback, so treat only an explicit value (the confirm button pops `true`) as consent. Put `autofocus: true` on Cancel for a destructive confirmation. There is **no re-entry guard**: disable the trigger while the future is pending, or a second tap stacks a second dialog.

- **ZOD-DAT-004 done on the host and on a phone (2026-12-22; code head `92c4b6c`, verified at `e2005d5`):** the trash and the phone overflow's Delete open the shared dialog (title "Delete “name”?", Cancel focused, danger-solid Delete); only an explicit confirm calls `deleteSavedSquareProvider`, which deletes the square from storage and reads the list again, so the row and the counter change together. Escape, a scrim tap, the back button and Cancel leave the square untouched. Delete and rename refuse each other while one is in flight (`SquareStore.save` is an upsert and would bring a deleted square back). Owner decisions: the dialog copy (English as proposed, Hebrew added; the name sits inside the quotes in both, checked on the phone in Hebrew), no toast, and a long name is shortened to 28 characters and an ellipsis in the dialog title only (an 80-character name overflowed the dialog). Phone (Samsung Galaxy A51, Android 13, `-d <device id>`, side-by-side `com.zodiann.app.devicetest` debug build, the production app not on the phone and untouched): the overflow Delete, back and Cancel keeping the square, Delete removing it, still gone after a relaunch, and the landscape trash. Not run on the phone: English left to right, Escape and TalkBack focus after the row disappears. Plan and decisions: `docs/plans/ZOD-DAT-004-delete-with-confirmation.md`.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Settings & Persistence" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
