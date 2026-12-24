# ZOD-ABT-007 - Build the Open-source licenses list

## Metadata

- **ID:** ZOD-ABT-007
- **Category:** [About & Sources](../README.md#about) (`about/`)
- **Phase:** Phase 4
- **Priority:** Low
- **Status:** Done (host and phone)
- **Scope:** MVP

## Description

Build the chip list of every open-source dependency the app ships with attribution.

## Implementation Details

- Chips: Swiss Ephemeris, astronomy-engine, Flutter, Riverpod, go_router, drift, IBM Plex, Noto Sans Symbols — and any dependency added later must be added here too (standing process note).
- Swiss Ephemeris's chip/license text depends on the outcome of [ZOD-FND-010](../foundations-architecture/ZOD-FND-010-research-and-document-the-swiss-ephemeris-license-decision.md)'s license research (AGPL attribution text differs from a commercial-license attribution).

## Design Reference

`design-reference/zodiann/screens/05-about-sources_desktop_en_dark.png` "Open-source licenses" chip row (exact dependency list shown as a baseline — update to match the actual final dependency set).

## Acceptance Criteria

- [x] Every runtime dependency with a license obligation is listed. (Read as: every declared direct runtime dependency and every bundled component, 22 tags; transitive packages stay in the inventory.)
- [x] Swiss Ephemeris's listed license matches the decision recorded in ZOD-FND-010. (The tag reads `AGPL`; a test reads the decision's status line.)

## Dependencies

- [ZOD-ABT-001](../about/ZOD-ABT-001-build-the-about-screen-hero.md) — Build the About screen hero
- [ZOD-FND-010](../foundations-architecture/ZOD-FND-010-research-and-document-the-swiss-ephemeris-license-decision.md) — Research and document the Swiss Ephemeris license decision

## Specification References

- Appendix F
- MASTER.md §9

## Notes

- **From ZOD-FND-007 (2026-11-13):** the bundled fonts are IBM Plex Sans, IBM Plex Sans Hebrew, Noto Sans Symbols, Noto Sans Symbols 2 **and Noto Sans** (third glyph fallback for ℞, product-owner decision), all SIL OFL 1.1. Each licence ships as an asset at `packages/shared_ui/assets/fonts/<family>/OFL.txt` (asset key `packages/shared_ui/assets/fonts/<family>/OFL.txt`); register and show all five. Sources and versions: `packages/shared_ui/assets/fonts/SOURCES.md`.

- **From ZOD-FND-010 (2026-11-19):** the Swiss Ephemeris chip shows the **AGPL path** chosen in [`docs/decisions/ZOD-FND-010-swiss-ephemeris-license.md`](../../decisions/ZOD-FND-010-swiss-ephemeris-license.md): AGPL attribution, and the location of the public source that matches each build (the repository and tag). It is not a commercial-license text. The text depends on the final path: ZOD-REL-003 reconfirms the path against the distribution channel, so update the chip if that changes it. Also check the other listed dependencies and fonts for AGPL compatibility, which the record leaves open.
---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "About & Sources" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*

- **From ZOD-FND-015 (2026-11-20):** the third-party inventory produced by [ZOD-FND-015](../foundations-architecture/ZOD-FND-015-apply-the-agpl-decision-to-the-repository.md) (the verified license per component, and the decision on project-owned assets) is the input to this task's chip list and to the AGPL-compatibility check left open in the note above; do not re-derive licenses here. Entries marked `Unverified` there stay unverified here. The Swiss Ephemeris vendor notice (read 2026-11-20) forbids using the authors' or Astrodienst's names to promote software that uses it, outside the preserved copyright notice, and requires its notice preserved on copies: keep the chip text to attribution and licence, not promotion. The notice names no AGPL version (drafted question Q5 in the ZOD-FND-015 record). Scope and criteria of this task are unchanged.

- **From ZOD-UI-009 (2026-11-17):** the licence names are `ZodiannTag(variant: ZodiannTagVariant.neutral, ...)` inside an LTR `Directionality` (kit's `.ltr`).

- **Done on the host (2026-12-24; plan `docs/plans/ZOD-ABT-007-open-source-licenses-list.md`).** `AboutLicensesPanel` (`lib/src/about/about_licenses_panel.dart`, the list in `about_licenses.dart`) is the last block of `AboutScreen`: 22 neutral tags `Name · LICENSE` (Swiss Ephemeris `AGPL`, astronomy-engine, Flutter, Riverpod, go_router, drift, sqlite3, shared_preferences, path_provider, intl, material_ui, share_plus, file_picker, flutter_timezone, ffi, logging, meta, and the five font families under OFL-1.1) and one sentence (`aboutLicensesSwissNote`). Product-owner decisions: all 22 direct runtime dependencies; the repository location as plain text; full licence texts and the AGPL-compatibility review are separate tasks.
- **Design departures.** The mockup shows eight names only; the tags carry their licence, and the list follows the actual dependency set (the task says to update the baseline). "IBM Plex" is two tags (Sans and Sans Hebrew) because both are bundled.
- **Tests keep the list honest** (`test/about/about_licenses_data_test.dart`): every declared hosted dependency has a tag or is a build-hook package; every package tag's licence equals the inventory row; every font tag matches its `OFL.txt` and every bundled font family has a tag; astronomy-engine matches the vendored `LICENSE`; the Swiss Ephemeris tag matches the ZOD-FND-010 status line. Each guard was shown to fail when its input was broken.
- **Fonts registered (ZOD-FND-007 note).** `registerBundledFontLicenses` adds the five `OFL.txt` texts to Flutter's `LicenseRegistry`; `startZodiann` calls it. No licences screen exists yet (separate task, product-owner decision).
- **Inventory.** The licence inventory had fallen behind `pubspec.lock` (139 of 158 entries). Section 2b of `docs/licensing/third-party-inventory.md` adds the 19 missing rows; finding F3 records that `dbus` (a Linux plugin dependency) is MPL-2.0.
- **For ZOD-REL-003 and the first tagged build:** the sentence under the tags names where the source is but says nothing about release tags (none exist). When a build is tagged, add the tag wording of `docs/licensing/source-availability-policy.md` §1 and §2; if the distribution path changes, the Swiss Ephemeris tag and the data test must change too.
- **Phone check (2026-12-24, Galaxy A51, Android 13, 1080x2400 at 420 dpi, font scale 1.1; `com.zodiann.app.devicetest` replaced in place with `adb install -r`, the package id checked with `aapt dump badging` before each install; `com.zodiann.app` is not installed and was not touched). Hebrew, dark, on the installed build (code head `f5da10c`): all 22 tags are visible and readable, start at the right edge and read left to right inside each tag, none is clipped, and the Swiss Ephemeris sentence and `github.com/yoadazani/zodiann` read in order with the full stop and address in place. English, dark: the installed build keeps the saved Hebrew language (there is no language switch until ZOD-L10-003), so English was checked with a throwaway entry point over an in-memory settings store (not committed, deleted afterwards; nothing was read from or written to the app's real storage) and the per-app locale set to en-US: the same 22 tags in the same order from the left edge, the title "Open-source licenses", and the sentence "Swiss Ephemeris is used under the GNU Affero General Public License. The source code of this app is published at github.com/yoadazani/zodiann." Nothing clipped or overflowing in either language. Restored afterwards: the regular build reinstalled with `-r`, the per-app locale cleared, system locale he-IL, font scale 1.1, screen size and density as found; the app reopened on its saved About screen in Hebrew. Not checked: the light theme, a font scale above 1.1, TalkBack, other phone sizes (the host tests cover 390 wide at text scale 2).**
