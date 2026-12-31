# ZOD-L10-005 - Verify never-mirrored exceptions stay unmirrored

## Metadata

- **ID:** ZOD-L10-005
- **Category:** [Localization](../README.md#localization) (`localization/`)
- **Phase:** Phase 4
- **Priority:** High
- **Status:** Done
- **Scope:** MVP

## Description

Explicitly test the geometric/astronomical elements that must stay identical in both languages: the wheel drawing, the Gann spiral/square, and numbers.

## Implementation Details

- Pixel-diff the wheel's canvas region and the square's canvas region between an English and a Hebrew render of the same app state — they must be identical; only surrounding chrome differs. (The design-reference screenshots cannot serve as the identity evidence; see Notes.)
- Verify numeric values never reverse digit order under RTL (a common bidi bug).

## Design Reference

`design-reference/zodiann/screens/01-zodiac-wheel_desktop_{en,he}_dark.png` and `02-square-of-nine_dates_desktop_{en,he}_dark.png` show the same wheel and square in both languages. They are visual references only, not pixel-identity evidence: the wheel region of the wheel pair differs by 1,977 pixels (see Notes).

## Acceptance Criteria

- [x] A pixel-diff test confirms the wheel canvas and square canvas regions are identical between EN and HE builds of the same app state. (Evidence: `packages/feature_wheel/test/layout/wheel_ltr_test.dart` for the wheel; `packages/feature_square/test/layout/square_ltr_test.dart`, ZOD-SQR-016, for the square.)
- [x] No numeric string ever reverses digit order under RTL. (Evidence: the Hebrew digit-order sweeps, `test/layout/digit_order_sweep_test.dart` in `feature_wheel` and `feature_square`, `test/localization/digit_order_sweep_test.dart` in the app.)

## Dependencies

- [ZOD-WHL-001](../zodiac-wheel/ZOD-WHL-001-build-the-wheel-canvas-and-proportion-system.md) — Build the wheel canvas and proportion system
- [ZOD-SQR-016](../gann-square/ZOD-SQR-016-enforce-ltr-always-rendering-of-the-square.md) — Enforce LTR-always rendering of the square
- ZOD-L10-004

## Specification References

- L-6
- L-14
- MASTER.md §13

## Notes

- **From ZOD-SQR-016:** the square half of criterion 1 is `packages/feature_square/test/layout/square_ltr_test.dart`; reuse it.
- **Design-reference pair is not pixel-identity evidence.** Cropping the wheel (radius 330 px around its centre, at mirrored x positions 475 and 965) from `01-zodiac-wheel_desktop_en_dark.png` and `01-zodiac-wheel_desktop_he_dark.png` gives 1,977 differing pixels, spread over the ring's ticks and labels (the mock-up is an HTML render). The mock-ups are not regenerated. The evidence for identity is the app compared with itself: `wheel_ltr_test.dart` captures the canvas's own repaint boundary in `en` and `he` and requires 0 differing pixels (a page crop is not used: the same canvas drawn at two x positions already differs in about 50 anti-aliased pixels). The square pair was not measured; the square is covered by `square_ltr_test.dart`.
- **Scope of criterion 2.** The sweeps read the laid-out text of the wheel, square, saved-squares, settings and about screens in Hebrew. Text drawn on the two canvases is not read as text; it is covered by the pixel-identity tests (criterion 1). Not covered: screens that were not swept (for example the drawer, dialogs and toasts), and text that appears only in states the sweeps do not reach.
- **Defect found and fixed:** the Hebrew saved-squares row showed an anchor's time before its date (`עוגן 21.1.2026 00:00` read as `00:00 21.1.2026`); the anchor is now one left-to-right unit (`apps/astro_mobile/lib/src/saved/saved_square_row.dart`).
- Plan: `docs/plans/ZOD-L10-005-never-mirrored-exceptions.md`.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Localization" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
