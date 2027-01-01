# ZOD-L10-006 - Implement bidi isolation for Latin runs inside Hebrew text

## Metadata

- **ID:** ZOD-L10-006
- **Category:** [Localization](../README.md#localization) (`localization/`)
- **Phase:** Phase 4
- **Priority:** High
- **Status:** Done (host and phone)
- **Scope:** MVP

## Description

Wrap every Latin-script run (proper nouns, library names, timezone identifiers, JSON snippets) embedded in Hebrew sentences in a directional isolate, so mixed text never scrambles.

## Implementation Details

- Use FSI/PDI Unicode isolates (`⁨ … ⁩`) or per-span `Directionality`, per MASTER.md §13's explicit guidance and examples ("Swiss Ephemeris", "Asia/Jerusalem (UTC+2)", "JSON").
- Dates/times stay LTR as **one** unit, e.g. `22.11.26  07:36`, never split across isolation boundaries.
- Never force LTR on a string that *also* contains Hebrew words (MASTER.md explicitly calls out this exact mistake as something the mockups demonstrate going wrong).

## Design Reference

`design-reference/zodiann/MASTER.md` §13 "Isolation" (the authoritative guidance, including the explicit warning about what goes wrong when done incorrectly — inspect the Hebrew screenshots in `design-reference/zodiann/screens/*_he_*` for any Latin-in-Hebrew text, e.g., the About screen's "Swiss Ephemeris" references, for the correct rendering to match).

## Acceptance Criteria

- [x] Every Latin run inside a Hebrew sentence in the app (About sources, settings time-zone label, etc.) renders correctly isolated, matching the `_he_` screenshots.
- [x] A date/time string never splits across a line or visual direction boundary.

## Dependencies

- ZOD-L10-004
- [ZOD-ABT-002](../about/ZOD-ABT-002-build-the-computation-sources-table.md) — Build the Computation sources table

## Specification References

- L-7
- MASTER.md §13

## Notes

- **From ZOD-L10-007 (2026-11-14):** sign, body and aspect names are Hebrew words in Hebrew, but they sit next to Latin runs (glyphs, degrees). Isolate those runs as L-7 requires.
- **From ZOD-ABT-002 (2026-12-24):** the About "Computation sources" table now exists (`apps/astro_mobile/lib/src/about/about_sources_panel.dart`; keys `aboutSource{Swiss,Moshier,Engine,Horizons}Name` and the other cells), in plain text. ZOD-ABT-002 and this task depend on each other, and this task closes ZOD-ABT-002 criterion 2. Isolate the Latin names (`Swiss Ephemeris`, `Moshier`, `JPL`, `astronomy-engine`, `JPL Horizons`) **at render time** (a widget or helper), not by changing the ARB strings, so the kit-exact copy test `apps/astro_mobile/test/about/about_sources_copy_test.dart` stays valid. The unisolated render puts the comma after "Swiss Ephemeris" at the wrong end of the Hebrew row ("Swiss Ephemeris, קובצי JPL"). Setting this task Done also lets ZOD-ABT-002 be set Done.
- **From ZOD-ABT-003 (2026-12-24):** the About "Method settings" table (`about_method_panel.dart`, keys `aboutMethod*Value`) is an optional second consumer: the Hebrew Time row holds "UTC" and "ΔT" (`aboutMethodTimeValue`), shown unisolated. Isolate them at render time, not in the ARB strings, so the kit-exact copy test stays valid. ZOD-ABT-003 does not wait for this task and no dependency is added.
- **Built and verified (2027-01-01; plan `docs/plans/ZOD-L10-006-bidi-isolation-for-latin-runs.md`).** `BidiIsolate` (`packages/shared_ui/lib/src/l10n/bidi_isolate.dart`) is the only place that holds the isolate marks. It is applied at render time, never in the ARB strings or `ZodiannLocalizations` (the Excel export reads the same strings and is pinned mark-free). Text of unknown direction (names) gets a first-strong isolate; known LTR units (Latin words, dates, offsets) get an LTR isolate. A date-time is one isolate with no-break spaces, so it never wraps. The legend formula `45° × i ÷ k` is one unit. English output is unchanged (the three sites that always wrapped in English still do). The Hebrew-screen glyph-position probe (`test/support/latin_isolation_probe.dart`, with a sweep per package) is the regression guard, and `integration_test/bidi_isolation_test.dart` runs it on a phone. Phone check: the wheel, Square, Settings and About screens on the side-by-side test package, 0 unisolated and 0 scrambled runs; the About sources table, Time row, time-zone row and licences read correctly against the `_he_` screenshots. The app has no copy path (no clipboard, no selectable text), so no copied text can carry marks.
- **The phone clause is closed (2027-01-01).** `integration_test/bidi_saved_export_test.dart` on the side-by-side test package: the Saved squares list in Hebrew (Latin, Hebrew and mixed names, date and date-time anchors) showed 0 unisolated and 0 scrambled runs, every anchor date and time on one line, in order, read on the captured screen. A real export (the real isolate build, a capturing delivery) showed the Hebrew toast with the file name in left-to-right order and no visible mark; the toast text holds the name in exactly one isolate. The exported file (pulled from the test app's cache) is a valid zip of 9 parts and none holds an isolate mark or U+2060. The production package `com.zodiann.app` was not on the phone and was not touched.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "Localization" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
