# ZOD-DAT-001 - Build the Saved squares list screen

## Metadata

- **ID:** ZOD-DAT-001
- **Category:** [Settings & Persistence](../README.md#settings-persistence) (`settings-persistence/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** Done (host; empty state and phone layout on a phone; see Notes)
- **Scope:** MVP

## Description

Build the list of saved squares with mini thumbnail, name, meta tags, update date, and action buttons.

## Implementation Details

- Head: section title (26/600), counter ("7 of 100 saved"), primary "Save current square" button.
- Row: 52px mini thumbnail showing the real highlight pattern for that square's size/mode, name (16/500), meta (mode tag, size, anchor), "Updated <date>", then Open + rename (pencil) + delete (trash) icon buttons.
- Phone: actions collapse into an overflow (⋮) button.
- Empty state per the component sheet (no saved squares yet).

## Design Reference

`design-reference/zodiann/screens/03-saved-squares_desktop_{en,he}_{dark,light}.png` (full list with 7 example squares); `design-reference/zodiann/components/components_dark.png` "Dialogs, drawer items and empty state" section for the empty-state treatment; `design-reference/zodiann/MASTER.md` §9 "Saved squares".

## Acceptance Criteria

- [x] List matches the reference screenshot's row layout, thumbnail style, and meta tags.
- [x] Empty state matches the component sheet when zero squares are saved.
- [x] Phone layout collapses actions into an overflow button, matching responsive expectations (no dedicated mobile screenshot exists for this screen — flagged as a minor design gap, infer from the general phone action-collapse pattern used elsewhere).

## Dependencies

- [ZOD-UI-014](../shared-ui-design-system/ZOD-UI-014-implement-the-hairline-panel-component.md) — Implement the hairline panel component
- [ZOD-UI-009](../shared-ui-design-system/ZOD-UI-009-implement-the-tag-component-highlight-tags-mode-tags-today-center.md) — Implement the tag component (highlight tags, mode tags, Today/Center outline tags)
- [ZOD-NAV-003](../navigation/ZOD-NAV-003-wire-drawer-navigation-to-go-router-routes.md) — Wire drawer navigation to `go_router` routes

## Specification References

- DATA-2
- UC10
- MASTER.md §9

## Notes

- **Implemented (2026-12-22), plan `docs/plans/ZOD-DAT-001-saved-squares-list-screen.md`.** `SavedSquaresScreen` (`apps/astro_mobile/lib/src/saved/`), `SavedSquareRow`, `SavedSquareThumbnail`, `savedSquaresProvider` (autoDispose, reads `squareStoreProvider`; `[]` while no store is bound; no automatic retry; the error state offers "Try again" and shows no count). The Save button and the Open, rename and delete actions are **shown disabled** until ZOD-DAT-002 to 005 pass callbacks (`SavedSquaresScreen(onSave:)`, `SavedSquareRow(onOpen:, onRename:, onDelete:)`). **No store is bound here (ZOD-DAT-002 binds it), so a device shows the empty state only**; the rows were checked on a phone with a fake store in a throwaway side-by-side preview build.
- **Evidence limits:** criterion 1 (row layout, thumbnail, tags) is verified by widget tests and on a phone at phone width with a fake store (dark and light, English and Hebrew, text scale 1 and 2); the desktop and tablet row layouts have layout tests only (no host renderer with real fonts, so they were not compared to the screenshots by eye). Criterion 2 is verified by tests and on the phone (real app: drawer, Saved squares, empty state, "Open the Square of Nine" opens the Square). Criterion 3 is verified by tests and the phone preview (⋮ menu of Open, Rename, Delete).
- **Known differences from the mock (deliberate):** the thumbnail has **no today cell** (a saved square has no live state; owner decision); the thumbnail draws at most 13 cells a side, as the mock does; "(Custom)" follows the Size control's rule (any size but 9, 13, 17, 21), so the 43×43 mock row, which shows none, is treated as a mock slip; the row actions are 8 px apart (MASTER §14) where the mock has 4. The overflow menu is `MenuAnchor` with `MenuItemButton`s (the primitive `ZodiannSelectField` uses), styled with the surface and hairline tokens; at text scale 2 it sits flush against the screen edge.
- **Copy not in the mock (owner to confirm):** "Saved squares could not be read." / "Try again", the Hebrew empty-state text, and the row accessibility labels ("Rename {name}", "Delete {name}", "More actions for {name}").
- **Interim code:** the anchor text uses `formatAnchorDate` / `formatAnchorDateTime` (`feature_square`), which ZOD-L10-010 replaces.
- **Button touch target (ZOD-UI-004, D3 / U2):** `ZodiannButton` takes max(drawn, 44) layout height and max(drawn width, 44) width. A container sized by its content grows by 6 (small) / 2 (regular) px per side compared with the mockup unless its padding absorbs the margin (e.g. the crossings panel head 56 → 68). Very short labels (small "OK", "1") get transparent side margins.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Settings & Persistence" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*

- **From ZOD-UI-009 (2026-11-17):** the mode tag is `ZodiannTag(variant: ZodiannTagVariant.neutral, label: <localized mode name>)`. See the SQR-012 note about wrapping a tag in `Align` inside a stretch `Column`.
