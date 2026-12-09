# ZOD-WHL-013 - Implement screen-reader accessibility actions for the wheel

## Metadata

- **ID:** ZOD-WHL-013
- **Category:** [Zodiac Wheel](../README.md#zodiac-wheel) (`zodiac-wheel/`)
- **Phase:** Phase 4
- **Priority:** Medium
- **Status:** Done
- **Scope:** MVP

## Description

Provide VoiceOver/TalkBack-equivalent actions for the same 1°/10° movement that keyboard arrows provide, since the wheel is a custom-painted control with no native semantics.

## Implementation Details

- Expose custom accessibility actions (increment/decrement, or equivalent) matching the 1°/10° step sizes of [ZOD-WHL-012](../zodiac-wheel/ZOD-WHL-012-implement-external-keyboard-controls-for-the-wheel.md).
- Ensure the wheel's semantic label communicates current readout content (sign/degree/minute under the pointer) for screen-reader users.

## Design Reference

No direct design reference applies — this is a non-visual accessibility behavior layered on the already-designed wheel.

## Acceptance Criteria

- [x] TalkBack can move the wheel by 1° and 10° via accessibility actions. *(Split 2026-11-24: the original read "VoiceOver and TalkBack can both move the wheel…"; the VoiceOver clause is criterion 4 of [ZOD-IOS-011](../ios/tasks/ZOD-IOS-011-audit-voiceover-and-verify-ios-device-behavior.md).)* *(Host, 2026-12-09: `test/wheel_semantics_test.dart`: the wheel node carries four custom actions, 1° and 10° each way, found by label; rotate mode gives 99.5, 90.5, 101.5 and 110.5 from 100.5; change-date mode moves ±1 and ∓10 days, pauses playback, clamps at the end of 2100 and cancels a snap. Whether TalkBack lists the actions and speaks after each one is a device check for ZOD-WHL-025.)*
- [x] The wheel's accessibility label announces the current under-pointer reading. *(Host: the node's label is "Zodiac wheel, pointer position" and its value is the reading, for example "Cancer, degree 10, minute 30", read together with the label; it follows the pointer, in English and Hebrew.)*

## Dependencies

- [ZOD-WHL-012](../zodiac-wheel/ZOD-WHL-012-implement-external-keyboard-controls-for-the-wheel.md) — Implement external-keyboard controls for the wheel

## Specification References

- WH-10 ("with a screen reader, equivalent accessibility actions")
- NFR-X2

## Notes

- **From ZOD-WHL-018 (2026-12-06):** the positions table is not a live region (the selected row changes on every frame of a drag, as the readout does). The selected row is a state (`selected`) on its row, and below 700 px the sign and the motion are spoken by the sign cell and the ℞ mark because the Motion column and the sign names are dropped there. The wheel's own announcement of the body under the pointer stays this task's.

- **From ZOD-WHL-009 (2026-12-06):** `UnderPointerReadout` is deliberately not a live region (it changes on every frame of a drag); the announcement of the reading belongs here.

- **From ZOD-WHL-006 (2026-12-07):** the ℞ on the wheel is canvas text and is not spoken. The wheel's semantics need a retrograde wording for each body marked.
- **From ZOD-WHL-019 (2026-12-07):** turn the wheel through `setPointerLongitude`, which cancels a running snap.
- **From ZOD-WHL-012 (2026-12-09):** call `WheelController.turnBy(degrees)` (positive is counter-clockwise) for the one-degree actions, so they follow the drag mode, clamp at 1900 to 2100 and pause playback in change-date mode like the arrow keys. The wheel's `Focus` node (key `wheel-focus`) has no semantic label yet.

- **From ZOD-WHL-013 (2026-12-09), for ZOD-WHL-025:** the wheel is one semantics node (label `wheelSemanticsLabel`, worded apart from the screen title `screenWheelTitle`, so a test finding 'Zodiac wheel' by label gets one node). On the phone, check that TalkBack lists the four actions and that each one produces speech; in change-date mode the pointer reading does not change (only the date), so a silent action there would need a one-off announcement.
- **From ZOD-WHL-013, for ZOD-NFR-006 and ZOD-IOS-011:** the drag-mode hint is spoken twice when the screen is traversed (the mode bar and the wheel); prune it if it proves noisy. VoiceOver on the same actions is ZOD-IOS-011.
- **Deferred (ZOD-WHL-013, decision D2):** the spoken value is the position only. Bodies near the pointer, and retrograde wording for the ℞ on the canvas (the ZOD-WHL-006 and ZOD-WHL-018 hand-offs above), stay open for a later task or ZOD-NFR-006.
- **Minor, left open (independent review):** the rotate-mode tests check the value after a turn only with `contains('minute 30')` (the longitude assertion beside it carries the check); the one-node test counts nodes by label, so a second node with other text would not be caught.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Zodiac Wheel" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
