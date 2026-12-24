# ZOD-ABT-007 Build the Open-source licenses list: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; no independent work, see "Execution"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Add the last About block, "Open-source licenses": a panel head over a wrapping row of neutral tags, one per open-source component the app ships with an attribution duty. The Swiss Ephemeris tag states the AGPL path chosen in ZOD-FND-010. A guard test keeps the list in step with the declared dependencies, so a dependency added later cannot be forgotten.

**Architecture:** App layer only (`apps/astro_mobile/lib/src/about/`). One data file (`about_licenses.dart`, the list), one widget (`AboutLicensesPanel`, built from `ZodiannPanel`, `ZodiannPanelHead` and `ZodiannTag`), the panel placed last on `AboutScreen`. Two ARB strings for the title and the Swiss Ephemeris source line. The chip texts are proper names and licence identifiers, so they are not translated (kit: `<span class="tag neutral ltr">`).

**Tech Stack:** Flutter 3.50 / Dart 3.14 (FVM), `flutter_test`, melos, gen-l10n.

**Spec / sources:** Specification Appendix F; `design-reference/zodiann/MASTER.md` §9 (line 286: "…and licenses"); `design-reference/zodiann/_source/about.html` lines 20 (`.lic`: flex, wrap, gap `s2`, padding `s5`) and 78 to 79 (the panel); `kit.js` `licenses` (en "Open-source licenses", he "רישיונות קוד פתוח"); `screens/05-about-sources_desktop_en_dark.png`; task notes from ZOD-FND-007, ZOD-FND-010, ZOD-FND-015 and ZOD-UI-009; `docs/decisions/ZOD-FND-010-swiss-ephemeris-license.md`; `docs/licensing/third-party-inventory.md` and `source-availability-policy.md`.

## Facts found while planning

- **The task's baseline list is out of date.** The baseline (the mockup and the task text) names Swiss Ephemeris, astronomy-engine, Flutter, Riverpod, go_router, drift, IBM Plex, Noto Sans Symbols. The app's declared runtime dependencies also include `sqlite3`, `shared_preferences`, `path_provider`, `share_plus`, `file_picker`, `flutter_timezone`, `intl` and `material_ui`; the bundled fonts are five families (IBM Plex Sans, IBM Plex Sans Hebrew, Noto Sans, Noto Sans Symbols, Noto Sans Symbols 2), not two (ZOD-FND-007 note).
- **The licence inventory is stale.** `third-party-inventory.md` has 119 lock rows read on 2026-11-20 to 2026-11-26; `pubspec.lock` now has 158 entries. `share_plus`, `file_picker` and `flutter_timezone` (all direct runtime dependencies of the app) have no row. The standing process note says each added dependency must be added to the inventory. ZOD-FND-015 says not to re-derive licences, so rows already read are reused; rows that do not exist yet must be read once, with the inventory's own method, before a chip may name their licence.
- The verified licences for the chips already in the inventory: Flutter BSD-3-Clause, `flutter_riverpod` and `riverpod` MIT, `go_router` BSD-3-Clause, `drift` MIT, `sqlite3` MIT, `shared_preferences` BSD-3-Clause, astronomy-engine MIT (vendored, `native/astronomy_c/upstream/LICENSE`), the five fonts SIL OFL 1.1, Swiss Ephemeris AGPL (the FND-010 record). The native SQLite library that `sqlite3` loads is not in the inventory (`Unverified`).
- The app declares no network access, so the source line is plain text, not a link (no `url_launcher`).

## Decisions

