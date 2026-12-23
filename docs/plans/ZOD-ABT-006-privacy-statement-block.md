# ZOD-ABT-006 Build the Privacy statement block: Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans (sequential, native; no independent work here, see "Execution"). Steps use checkbox (`- [ ]`) syntax.

**Goal:** Add the Privacy block to the About screen: a shield icon, the title "Privacy" and the fixed sentence "No account, no network access, no analytics. Settings and saved squares stay on this device.", in English and Hebrew, matching the kit, and prove the sentence is true of the shipped build.

**Architecture:** App layer only (`apps/astro_mobile`, `packages/shared_ui` ARBs). A small reusable `AboutNote` widget (icon, bold title, secondary text) in `lib/src/about/about_note.dart`, because the kit's "Not advice" block (ZOD-ABT-005) is the same `.panel.note`; ABT-005 will reuse it. `AboutScreen` gains the block under the hero. No new tokens, no new dependency.

**Tech Stack:** Flutter 3.50 / Dart 3.14 (FVM), `flutter_test`, melos.

**Spec / sources:** DATA-5 to DATA-8; MASTER §9; `design-reference/zodiann/_source/about.html` lines 14-17 and 77 (`.note`, the Privacy section), `kit.js` lines 80 and 144 (copy); screenshots `screens/05-about-sources_desktop_{en_dark,he_dark,he_light}.png`; `docs/privacy/dependency-audit.md` (ZOD-DAT-011, ZOD-NFR-016).

## Decisions

- **D1 (product owner, 2026-12-24): "this device" is plain text.** The task text says "inline emphasis/link style per the mockup", but the mockup (kit source and all three screenshots) shows the whole sentence as one plain run: no emphasis, no link. The design reference outranks the task wording (specification order), so the sentence is a single `Text`. The task file gets a Notes line recording the discrepancy. No navigation target is invented.
- **D2: the block's structure is the kit's `.panel.note`.** A `ZodiannPanel` with a body padding of 20 (kit `padding: var(--s5)`), holding a two-column grid: the icon (auto width) and a column with the title and the text, 12 apart (`--s3`).
  - Icon: `ZodiannIcons.shield`, colour `accentStrong`, size the icon token default.
  - Title: the kit's `<b>` is the body size at weight 700 in `text` colour (browser default bold), 4 below. Use `textStyles.body` with `FontWeight.w600`; if the plan-time check of the screenshot shows 700 against the font's available weights, use what the bundled IBM Plex provides and note it. (Checked against the screenshot in Task 4.)
  - Text: `text-2`, the small size (kit `--fs-sm`, 13), line height 1.55. A documented local derivation of the kit rule from `textStyles.small`/`body`, as the hero did, since no token role has 1.55.
  - The panel takes the column width; the title and the text wrap, nothing truncates.
- **D3: placement.** The screenshot's second column order is Gann method, Not advice, Privacy, licenses. Those blocks do not exist yet (ABT-002 to 005, 007), and the screen is one column today. This task appends the Privacy block below the hero, in one column. Two-column desktop placement is the job of the task that adds the second block of the column (ABT-004/005); this task does not build the grid. `AboutScreen` takes the block as a child in a `Column` with a gap of `ZodiannSpace.s5` (kit `gap: var(--s5)`), so later tasks insert theirs around it.
- **D4: copy and l10n.** Two keys in both ARBs: `aboutPrivacyTitle` ("Privacy" / "פרטיות") and `aboutPrivacyText`, the exact kit strings (`kit.js` 80 and 144): English "No account, no network access, no analytics. Settings and saved squares stay on this device." and Hebrew "בלי חשבון, בלי גישה לרשת ובלי אנליטיקה. ההגדרות והריבועים השמורים נשארים במכשיר." Each with an `@` description naming DATA-5 to DATA-8 and the kit key. No literals in the widget (L-8).
- **D5: the factual-truth criterion.** The sentence makes four claims; each is tied to an existing enforced check, and one new test ties the copy to them:
  - *No account, no analytics:* the dependency ledger's denylist and `dependency_audit_test.dart` (ZOD-DAT-011).
  - *No network access:* `no_network_test.dart` and `platform_links_test.dart` guard the manifests; the release and main manifests declare no `INTERNET` permission (only `debug` and `profile` do, for the tooling), and the ZOD-DAT-011 device capture showed no traffic.
  - *Settings and saved squares stay on this device:* local SQLite storage (DATA-6); export and import are user-initiated file moves (DATA-9), not sync, so the claim stays true.
  - New test `test/about/privacy_claims_test.dart` (Task 3): the **main** manifest has no `INTERNET` (and no other of the network-reaching permissions already listed by `no_network_test.dart`, reused by reading the same list if it is exported, otherwise stating only `INTERNET`); `docs/privacy/dependency-audit.md` still has no "needs owner" or open finding for a runtime network path. It is a tripwire that fails if the shipped build starts to contradict the copy; the verification record also cites the ZOD-DAT-011 evidence at its commit.
- **D6: the title is not a heading panel head.** The kit has no `.panel-head` here; do not use `ZodiannPanelHead`.
- **D7: accessibility.** The shield icon is decorative (no semantic label); the title and text read in order as one block; `MergeSemantics` is not used so a screen reader still gets the two text nodes. Contrast: `text-2` on `surface` is already covered by the token contrast tests (ZOD-NFR-009); `accentStrong` on `surface` is checked in Task 4 against 3:1 for the icon (non-text), both themes.

