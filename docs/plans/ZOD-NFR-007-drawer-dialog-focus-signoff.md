# ZOD-NFR-007: Drawer Dialog-Equivalent Focus Sign-Off (NFR-X3) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Sign off NFR-X3 ("the navigation drawer opens as a dialog with focus retained, and returns to the hamburger button on close") with one dedicated test file that checks the whole contract in the real app shell, and cross-reference the sign-off from ZOD-NAV-004.

**Architecture:** Verification only. No production code changes are planned. The new test lives in `apps/astro_mobile` because the contract spans `shared_ui` (the drawer route) and `AppShell` (the hamburger). If a check fails, that is a defect in ZOD-NAV-004's work: stop, report it, and fix test-first in a separate commit with the owner's knowledge; do not weaken the check.

**Tech Stack:** Flutter 3.50.0 (FVM), `flutter_test`, `go_router`.

**Spec:** `docs/development/performance-accessibility-reliability/ZOD-NFR-007-verify-drawer-dialog-equivalent-focus-behavior-nfr-x3.md`; `assets/zodiann-specification.md` NFR-X3 (line 626), NFR-X2.

## Global Constraints

- Branch `task/ZOD-NFR-007-drawer-focus-signoff`, from `main` @ `72c08f9`. Never commit to `main`.
- Sequential, in this session. No subagent implementation.
- Tests run one package at a time with the pinned SDK by path: `/c/Users/user/fvm/versions/3.50.0/bin/flutter` (the launcher swallows exit codes). Below, `flutter` means that binary, run in `apps/astro_mobile`.
- No change to acceptance criteria. The device is the owner's physical phone only; nothing installed or removed without approval.

## What already exists (read, not repeated)

ZOD-NAV-004 (Done 2026-12-14, code head `083bccb`, plan `docs/plans/ZOD-NAV-004-drawer-accessibility.md`) already tests: the route is named (`namesRoute`); only the panel is accessible while open (`drawer_route_test.dart`, 'the panel is the only accessible content'); Tab stays inside (`drawer_route_test.dart`, 'Tab stays inside the drawer', in `shared_ui` with a test host, Tab only); focus lands on the active item; focus returns to the hamburger after six close paths and after a warm link (`drawer_focus_test.dart`, desktop size, from the active item). It was also checked on an Android phone with TalkBack.

## Gaps this task closes

1. The focus trap is tested only in `shared_ui` with a stub host, and only with Tab. NFR-X3 is a contract of the real shell: nothing behind the drawer (a real screen control, the top bar) may take focus.
2. Focus return is tested only when focus is still on the active item at close. NFR-X3 says "retained inside" while open, so focus must also return to the hamburger when it had moved to another drawer control first.
3. The shell focus tests run at desktop size only (an open minor from ZOD-NAV-004). The phone-sized shell is the one NFR-X3 matters for.

## Decisions

- **D1:** one new file, `apps/astro_mobile/test/navigation/drawer_dialog_focus_nfr_x3_test.dart`, with a header comment stating it is the NFR-X3 sign-off and naming ZOD-NAV-004 and the existing tests it builds on. Existing tests stay as they are.
- **D2:** every check runs at two sizes: desktop 1440 × 900 and phone 390 × 844 (`devicePixelRatio` 1).
- **D3:** the screen behind the drawer is a real one with a focusable control (`ZodiannButton` labelled `'Screen control'`, through `buildAppRouter(screenBuilder:)` as in `drawer_focus_test.dart`), not the blank stub, so a leak would be seen.
- **D4:** no new device run is planned. NAV-004's phone check (TalkBack: collapsed, lands on the active item, returns to the hamburger) is cited as the device evidence. The one thing it did not cover, focus return after moving within the drawer, is host-tested here; the owner may ask for a phone check of it (open item for the owner, not a gate).

---

### Task 1: The NFR-X3 test file

**Files:**
- Create: `apps/astro_mobile/test/navigation/drawer_dialog_focus_nfr_x3_test.dart`

Helpers (`_pumpApp`, `_focusIsIn`, `_recordFocusEvents`, `_hamburger()`, `_itemNamed()`) are copied from `drawer_focus_test.dart`, which keeps them private. Do not edit that file. The copied `_pumpApp` takes a `Size` instead of the fixed 1440 × 900, and its router override is the `appRouterProvider.overrideWith` block of that file's 'a keyboard round trip' test, keeping `ref.onDispose(router.dispose)`. The screen control's `onPressed` increments a counter. `ensureSemantics` and `_recordFocusEvents` (which registers its own teardown) are set up before pumping.

For each size in `{desktop, phone}` (the size loop carries the size and the backdrop tap point), a group with:

