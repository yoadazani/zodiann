# ZOD-SQR-020 - Implement responsive square-screen layout (desktop/tablet-portrait/tablet-landscape/phone)

## Metadata

- **ID:** ZOD-SQR-020
- **Category:** [Gann Square of Nine](../README.md#gann-square) (`gann-square/`)
- **Phase:** Phase 3
- **Priority:** High
- **Status:** Done
- **Scope:** MVP

## Description

Arrange the controls panel, square, and details panel per breakpoint, including the tablet-portrait interpretation flagged as needing approval.

## Implementation Details

- Desktop: grid `1fr | 360`, square on the start side, details panel floats sticky beside it.
- Tablet **landscape**: same desktop rule.
- Tablet **portrait**: details become a full-width strip *above* the square (number column 240px, then a 4-column detail grid) — per D14, this applies the phone rule in a wider strip because a 13×13 square plus a 360px side panel doesn't fit in 834px. **Flagged needing approval** as an interpretation of "wide screen" (SQ-16 only defines "wide screen: beside" / "phone: above").
- Phone: details above the square in a single column; square scrolls horizontally in its panel ([ZOD-SQR-015](../gann-square/ZOD-SQR-015-implement-the-squares-own-horizontal-scroll-container.md)).

## Design Reference

`design-reference/zodiann/screens/02-square-of-nine_*_desktop_*`, `responsive/tablet/square-of-nine_*_tablet-landscape_*` and `_tablet_*` (portrait), `responsive/mobile/square-of-nine_*`; `design-reference/zodiann/DESIGN_DECISIONS.md` D14.

## Acceptance Criteria

- [x] Each breakpoint's layout matches its corresponding screenshot.
  - Note: the dates and date-and-time screenshots are matched without the Squared and Square root rows (P11).
- [x] Tablet-portrait specifically matches D14's "phone rule in a wider strip" interpretation, flagged in any design review as pending explicit approval.
  - Note (2026-12-13): the approval this waits for was given; D14 applies.
- [x] The assembled screen's page never scrolls horizontally at any breakpoint, with the square at its largest size (NFR-C2; ZOD-SQR-015 proves it only for the square's own scroll container).

## Dependencies

- [ZOD-SQR-010](../gann-square/ZOD-SQR-010-implement-cell-tap-to-select-and-details-panel-wiring.md) — Implement cell tap-to-select and details-panel wiring
- [ZOD-SQR-012](../gann-square/ZOD-SQR-012-build-cell-details-core-fields.md) — Build cell details: core fields
- [ZOD-SQR-013](../gann-square/ZOD-SQR-013-build-cell-details-date-mode-fields.md) — Build cell details: date-mode fields
- [ZOD-SQR-015](../gann-square/ZOD-SQR-015-implement-the-squares-own-horizontal-scroll-container.md) — Implement the square's own horizontal-scroll container
- [ZOD-SQR-009](../gann-square/ZOD-SQR-009-implement-the-today-cell-computation-and-live-update.md) — Implement the "today" cell computation and live update

## Specification References

- SQ-16
- DESIGN_DECISIONS.md D14
- MASTER.md §8.1

## Notes

- This task touches an item flagged **needing approval** in `design-reference/zodiann/DESIGN_DECISIONS.md` — confirm the interpretation above with the product owner before implementing.
- **From ZOD-SQR-004 (2026-12-10):** the screen passes `SquareShowTodayButton` an `onReveal(cell)` that scrolls the square's own scroll container (ZOD-SQR-015) so the cell is centered. The button resizes and selects the cell before calling it, so the grid may not be laid out yet: scroll after the new size is built.

