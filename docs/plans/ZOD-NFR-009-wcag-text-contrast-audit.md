# ZOD-NFR-009: WCAG AA Text Contrast Audit (NFR-X5) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Prove, with one automated audit, that every text-on-background token pair the app actually uses meets WCAG AA in both themes, and fix the pairs that do not.

**Architecture:** One audit test in `shared_ui` holds an explicit manifest of used pairs (text pairs at 4.5:1, non-text marks and glyph colours at 3:1) and checks both themes. Failures found by the audit are fixed at the narrowest point (a label colour or a token value), with MASTER.md updated to match.

**Tech Stack:** Flutter 3.50.0 (FVM), `flutter_test`.

**Spec:** `docs/development/performance-accessibility-reliability/ZOD-NFR-009-audit-wcag-aa-text-contrast-in-both-themes-nfr-x5.md`; `assets/zodiann-specification.md` NFR-X5; `design-reference/zodiann/MASTER.md` §2.1, §14.

## Global Constraints

- Branch `task/ZOD-NFR-009-wcag-text-contrast-audit`, from `main` @ `cb31d3b`. Never commit to `main`.
- Sequential, in this session. No subagent implementation.
- Tests run one package at a time with the pinned SDK by path: `/c/Users/user/fvm/versions/3.50.0/bin/flutter` (the launcher swallows exit codes). Below, `flutter` means that binary, run in the package directory.
- Colour literals live only in `packages/shared_ui/lib/src/theme/tokens/` (ARCH-7).
- Acceptance criteria are not changed. Text is 4.5:1 (WCAG 1.4.3, all text here is under 18 px or not bold-large); non-text marks are 3:1 (WCAG 1.4.11).

## Decisions

- **D1 (owner, 2026-12-16):** the solid danger button label becomes `onAccent` (near-black, 5.86:1) in the dark theme only; light keeps white (4.53:1). This changes `ZodiannStates.onDangerSolid` into a per-theme value and the ZOD-UI-004 decision D2 is superseded.
- **D2 (owner, 2026-12-16):** the audit decides per pair. Only pairs actually used for text must pass; fix the narrowest thing; update MASTER.md to match any token change. Non-text graphics are held to 3:1.
- **D3:** the manifest lists pairs by token name with a one-line "used by" note, so the claim "actually used" can be reviewed. Pairs found unused (for example `ok` as text, which no widget uses) are listed as "not used for text" and not asserted at 4.5:1.

## Measured so far (token values, host maths)

Fail at 4.5:1: dark white-on-`danger` 3.37; dark `text-3` on `surface-2` 4.48 and `surface-3` 4.05; light `danger` on `bg` 4.19, `bg-raised` 3.97, `surface-2` 4.15, `surface-3` 3.79; light `ok` on `bg-raised` 4.39 and `surface-3` 4.20. Light zodiac, body and aspect colours on `bg` are 2.95 to 4.39 (glyph graphics, 3:1 rule; `conj` 2.95 and `soft` 3.05 sit at the edge and are checked in Task 1). Task 1 confirms which of these pairs are really used.

## Review Focus

- A used pair that is not in the manifest passes unnoticed: Task 1 builds the manifest from a grep of every `surfaces.text*`, `danger`, `ink` and `onAccent` use, and lists the grep in the test header.
- Alpha-blended colours (`accent-soft`, `dangerSoft` halo, `plannedOpacity` 40 %, disabled 42 %) are not opaque: the audit composites them over their backdrop before measuring; disabled text is exempt under WCAG 1.4.3 and the test says so.
- Hover and pressed brightness filters change a label's backdrop: the dangerSolid and primary labels are checked in the rest state and at `hoverBrightness` and `pressedBrightness`.
- Changing light `danger` also moves the Mars marker, aspect `hard`, borders and the banner: Task 3 reruns the full package suites that read it.
- Light-theme zodiac, body and aspect glyph colours on `bg`: held to 3:1 and checked, not 4.5:1.

---

### Task 1: The audit manifest and test

**Files:**
- Create: `packages/shared_ui/test/theme/wcag_text_contrast_test.dart`
- Test only; the existing `contrast_test.dart` stays (its header points to this file as the full audit).

**Interfaces:**
- Consumes: `graphiteTokens`, `porcelainTokens` (`ZodiannTokens`: `.surfaces`, `.square`, `.zodiac`, `.bodies`, `.aspects`), `ZodiannStates`, `zodiannButtonColors`-style resolver in `zodiann_button_colors.dart`.
- Produces: `_Pair(String fg, String bg, double min, String usedBy)` rows and `double contrast(Color fg, Color bg)` (composites a translucent `fg` or `bg` over the opaque page colour first).

