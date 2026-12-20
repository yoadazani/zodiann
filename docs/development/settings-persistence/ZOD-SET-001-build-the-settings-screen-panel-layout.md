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

- **Verified by measurement, not by pixels.** Criterion 1 is proved by geometry tests against rectangles derived from `settings.html` (556-wide columns at x 154 to 710 and 730 to 1286 at 1440; one column from 1099 down), not by comparing screenshots. The on-device check (plan step 6) was run on 2026-12-20 on the owner's Galaxy A51; see "On-device verification" below.
- **Criterion 2** is proved for the layout rules (a segmented control below its label on a phone, a wrapping block, the real controls at 320 px and 2.0 text scale). The real chips, orb steppers and ephemeris radios are placed by ZOD-SET-006, which owns the evidence that they match the reference.
- The panel bodies are empty (heads only) until ZOD-SET-002 to 006.
- Plan: `docs/plans/ZOD-SET-001-settings-panel-layout.md`.

### On-device verification (2026-12-20, plan step 6)

Phone: the owner's Galaxy A51 (Android 13, 1080 x 2400, about 411 dp wide, system text scale 1.1). Build: a debug APK with the side-by-side id `com.zodiann.app.devicetest` (`aapt` confirmed the package before `adb install -r`); the production app was not touched. Code under test: head `258160f` (code identical to `e15598b`). No emulator. **Not verified: iOS, a physical tablet, a screen reader on the device.**

**A. The real Settings screen (the shipped build, `zodiann://settings`).** Passed, English and Hebrew: five panels in the design order, the start column on the right in Hebrew, 16 dp gutter, about 16 dp between panels, heads about 52 dp, titles correct, top bar and menu button mirrored. The panels hold only their heads (D4), so the head rule sits against the border: the accepted temporary look. This is the only part of the check that exercised the shipped screen. Rows and controls do not exist in the shipped screen until ZOD-SET-002 to 006.

**B. A temporary preview build (not part of the PR, never committed, since deleted).** To exercise the row rules on a phone before the real panels exist, I ran a throwaway entry point that put sample rows, built from the real `SettingsPanel`, `SettingsRow`, `SettingsBlock` and the real shared controls, in place of the empty bodies. Its labels were English literals. It shows the row layout and the controls on a phone; it is **not** evidence that any real panel (ZOD-SET-002 to 006) is correct.

- English and Hebrew at text scale 1.1: matches the mobile reference; a segmented control sits full width below its label, buttons beside labels, chips and the Time zone value wrap; in Hebrew the labels are on the right, the controls on the left and the segment order is reversed.
- Text scale 2.0 at 411 dp: no overflow; labels wrap; buttons stay beside their labels at full size.
- About 320 dp (density 540) at text scale 2.0, English and Hebrew: no overflow or crash; buttons drop below their labels at full width with the text whole; the read-only Time zone value drops below its label, right-aligned; RTL mirrors correctly.
- Touch targets, read from the on-screen accessibility tree (dp, 1 px rounding): chips, orb steppers, segmented controls, buttons and the menu button measure 43.8 to 46.1, i.e. 44 within rounding; the gaps between chips and between steppers are 8.0. Radio rows touch each other, which the ZOD-UI-008 owner decision waives. A few segment nodes read 2.4 or 29.3 high only because they were clipped under the top bar while scrolled.

**Defects found: two, both in shared controls, none in this task's layout.** SET-001 criteria 1 and 2 stand (the layout holds); these are recorded for the tasks that own the controls.

1. **`ZodiannSegmentedControl` (ZOD-UI-006) truncates its segment labels.** At about 411 dp and text scale 1.1 "Date and time" shows as "Date and ti…". At 2.0: "Syst…", "Day/mont…", "13…", "17…", "21…". At about 320 dp and 2.0: "Sy…", "En…", and a selected segment can look blank. It truncates by owner default O5 of ZOD-UI-006 (a narrow parent ellipsizes on one line); ZOD-WHL-020 already recorded the same behaviour on the wheel as open. It affects the language, theme, mode, size and step controls of ZOD-SET-002, 003, 004 and 006.
2. **`ZodiannRadioList` (ZOD-UI-008) breaks at about 320 dp and text scale 2.0 when an option has a badge.** The "Recommended" badge takes the width the label needs and the label wraps in the middle of words ("Swi / ss / Eph / em / eris"). It affects ZOD-SET-006 (the ephemeris source list).

Follow-up for both is proposed in `docs/PROGRESS.md` (Blockers) and is awaiting the owner's decision.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Settings & Persistence" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