- [ ] `'opens as a dialog'`: open the drawer by tapping the hamburger. With `ensureSemantics`: the node labelled `'Zodiann'` is `isSemantics(namesRoute: true)`; the semantic labels contain `'Close menu'` and `'Zodiac wheel'` and do **not** contain `'Open menu'` or `'Screen control'`; no tap is made at the screen control's position: on desktop it is on the scrim (it would close the drawer) and on the phone it is under the drawer panel.
- [ ] `'focus enters on open'`: after settle, `_focusIsIn(tester, _itemNamed('Zodiac wheel'))`, and the last recorded screen-reader focus id is that item's node id.
- [ ] `'focus is retained inside while open'`: 12 × Tab, then 12 × Shift+Tab (`sendKeyDownEvent(shift)` / `sendKeyUpEvent(shift)` around Tab); after every key the primary focus is inside the `ZodiannDrawer` and never in the screen control or the hamburger. No Enter or Space is sent in this loop (on a drawer control it would navigate or close). The screen control's pressed counter must stay 0 and the drawer must still be found after both loops.
- [ ] `'focus returns to the hamburger after moving inside the drawer ($closer)'` for closers `Escape`, the close button, Android back (`handlePopRoute`), a backdrop tap at `Offset(ZodiannDrawer.widthFor(width) + 20, 450)` (340 on the phone; outside the panel on desktop too): open, Tab twice (then assert `_focusIsIn(tester, _itemNamed('Zodiac wheel'))` is false and the focus is inside the `ZodiannDrawer`, so the test cannot pass vacuously), close, settle; `_focusIsIn(tester, _hamburger())`, the last recorded id is the hamburger's node id, and its value is `'collapsed'`.
- [ ] `'focus moves on from the hamburger after a round trip'` (its added value over the existing 'a keyboard round trip' is the last step): Tab until the hamburger holds focus, Enter, Escape; the hamburger holds focus; one more Tab puts focus in the screen control (`_focusIsIn(tester, find.text('Screen control'))`; the initial route is the wheel, which has no focusable top-bar action). The 12-key loops rely on the drawer holding a close button plus the route items, so 12 keys cover a full loop; if the item count shrinks, the loop count must still exceed the number of focusables.

- [ ] **Step 1:** write the tests. They are verification of behaviour that is already built, so the Red step is replaced by a **mutation check**: with a scratch edit to `zodiann_drawer_route.dart` (remove `traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop`) the retained-focus test must fail; with a scratch edit to `app_shell.dart` (drop `_menuFocus.requestFocus()`) the return tests must fail. Add a third mutation: `traversalEdgeBehavior: TraversalEdgeBehavior.parentScope`, which the Tab and Shift+Tab loop must also catch. If a mutation does not fail the named test, that test does not guard the line: strengthen it before committing. Record each mutation, the failing test and its message in the NFR-007 Notes. Revert every edit (`git checkout -- <file>`; they are uncommitted scratch edits of this task) and confirm `git status` shows only the new test file.
- [ ] **Step 2:** `flutter test test/navigation/drawer_dialog_focus_nfr_x3_test.dart` passes on the unmodified code.
- [ ] **Step 3:** commit `test(ZOD-NFR-007): sign off the drawer dialog focus behaviour (NFR-X3)`.

If a check fails on unmodified code: stop and report. Fix test-first in a `fix(ZOD-NAV-004)` commit only after the owner is told.

### Task 2: Verify

- [ ] From the repository root, `/c/Users/user/fvm/versions/3.50.0/bin/dart run melos run lint`: exit 0.
- [ ] `flutter test` in `apps/astro_mobile` (the last recorded count was 427; it must grow by the new tests, with no failure), then `flutter test test/widgets/drawer_route_test.dart` in `packages/shared_ui`. One package at a time. Record exit codes, counts and the head commit.
- [ ] `/c/Users/user/fvm/versions/3.50.0/bin/dart test test/architecture` from the repository root, as NAV-004 recorded it (347 at the last record; record the current count).

### Task 3: One independent review

- [ ] `requesting-code-review` over the whole branch by a fresh reviewer. Resolve Critical and Important findings.

### Task 4: Documentation (after verification)

**Files:** `docs/development/performance-accessibility-reliability/ZOD-NFR-007-*.md`, `docs/development/navigation/ZOD-NAV-004-*.md`, `docs/development/TASKS.md`, `docs/PROGRESS.md`.

- [ ] NFR-007 task file: tick the criterion; Status Done; Notes name the test file, the commands and results, the head commit, and the device evidence cited from NAV-004 with its stated limits, and that focus return after moving within the drawer is host-tested only.
- [ ] NAV-004 task file Notes: one line, "NFR-X3 signed off by ZOD-NFR-007" with the test file path; and strike only the "shell focus tests run at desktop size only" clause of the deferred-minors bullet, leaving the opening-guard clause open.
- [ ] `TASKS.md` status Done; `PROGRESS.md`: Completed Tasks row, Current Task, Next Recommended Task (ZOD-NFR-014, ZOD-NFR-009), Verification entry, Git State, plan path. No approval history in the docs.
- [ ] Commit `docs(ZOD-NFR-007): record the NFR-X3 sign-off`; push; open a PR into `main`; add the PR link in a small follow-up commit.

## Risks

- A check may expose a real focus leak (for example Shift+Tab out of the drawer on the phone layout). That is the point of the task; it is reported, not hidden.
- Shift+Tab simulation in `flutter_test` needs the key-down and key-up events around Tab; if it is unreliable the test uses `FocusManager.instance.primaryFocus!.previousFocus()` and says so in a comment.

## Plan review

**Round 1: approve after corrections.** No decisions for the owner.

- C1 (Critical), the planned tap at the screen control's position closes the drawer on desktop and lands inside the drawer on the phone: applied (no tap; a pressed counter and focus assertions instead).
- I1 (Important), backdrop tap coordinates per size: applied. I2, the focus-moved precondition asserted: applied. I3, mutation outcomes recorded and a third mutation added: applied. I4, SDK paths and expected counts: applied.
- M1 to M5 (Minor), round-trip test renamed and made specific, helper and setup details, scoped strike in NAV-004 Notes, device-evidence wording: applied. M6, this record: done.

**Round 2: approve.** All round 1 findings resolved; no Critical or Important findings. M1 (state the focusables the 12-key loops rely on), M2 (the initial route is the wheel) and M3 (spell `TraversalEdgeBehavior.closedLoop` consistently): applied.