- **D1: what a tag says.** Each tag reads `Name · LICENSE-ID` (for example `Riverpod · MIT`, `IBM Plex Sans · OFL-1.1`), not the name alone, so criterion 2 can be checked. The kit shows names only; this is the one deliberate departure from the mockup. Swiss Ephemeris reads `Swiss Ephemeris · AGPL` with no version, because the vendor notice names none (ZOD-FND-015 Q5). Both parts are in one `ZodiannTag` (neutral variant, left to right), never translated. A component whose licence is `Unverified` would show its name alone; there is none today.
- **D2: the list is the direct runtime dependencies of every workspace package that `apps/astro_mobile` reaches, plus bundled non-package components.** Chips: Swiss Ephemeris (AGPL-3.0), astronomy-engine (MIT), Flutter (BSD-3-Clause), Riverpod (MIT), go_router (BSD-3-Clause), drift (MIT), sqlite3 (MIT), shared_preferences, path_provider, intl, material_ui, share_plus, file_picker, flutter_timezone (each with the licence read from its `LICENSE`), and the five fonts (OFL-1.1). The workspace packages also declare `ffi`, `logging` and `meta` as runtime dependencies (`ffi` is imported by the Swiss binding); whether they get chips is O1. `hooks`, `code_assets` and `native_toolchain_c` are build-hook packages, not shipped. Transitive packages (about 80 in the runtime closure as of the stale inventory; not recomputed here) are not chips; they stay in the inventory. Whether that satisfies "every runtime dependency with a license obligation" is open decision O1.
- **D3: Swiss Ephemeris sentence.** Under the tags, one translated sentence. English: "Swiss Ephemeris is used under the GNU Affero General Public License. The source code of this app is published at github.com/yoadazani/zodiann." Hebrew: the same meaning (`ZodiannLocalizations.aboutLicensesSwissNote`). It states attribution, licence and where the source is (FND-010 and FND-015 notes). It does not name Astrodienst or the authors, does not promote, names no AGPL version, carries the location as plain text (no link: the app has no network) and **makes no claim about release tags**: `git tag` is empty and ZOD-REL-003 is open, so the tag wording (source-availability policy §1 and §2) is added when the first build is tagged (recorded in the task Notes).
- **D4: the data is one Dart constant, guarded by tests.** `kAboutLicenses` is a const list of `AboutLicense(name, licenseId, package?)`. The `package` field names the pub package(s) a chip stands for. A guard test reads the `dependencies:` of `apps/astro_mobile/pubspec.yaml` and every `packages/*/pubspec.yaml` (hosted entries only; `path:` and `sdk:` skipped; `flutter_localizations` is covered by the Flutter chip) and requires each to be a chip's package, or to appear in a small `kCoveredBy` map in the test with a stated reason (for example `flutter_riverpod` and `riverpod` are the Riverpod chip; `hooks`, `code_assets` and `native_toolchain_c` are build-time hook packages). `ffi`, `logging` and `meta` are chips or `kCoveredBy` entries as O1 is answered.
- **D4a: guard mechanics.** No new dependency (the app has no `yaml` package and the pubspecs are out of scope): the test scans lines. The repo root is `../..` from the test's working directory (`apps/astro_mobile`). A `dependencies:` block runs from that header to the next top-level key; an entry is a two-space `name:` line; an entry with an inline version value is hosted, and an entry with no inline value (nested `path:`, `sdk:` or `git:`) is skipped. `flutter` (sdk) is a bundled component named in the test, so the Flutter chip's `package` is satisfied. The inventory parse matches table rows starting `| <name> | <version> |` in section 2 and the section 2a rows and takes the License column; a missing row is a failure naming the package; a licence of `Unverified` fails a chip that states a licence id. A negative unit check runs the parser on an inline sample (hosted, `path:`, `sdk:`), and the guard asserts it found at least 14 hosted runtime dependencies, so it cannot pass vacuously. A dependency added later with no chip fails the test: this is the standing process note made executable. A second test reads the inventory file and requires every chip that maps to a package to carry the licence the inventory states for it.
- **D5: Swiss Ephemeris tag follows FND-010.** A test reads `docs/decisions/ZOD-FND-010-swiss-ephemeris-license.md` and requires its status line "DECIDED ... (path A, AGPL)", and requires the tag to say `AGPL` and the FND-015 record to say the notice names no version. If ZOD-REL-003 changes the path the test fails and points at this tag. The test reads no inventory row for Swiss Ephemeris (it is not a package); the decision record is its source.
- **D6: placement and layout.** One column, last block, after Privacy, `s5` below it, as ABT-003 D7 and ABT-004 D6 (the two-column grid is still not built). Panel head over a body; the chips in a `Wrap` with spacing `s2` both ways and body padding `s5` (kit `.lic`). Wrapping is by the layout, never truncated. The chip row mirrors in Hebrew by direction (the kit's chips sit at the start edge); each chip's own text is LTR.
- **D7: nothing is tappable.** The task asks for a list, the kit has no link or sheet, and the app has no network. Full licence texts (the BSD/MIT notices that binary redistribution asks to reproduce) are not built here; see O3.
- **D8: accessibility.** The panel title is a semantics header (as the other panels). Each `ZodiannTag` already announces its label; the chips are not focusable. Text follows the system text scale; the row wraps at scale 2.

## Settled decisions

- **O1: scope.** All 22 direct runtime dependencies and bundled components get a tag (the 19 of D2 plus `ffi`, `logging`, `meta`).
- **O2: source line.** The repository location is printed as plain text (`github.com/yoadazani/zodiann`) in the Swiss Ephemeris sentence.
- **O3: licence texts.** Full BSD, MIT and Apache licence texts through the licence registry are a separate task, not built here.
- **O4: tag format.** `Name · LICENSE`.
- **O5: fonts.** The OFL texts of the five font families are registered with `LicenseRegistry` at startup (`registerBundledFontLicenses`, called from `startZodiann`).
- **O6: AGPL compatibility.** A separate legal review; not done here.

## Implementation notes (differences from the plan as first written)

- **Swiss Ephemeris tag reads `AGPL`, not `AGPL-3.0`.** The vendor notice names no AGPL version (ZOD-FND-015 Q5); a version on the tag would claim more than the record supports. The data test requires `AGPL` and the FND-010 status line "DECIDED ... (path A, AGPL)".
- **Inventory: 19 rows, not 3 (Task 1).** Counting the lock against the inventory found 19 entries with no row, all in the app's declared graph because `share_plus`, `file_picker` and `flutter_timezone` pull plugins, `url_launcher_*`, `cross_file`, `win32`, `dbus` and others. All 19 are in section 2b; finding F3 records that `dbus` is MPL-2.0 (a Linux plugin dependency only).
- **Hebrew bidi.** The Hebrew sentence puts its three Latin runs in Unicode isolates inside the panel (right-to-left only), because without them the full stop and the comma next to the runs land at the wrong end of the line. The ARB text stays plain (the analyzer rejects raw isolate characters in generated Dart). General isolation stays ZOD-L10-006.
- **Guard mechanics (D4a) as built.** `test/about/about_licenses_data_test.dart` finds the repository root by walking up from the working directory, scans pubspecs and the inventory by line, strips carriage returns (the lock and inventory files have CRLF on Windows), and was proved not to pass vacuously (a sample scan; a tag removed; a licence changed; a fake package; a changed FND-010 status line).

## Scope

In: `about_licenses.dart`, `about_licenses_panel.dart`, the panel on `AboutScreen`, two ARB keys per locale (title, source line) with regenerated l10n, tests, the inventory rows for `share_plus`, `file_picker` and `flutter_timezone` (and the three stale-row notes in section 8), the ABT-007 task Notes and status, `TASKS.md`, PROGRESS.
Out: the AGPL-compatibility check (O6); the two-column grid; licence texts or a licences screen (O3); reading the other ~36 lock entries added since the inventory (recorded as an inventory finding, not done here); any change to the dependencies or to `shared_ui`; bidi isolation of Latin runs in Hebrew prose (ZOD-L10-006); the Swiss Ephemeris distribution-channel question (ZOD-REL-003).

## Execution

Sequential, native (`executing-plans`). No independent work: the data, the panel, the ARBs and the screen all edit the same About files and one ARB pair.

## Tasks

### Task 1: Inventory rows for the three unread direct dependencies

- [ ] Read the `LICENSE` of the locked versions in the pub cache (`share_plus` 13.3.1, `file_picker` 13.6.3, `flutter_timezone` 5.1.1) and check each against the lock's `sha256`, with the inventory's method (section 1: normalised word comparison against the SPDX texts). Record the licence, match, first copyright line, source and date in `third-party-inventory.md` section 2 as new rows, and mark their scope (runtime closure, from `dart pub deps --json`, read-only). Add a short note in section 8 that the lock has 158 entries against 119 rows and lists the entries that remain unread (computed by a script against `pubspec.lock`, names in the record). A package whose licence cannot be read is marked `Unverified` and its chip shows no licence id; the plan then goes back to the owner.
- [ ] Commit (`docs(ZOD-ABT-007): …`).

### Task 2: Copy and the data (tests first)

- [ ] `test/about/about_licenses_copy_test.dart`: via `lookupZodiannLocalizations` for `en` and `he`, `aboutLicensesTitle` equals "Open-source licenses" / "רישיונות קוד פתוח" and `aboutLicensesSwissNote` equals the D3 text; the Hebrew has Hebrew letters and no ASCII word other than "Swiss Ephemeris" and "Zodiann".
- [ ] `test/about/about_licenses_data_test.dart`: the guard of D4 (every declared hosted dependency has a chip or a `kCoveredBy` entry; every chip's `package` is a declared dependency or a bundled component named in the test), the inventory agreement of D4, the Swiss Ephemeris decision check of D5, no duplicate chip names, every chip's label contains no translatable word.
- [ ] Run them. Expected: compile failure (`aboutLicensesTitle` and `about_licenses.dart` do not exist).
- [ ] (The keys are used only by the panel in Task 3; if the root key checks fail on unused keys in this commit, move the ARB step to Task 3.) Add the ARB keys with `@` descriptions to `packages/shared_ui/lib/l10n/app_en.arb` and `app_he.arb`; run `flutter gen-l10n` in `packages/shared_ui`; run `melos run l10n:check` and `dart test test/architecture/arb_keys_test.dart` at the repo root. Add `about_licenses.dart` with the list. Run both test files: pass. Mutation proof: delete one chip, see the guard fail; change the Swiss licence id, see the D5 test fail; restore. Commit.

### Task 3: The panel (TDD)

Tests first in `test/about/about_licenses_panel_test.dart` (`pumpAt` from `test/support/page_harness.dart`, `loadPlexFonts`).

- [ ] The title, every chip's text (written out in the test, not imported from the list), the Swiss line; each chip is a `ZodiannTag` of the neutral variant under an `ltr` `Directionality` in the Hebrew build; the chip row starts at the right edge in Hebrew and at the left in English.
- [ ] Layout at 1440, 834 and 390 wide and at text scale 2: no overflow; the chips wrap; the horizontal and vertical gaps are `s2`; body padding `s5`; the panel keeps the About width.
- [ ] Semantics: the title is a header; each chip has its text as label; the Swiss line is plain text, not a link.
- [ ] Run the file. Expected: compile failure (`about_licenses_panel.dart` missing).
- [ ] Implement `AboutLicensesPanel`; run: pass. Commit.

### Task 4: The screen, then visual and device verification

- [ ] Tests first in `test/about/about_screen_test.dart`: blocks run hero, sources, method, Gann, Not advice, Privacy, Open-source licenses, each 20 apart; the Hebrew screen shows the Hebrew title and the Latin chip names left to right. Run: fails (panel not on the screen).
- [ ] Add `SizedBox(height: ZodiannSpace.s5)` and `AboutLicensesPanel()` after the Privacy note; update the class comment. Run the about tests, `screen_switch_test.dart`, `app_router_test.dart`. Commit.
- [ ] Throwaway render under `test/` (deleted, never committed; leave the untracked `ui016/ui017` previews alone). Compare with the desktop en dark, he dark and he light mockups: head, chip size and colour, gaps, wrapping, the Swiss line's size and colour and, in Hebrew, where the Latin runs "Swiss Ephemeris" and "Zodiann" land inside the sentence (not bidi-isolated until ZOD-L10-006); record the deviations (more chips, the licence ids, the extra line).
- [ ] On the physical Android phone with the `com.zodiann.app.devicetest` build (no emulator; never replace or remove the installed app): scroll About to the end in Hebrew dark; the chips wrap, stay left to right and nothing clips. English is host-verified (no language switch until ZOD-L10-003).

### Task 5: Verification and documentation

- [ ] Run, one package at a time (low memory; the pinned SDK called by path, since the FVM launcher swallows exit codes): `flutter test` in `apps/astro_mobile` (about and l10n tests first, then the whole package), `flutter test` in `packages/shared_ui`, `dart format --set-exit-if-changed` and `flutter analyze` for both, `dart test test/architecture` and `dart run tool/check_l10n.dart` at the root, `dart run melos run lint`; record exit codes, counts and the head commit. The guard reads files outside the package (`../..`); confirm it passes from the CI working directory as well as locally.
- [ ] Documentation, only after verification: ABT-007 task file Status and Notes (D1 to D5, the open decisions as answered, the stale-inventory finding, the D3 re-read-at-first-tag note, and the components shown name-only because their licence is `Unverified`), `TASKS.md`, PROGRESS (plan path, decisions, verification, Git State, Next Recommended Task). Never record approval history (project memory).
- [ ] Independent whole-branch review by a fresh reviewer; fix important findings test-first. Commit, push, open the PR; record the link.

## Risks

- A licence id on a chip is a legal-looking claim. Each one is the licence text found in the package's file (the inventory's wording: "as read"), the Swiss Ephemeris one is the owner's decision, and nothing says "compliant" or "cleared". The sentence in D3 is attribution only.
- **The D3 sentence states policy intent, not a present fact.** `source-availability-policy.md` §1.4 says an untagged build is not distributed and §1.6 leaves the tag name open; no tag exists yet and ZOD-REL-003 is open. The wording follows policy §1 and §2 and must be re-read when the first build is tagged (recorded in the task Notes).
- The Hebrew sentence carries Latin runs ("Swiss Ephemeris", "Zodiann") that are not bidi-isolated until ZOD-L10-006; Task 4's visual check looks at where they land.
- The inventory is incomplete for about 36 lock entries and `Unverified` for the engine, SQLite library, Android and iOS components; the chips do not claim those. The note in section 8 records it.
- Swiss Ephemeris's AGPL version is unstated (Q5) and the distribution channel is open (ZOD-REL-003): the chip and sentence must be revisited if either changes (D5 test).
- About 19 chips make the block taller than the mockup's two rows; it wraps to about four rows on desktop and more on a phone.
- iOS render not verified (no macOS access).

## Plan review

### Round 1 (plan commit `d3a8a311`)

Verdict: needs user decision. 0 Critical, 5 Important, 5 Minor, 4 user decisions.

- I1 (workspace packages' `ffi`, `logging`, `meta` dropped): applied (D2, D4; O1 now includes them).
- I2 (FND-007 "register all five"): applied as open decision O5.
- I3 (AGPL-compatibility check unowned): applied as O6 and an Out line.
- I4 (guard mechanics unspecified): applied (D4a).
- I5 (D3 states policy intent as fact): applied (Risks, task Notes).
- M1 (ARB and key-check order): applied (Task 2). M2 (Unverified chip format): applied (D1, D4a). M3 (about 80 is not a fact): applied (D2). M4 (Latin runs in Hebrew): applied (Risks, Task 4). M5 (guard working directory): applied (Task 5).
- Open for the owner: O1 to O6.

### Round 2 (revision `2c1978ec`)

Verdict: needs user decision (O1 to O6 only). 0 Critical, 0 Important; all round 1 findings resolved. The guard mechanics (D4a) were checked against the pubspecs and the inventory table format and are implementable; the 17 hosted dependency names exceed the guard's floor of 14.

- M6 (Task 4 omitted the Hebrew Latin-runs check): applied.
- M7 (entry rule ambiguous for `git:`; `flutter` as a bundled component): applied (D4a).
- M8 (Task 5 Notes omitted the D3 re-read note and the name-only list): applied.

### Independent whole-branch review (after implementation, code head `fc5c5210`)

Verdict: no Critical findings; 3 Important (records), 8 Minor.

- I1 (the plan in the working tree contradicted the build: AGPL-3.0, "release tag", old open decisions): applied (D1, D3, D5 rewritten; the open-decisions section replaced by "Settled decisions").
- I2 (PROGRESS and the task file stale): applied (see the task Notes and PROGRESS).
- I3 (the sentence promised release tags that do not exist): applied; the sentence now states only where the source is (D3), and the tag wording waits for ZOD-REL-003 or the first tagged build.
- M1 (licence compared with `startsWith`): applied (first token, equality). M2 (SDK dependencies not covered by the guard): applied (a Flutter-tag test). M4 (build-only packages unchecked): applied (no runtime import of `hooks`, `code_assets`, `native_toolchain_c`). M5 (a missing OFL asset): a comment records it is a build error, covered by two tests. The repository URL is checked against the Hebrew text by the panel test (the isolation silently does nothing if the ARB string changes).
- M3 (Swiss tag partly hard-coded; no inventory row for Swiss Ephemeris): left as is, recorded in D5. M6 (isolate marks in the semantics label): left; TalkBack ignores them (phone check pending). M7 and M8: no action.