- **From ZOD-SQR-005 (2026-12-10):** mount `SquareCanvas` with plain values read from `squareStateProvider` (mode, size, anchor), `squareStepHours`, `squareTimeZoneProvider` and a `cellSize` from ZOD-SQR-014. A zone that is a new but equal instance does not rebuild the labels. `DeviceTimeZone` is one value, so a device time-zone change at runtime does not change the date-and-time labels until another input does; decide whether the screen needs to react to it. A new state field that changes a label (the step hours, ZOD-SQR-007) must reach the canvas as an input, or the labels will not follow it.
- **From ZOD-SET-004 (2026-12-21):** `squareStepHours` no longer exists; the board, details, labels and the today logic read `SquareState.stepHours`, which a fresh state takes from the saved default. The screen has no step control (SQ-4 default 4; Settings changes the default for new squares).
- **From ZOD-SQR-008 (2026-12-10):** once the canvas is mounted, check the cell borders on the device: no seams between bands and clean outer edges at the real pixel ratio.
- **From ZOD-SQR-009 (2026-12-10):** mount exactly one `SquareTodayHost` for the screen, above the controls panel, the square and the details panel. Wrap only the canvas in a `ValueListenableBuilder` on `SquareTodayHost.of(context)`, using a context below the host (a `Builder` or a child widget), and pass `todayCell`. Do not read the value higher up, or the whole screen rebuilds with it. Once mounted, check on the device that the mark moves at midnight and after the app returns from the background.
- **From ZOD-SQR-012 (2026-12-11):** arrange `SquareCellHead`, `SquareCellRows` and `SquareCellLine` for the tablet strip (240 column, 4-column grid) and the phone head (38 px number beside the tags); `SquareCellDetails` is the desktop column. Do not put `SquareCellRows` under `IntrinsicHeight` or `IntrinsicWidth` (it uses `LayoutBuilder`). The screen owns scrolling. Check the panel on a device once mounted.
- **From ZOD-SQR-010 (2026-12-11):** mount `SquareBoard(cellSize:)` in place of `SquareCanvas`; it reads the state and wraps itself for today's cell, which replaces the mounting instructions in the ZOD-SQR-005 and ZOD-SQR-009 notes above (one `SquareTodayHost` is still the screen's job). Still open from those notes: `cellSize` from ZOD-SQR-014; whether to react to a runtime device time-zone change; the device check that the today mark moves at midnight and after a return from the background. A new state field that changes a label must be added to `SquareBoard`'s `select` record and passed to the canvas. On a phone the first tap makes the details appear above the square (SQ-16) and pushes the square down; check on a device that this is acceptable, and that taps on small cells register reliably (a tap on a 1 px gap does nothing).
- **From ZOD-SQR-014 (2026-12-11):** mount through `SquareCellSizer` (it needs a bounded width: in the desktop row, wrap it in `Expanded`). On a device, look at the `+` / `×` marks and the centre cell's borders at the small cell sizes.
- **From ZOD-SQR-015 (2026-12-12):** mount `SquareScroller` under `SquareTodayHost` with a bounded width, and wire `SquareShowTodayButton(onReveal: controller.reveal)`. The panel around it has phone padding 12 top and 16 bottom, none at the sides. The page's scroll view must build the scroller even when it is off screen (not a lazy list), or a reveal does nothing; do not put a horizontal pager between the page and the square. On a device, check the swipe and the reveal under the top bar.
- **From ZOD-SQR-013 (2026-12-12):** also arrange `SquareCellDate(facts:, mode:, anchor:, zone:)` between head and rows in the tablet strip and phone layouts, with the state's mode and anchor and `squareTimeZoneProvider`'s zone; it renders nothing in numbers mode. The kit's phone padding for it is `s3` / `s4`; the part uses `s4` vertically. It needs the app's Material delegates (date symbols).
- **From ZOD-SQR-016:** verify that the panel order mirrors in Hebrew and the square stays left to right once assembled, on a device too; then tick ZOD-SQR-016 criterion 2 and set it Done (task file, `TASKS.md`, PROGRESS).
- **From ZOD-SQR-017 (2026-12-13):** `SquareScroller` now draws the compass labels, 24 px on every side of the board. Their colours are contrast-checked on `surface`, so the square sits in a panel. Check the labels on the device with the square.
- **From ZOD-SQR-019 (2026-12-12):** mount `SquareControlsPanel(onReveal: controller.reveal)` under the one `SquareTodayHost`, with the screen gutters around it (16 on a phone, 24 above). It needs ZOD-SQR-019 merged (PR #128), though the Dependencies list does not name it. It replaces mounting the five controls and the summary one by one. Compare its row breaks with the screenshots on a device, with the anchor error and the Show-up-to message showing too.
- **ZOD-SQR-020 (2026-12-13) decisions:** D14 applies; on a desktop the 360 px column is always reserved and blank while nothing is selected; on a return to the app, date-and-time labels, the details date and the anchor field are rebuilt, so a device time-zone change shows; the screenshots are matched without the legend (ZOD-SQR-018).
- **Deferred from the code review:** every return in date-and-time mode lays all labels out again; `SquareStickyRow` has no dry layout or intrinsics; no screen-level test resizes back to desktop or checks a 3 × 3 or short desktop view; the app's route test imports the font loader from `feature_square`'s tests.
- **Device check (2026-12-13, Android 13 phone, `-d <device id>`, debug build under `com.zodiann.app.devicetest`, Hebrew, dark):** phone portrait, tablet width in both orientations and desktop width (the last two at a lower density, restored afterwards). Seen: panel order mirrored with the square left to right; compass labels; cell borders, outer edges, `+` / `×` marks and the centre cell's rings, also at the small tablet cells; sideways swipe; a tap on a small cell selects it; a tap selects and the details appear above the square; "Show up to today" scrolls the today cell clear of the top bar; the anchor error sits under the field, and the anchor button drops to centre against field and message (the ZOD-SQR-019 deferred minor); the "anchor is after today" message takes its own line after the controls; 61 × 61 takes a tap and survives a return from the background; after a time-zone change and a return, the anchor field, details date and cell labels showed the new zone, and again after restoring it; tablet strip above the square; desktop column beside it, pinned below the top bar while scrolling, and scrolling with the page when it is taller than the view.
- **Not checked on a device:** the today mark moving at midnight (host tests only); any speed measurement (debug build), including the relayout on return at 61 × 61; the "too far" Show-up-to message; English and the light theme.
- **For the product owner to judge:** on a phone the first tap puts the details above the square and pushes it down (SQ-16).
- **Seen, not changed:** a date label as wide as `13.12.26` touches the centre cell's today ring (canvas behaviour from before this task).

- **Follow-up 1 (2026-12-13, Tasks 7 to 12 of the plan):** a cell is always selected, today's by default; a tap does not move the square; a centre cell that is today has one ring with its date inside it; the anchor button is level with the field (`ZodiannTextField.trailing`). The details now take room on every width at all times.
  - **Verification (code head `c1caf5c`):** `melos run lint` exit 0; architecture 347; `flutter test` `shared_ui` 1090, `feature_square` 571, `feature_wheel` 938 (7 skipped), `apps/astro_mobile` 389. Independent review of the follow-up range: one Important finding (the page scrolled when today changed while the square was below the view), fixed test-first.
  - **Android phone, `.devicetest` build, Hebrew, dark:** today selected on load; an invalid anchor leaves the field and button level; two taps left the square where it was, with the page at its end and again with the square's top edge part way down the screen; the centre cell shows one readable ring unselected and selected at 17 × 17, and selected at 21 × 21. Not checked on the phone: a change of today, blank space after a shrinking tap, date-and-time mode, English, the light theme, tablet and desktop widths.
  - **Where the button is not level:** in the narrow stacked layout (a phone at large text scale) it stays under the field and its message.
  - **Deferred:** a held page keeps extra blank below the content, until the first scroll, if the view shrinks (the keyboard opening); the blank under the details after a shrinking tap stays until the mode, size, anchor, width, text scale or language changes.
  - **Kit:** the dialog, drawer and wheel reference manifests record the new `kit.css` hash; their pages have no cells and render byte-identical, so no image was regenerated. The square's `.png` screenshots still show the double ring.

- **Follow-up 2 (2026-12-13, Tasks 13 and 14 of the plan):** the Squared and Square root rows show in numbers mode only (P11; changes SQ-17).
  - **Verification (code head `5a0f05e`):** `melos run lint` exit 0; architecture 347; `flutter test` `feature_square` 573, `apps/astro_mobile` 389, `shared_ui` 1090, `feature_wheel` 938 (7 skipped); `test/tool/icons_generated_fresh_test.dart` 19. Independent review: one Important finding (the double-text-size layout test had stopped covering the two values), fixed.
  - **Android phone, `.devicetest` build, Hebrew, dark, phone portrait: the square and root rows absent in dates and date-and-time modes and present in numbers mode. Not checked on the phone: the tablet strip, desktop width, English, the light theme.**

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Gann Square of Nine" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