## Scope

In: `about_note.dart`, the Privacy block on `AboutScreen`, the two strings, tests, the task-file Notes, PROGRESS and TASKS.
Out: Not advice (ABT-005), the sources, method, Gann and licenses blocks, the two-column grid, any link or emphasis on "this device" (D1).

## Execution

Sequential, native (`executing-plans`). No independent work: every step edits the same `about` files and one ARB pair.

## Tasks

### Task 1: Copy (l10n)

- [ ] Test first (`test/l10n_test.dart` pattern used for the About keys): both languages resolve `aboutPrivacyTitle` and `aboutPrivacyText`; the English text equals the sentence in D4 exactly, the Hebrew equals the kit's Hebrew exactly, and the title is "Privacy" / "פרטיות". Run: fail.
- [ ] Add the keys with `@` descriptions to `packages/shared_ui/lib/l10n/app_en.arb` and `app_he.arb`; regenerate with the project's l10n command; run: pass.

### Task 2: `AboutNote` widget (TDD)

Tests first in `test/about/about_note_test.dart`, using `pumpAt` from `test/support/page_harness.dart`.

- [ ] Wide (1440) en dark: the panel has the 1 px `line-soft` border and radius 12 (via `ZodiannPanel`); body padding 20; the icon is the shield, in `accentStrong`; the title's left edge and the text's left edge align; the title is above the text with 4 between; the icon-to-text gap is 12.
- [ ] Phone (390): same structure, no overflow.
- [ ] Hebrew (rtl): the icon sits at the right (start) edge, text right-aligned by direction alone; light theme pumps with no overflow and the icon colour is the light `accentStrong`.
- [ ] Text scale 2.0 at 390 and 1440: no overflow, the text wraps, nothing clipped.
- [ ] The icon has no semantics label (decorative); the title and text are found as separate text nodes.
- [ ] Run: fail. Implement `AboutNote({required ZodiannIconData icon, required String title, required String text})` from D2 with tokens only. Run: pass.

### Task 3: The Privacy block on the screen, and the truth test

- [ ] `about_screen_test.dart`: the screen shows the hero and then the Privacy block, in that order, with the exact English sentence at 1440 and in Hebrew; content stays capped at 1180 and centred; the gap between hero and block is `ZodiannSpace.s5`; at phone width the block is full width with no overflow. Run: fail.
- [ ] Implement: `AboutScreen` builds a `Column` of the hero and `AboutNote(icon: ZodiannIcons.shield, title: l.aboutPrivacyTitle, text: l.aboutPrivacyText)`. Run: pass.
- [ ] `test/about/privacy_claims_test.dart` (D5): main manifest has no `INTERNET`; the ledger has no open finding for a runtime network path. Run it against the current tree (it must pass) and temporarily add `INTERNET` to the main manifest to see it fail for the right reason, then revert. Record both results.
- [ ] Check `screen_switch_test.dart` and `app_router_test.dart` still pass (About is pumped through the real router there); update any assertion that counted About's children.

### Task 4: Visual and device verification

- [ ] Throwaway preview under `tool/` only if needed (the `tool/*_preview.dart` pattern); do not commit it. Leave the two untracked `ui016/ui017` previews alone.
- [ ] Compare the host render with desktop en dark, he dark, he light, and the phone mockups under `responsive/mobile/`: icon position, title weight and size, text size and line height, panel padding (the phone mockup may differ from the desktop 20; if so, follow it and note it). Resolve D2's title-weight check here.
- [ ] Contrast check of `accentStrong` on `surface`, both themes (D7).
- [ ] On the physical Android phone with the `com.zodiann.app.devicetest` build (no emulator; never replace the installed app): scroll About, read the block in Hebrew dark. If the phone is unavailable, record the criterion as host-verified.

### Task 5: Verification and documentation

- [ ] Run, one package at a time (low memory; the pinned SDK by path, since the FVM launcher swallows exit codes): `flutter test` in `apps/astro_mobile` (the about, l10n, router tests, then the whole package), `dart test test/architecture` at the repo root, `flutter analyze`, `dart format --set-exit-if-changed`. Record command, exit code, counts and the commit they cover.
- [ ] Update `ZOD-ABT-006` task status and its Notes (the D1 discrepancy, the truth evidence, "Not advice reuses `AboutNote`"), `TASKS.md`, and `docs/PROGRESS.md` (plan path, decision D1, verification, git state). Do not alter the acceptance criteria. Keep approval history out of the docs.
- [ ] Independent whole-branch review by a fresh reviewer; fix important findings test-first. Commit, push, open the PR; record the link.

## Risks

- The title weight and the note's phone padding are not in tokens; they are settled against the mockups in Task 4 and recorded.
- "No network access" is true of release builds only; debug and profile manifests carry `INTERNET` for tooling. The copy describes the shipped build; the test pins the main manifest, and the release APK evidence is in the ZOD-DAT-011 record.
- An iOS build is not verified (no macOS access); the claim for iOS rests on the ledger's darwin-source reads, as recorded in ZOD-DAT-011.
- Future export/share features (ZOD-XLS-011) hand files to the system share sheet; that stays user-initiated and local, so the sentence stays true, but any feature that sends data off the device must revisit this copy.

## Plan review

_Pending: the plan-reviewer round 1 runs before the plan is presented._
