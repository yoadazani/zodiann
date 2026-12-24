# ZOD-ABT-006 - Build the Privacy statement block

## Metadata

- **ID:** ZOD-ABT-006
- **Category:** [About & Sources](../README.md#about) (`about/`)
- **Phase:** Phase 4
- **Priority:** Medium
- **Status:** Done (host and phone)
- **Scope:** MVP

## Description

Build the privacy block confirming no account, no network access, no analytics, with a link-style reference to where data lives.

## Implementation Details

- Fixed copy: "No account, no network access, no analytics. Settings and saved squares stay on this device." with "this device" as an inline emphasis/link style per the mockup.

## Design Reference

`design-reference/zodiann/screens/05-about-sources_desktop_en_dark.png` "Privacy" block.

## Acceptance Criteria

- [x] Copy matches the reference exactly and is factually true of the shipped build (verified jointly with ZOD-DAT-011's audit).

## Dependencies

- [ZOD-ABT-001](../about/ZOD-ABT-001-build-the-about-screen-hero.md) — Build the About screen hero
- [ZOD-DAT-011](../settings-persistence/ZOD-DAT-011-verify-no-network-analytics-third-party-data-paths-exist.md) — Verify no network/analytics/third-party data paths exist

## Specification References

- DATA-5
- DATA-6
- DATA-7
- DATA-8
- MASTER.md §9

## Notes

- **Done on the host (2026-12-24; plan `docs/plans/ZOD-ABT-006-privacy-statement-block.md`).** The block is `AboutNote` (`lib/src/about/about_note.dart`, the kit `.panel.note`) with the shield icon, shown by `AboutScreen` under the hero; the strings are `aboutPrivacyTitle` and `aboutPrivacyText` in both ARBs, the kit text exactly.
- **Design discrepancy.** The task text asks for "this device" as an inline emphasis or link, but the kit source and all screenshots show the sentence as plain text. The product owner decided (2026-12-24): plain text, as the mockup.
- **Truth of the copy.** Rests on the existing guards: `platform_links_test` and `no_network_test` (the main manifest has no `INTERNET`; adding it made both fail), `dependency_audit_test`, and the ZOD-DAT-011 record (release APK without `INTERNET`, device capture with no traffic). A feature that sends data off the device must revisit this copy.
- **For ZOD-ABT-005:** reuse `AboutNote` with the alert icon. Padding is 20 on every width (the kit has no phone override); the title is the body role at w600 (IBM Plex has no 700).
- **Phone check (2026-12-24, Galaxy A51, Android 13, `com.zodiann.app.devicetest` debug build installed over the earlier test build with the owner's approval; `com.zodiann.app` was not installed and not touched):** About in Hebrew, dark: the shield at the start (right) edge, the bold title, the exact Hebrew sentence on two lines, the panel full width inside the 16 gutters below the hero, no overflow.

---

*Part of the [Zodiann development task breakdown](../TASKS.md). Source category: "About & Sources" — see [`../TASKS.md`](../TASKS.md) for the full index, execution order, and open decisions.*