- [ ] **Step 1: Re-grep the used pairs.** `rg -n "\.(text|text2|text3|danger|ok|onAccent|cellInk|axisInk|diagInk|eighthInk)\b" packages/*/lib` plus `onDangerSolid`; for each hit record the backdrop (`bg`, `bgRaised`, `surface`, `surface2`, `surface3`, a fill). Put the result as the manifest.
- [ ] **Step 2: Write the failing test.** Groups per theme: `text`, `text-2`, `text-3` on each of `bg`, `bg-raised`, `surface` (4.5); `text-2`/`text-3` on `surface-2`/`surface-3` only where Step 1 found a use; `danger` on the surfaces carrying error text (4.5); `onAccent` on `accent` (4.5); the solid danger button label on `danger` (4.5, rest, hover 1.12 and pressed 0.94 composited); `axisInk`/`diagInk`/`eighthInk` on their `-fill` (4.5); `cellInk` on `cellFill` (4.5); highlight `+` and `×` marks (3, same values as `square_highlight_contrast_test.dart`); zodiac, body and aspect colours on `bg` (3). Each `expect` carries `reason: '<theme> <fg> on <bg> (<usedBy>)'`.
- [ ] **Step 3: Run it and confirm it fails** for exactly the dark solid-danger label and whichever light `danger` pairs Step 1 found used. Run: `flutter test test/theme/wcag_text_contrast_test.dart` in `packages/shared_ui`. Expected: FAIL naming those pairs only; any other failure is a finding to triage, not to hide.
- [ ] **Step 4: Commit** `test(ZOD-NFR-009): add the WCAG AA text-contrast audit`.

### Task 2: Fix the failing pairs

**Files:**
- Modify: `packages/shared_ui/lib/src/theme/tokens/zodiann_states.dart` (`onDangerSolid`), `packages/shared_ui/lib/src/widgets/zodiann_button_colors.dart:80-82`, and, if Step 1 found light `danger` used as text, `packages/shared_ui/lib/src/theme/tokens/porcelain_tokens.dart`.
- Modify: `packages/shared_ui/test/widgets/button_colors_test.dart:41,103-` (the pinned D2 shortfall becomes a pass), `packages/shared_ui/test/theme/master_values_test.dart` (only if a token value changes).
- Modify: `design-reference/zodiann/MASTER.md` §2.1 and §10 to match any change.

**Interfaces:**
- Produces: `Color onDangerSolid(Brightness b)` replacing the constant (dark `onAccent` value, light `0xFFFFFFFF`), used by `zodiannButtonColors` for `dangerSolid`.

- [ ] **Step 1: Fix the dark solid-danger label** (D1) to the signature above; update `button_colors_test.dart` so both themes assert at least 4.5.
- [ ] **Step 2: Light `danger` text.** Measure the surfaces that really carry error text (field error under an input, wheel out-of-range label). If `bg` or `bg-raised` carry it, darken the light `danger` token to the lightest value that gives 4.5 on the worst used surface and check white-on-`danger` and the border/halo still read; then update `master_values_test.dart` and MASTER §2.1 (`danger` light value). If only `surface` (4.53) carries it, change nothing. State the chosen value and the measurement in the test reason. A token-value change is surfaced to the owner before it is committed.
- [ ] **Step 3: Run** `flutter test test/theme test/widgets` in `packages/shared_ui`; expect all pass including the new audit.
- [ ] **Step 4: Commit** `fix(ZOD-NFR-009): meet AA for the used text pairs`.

### Task 3: Regression sweep and records

**Files:** `docs/PROGRESS.md`, `docs/development/TASKS.md`, the task file Status, `docs/plans` review record.

- [ ] **Step 1:** If any token value changed, run `flutter test` in `packages/shared_ui`, `packages/feature_wheel` and `packages/feature_square`, one package at a time; `flutter analyze` and `dart format --set-exit-if-changed` on changed files. Expected: exit 0, counts recorded.
- [ ] **Step 2:** Record the audit result (pairs checked, exceptions: none expected), decisions D1 to D3, and verification with the commit it covers in PROGRESS; set the task and TASKS.md to Done only after verification.
- [ ] **Step 3:** Commit `docs(ZOD-NFR-009): record the NFR-X5 audit`.

## Risks

- Darkening light `danger` ripples to Mars, `hard` aspect and fidelity tests that pin `#DC3545`; Task 2 Step 2 avoids the change unless a used pair needs it.
- No device check is planned: pure colour maths on the host. A visual check on the owner's phone is offered only if a token value changes.
