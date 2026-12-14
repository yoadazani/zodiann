# ZOD-NAV-005 Responsive Drawer Behaviour Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Prove, inside the running app shell, that the drawer is `min(320, 86 %)` wide at every breakpoint and is never docked (NAV-7).

**Architecture:** Verification only. ZOD-NAV-002 already built the behaviour: `ZodiannDrawer.widthFor` sizes the panel and `showZodiannDrawer` shows it as an overlay route. This task widens the existing app-level tests. No production code changes are expected; if a new test fails on unchanged code, stop and report it before changing anything.

**Tech Stack:** Flutter (pinned SDK in `.fvm/flutter_sdk`), `flutter_test`, Riverpod, go_router.

**Spec:** `assets/zodiann-specification.md` NAV-7; `design-reference/zodiann/MASTER.md` §5 "Drawer" and §6; task file `docs/development/navigation/ZOD-NAV-005-implement-responsive-drawer-behavior-across-breakpoints.md`.

## Global Constraints

- Width: `min(320, 86 %)` of the screen width (NAV-2, MASTER §5).
- "The drawer is the same at every size and is never permanent (NAV-7)." The drawer code does **not** become breakpoint-aware. The task's "apply the three breakpoints" means test at them.
- Breakpoints (MASTER §6): phone < 700, tablet 700–1099, desktop ≥ 1100.
- Branch `task/ZOD-NAV-005-responsive-drawer`. Run Flutter and Dart from the pinned SDK by path, never `fvm flutter` (exit codes are swallowed).

## Coverage today

| Behaviour | Where it is tested | Gap |
|---|---|---|
| Width formula | `packages/shared_ui/test/widgets/drawer_test.dart`, bare `MaterialApp`, 1440/390/372.1/372.09/360/320 | Not inside the app shell; nothing at 699, 700, 1099, 1100 |
| Never docked | `apps/astro_mobile/test/navigation/drawer_shell_test.dart`, 390/700/1099/1100/1440 | English only; no width assertion; no hamburger assertion; no width below 372 |
| Width change while open | none | Rotation or window resize is untested |

Design captures: there is no drawer capture under `design-reference/zodiann/responsive/tablet/`. As the task file allows, tablet behaviour is inferred from the desktop and mobile captures (same panel at every size).

## Review Focus

1. The screen is resized or rotated while the drawer is open: the panel takes the new width, stays one overlay and does not overflow (Task 1).
2. A swipe after such a resize: the panel still follows the finger 1:1, so no stale width divides the drag (Task 1).
3. Hebrew at every width: the panel is on the right with the same width (Task 1).
4. A very narrow screen (320): 86 % applies and the scrim strip beside the panel still closes it (Task 1).
5. A wide screen: the hamburger is still there and enabled, so nothing has replaced the drawer (Task 1).

---

### Task 1: App-level breakpoint tests

**Files:**
- Modify: `apps/astro_mobile/test/navigation/drawer_shell_test.dart` (the `never docked (NAV-7)` group, and a new group after it)

**Interfaces:**
- Consumes (all already in the file): `_pumpApp(tester, width:, hebrew:, initialLocation:)` (height 900), `_open`, `_hamburger()`, `_root(tester)`, `ZodiannDrawer`, `ScreenStub`.
- Produces: nothing for other tasks.

The tests use **literal** expected widths, never `ZodiannDrawer.widthFor`, so they do not check the function against itself.

- [ ] **Step 1: Widen the `never docked (NAV-7)` group**

Loop over `hebrew` in `[false, true]` and over:

```dart
const widths = [
  (320.0, 275.2), (360.0, 309.6), (390.0, 320.0), (699.0, 320.0),
  (700.0, 320.0), (1099.0, 320.0), (1100.0, 320.0), (1440.0, 320.0),
];
```

Test name: `'width $width, ${hebrew ? 'he' : 'en'}: an overlay of $expected, never docked'`. Keep every existing assertion, and add:

```dart
// Before opening.
expect(_hamburger().hitTestable(), findsOneWidget);
expect(tester.widget<ZodiannIconButton>(_hamburger()).onPressed, isNotNull);

// After opening.
final panel = tester.getRect(find.byType(ZodiannDrawer));
expect(panel.width, closeTo(expected, 1e-4));
expect(panel.height, 900);
expect(hebrew ? panel.right : panel.left, closeTo(hebrew ? width : 0, 1e-4));
```

The scrim tap moves to the side away from the panel: `Offset(hebrew ? 5 : width - 5, 450)`.

- [ ] **Step 2: Add the resize test**

New group `'resized while open (NAV-7)'`, one test per language. Open at 1440 × 900, then set `tester.view.physicalSize` and `pumpAndSettle` for each of:

```dart
const steps = [
  (Size(1100, 900), 320.0), (Size(1099, 900), 320.0), (Size(700, 900), 320.0),
  (Size(699, 900), 320.0), (Size(360, 900), 309.6), (Size(320, 900), 275.2),
  (Size(844, 390), 320.0), // a rotated phone
  (Size(1440, 900), 320.0),
];
```

At each step assert: `tester.takeException()` is null; exactly one `ZodiannDrawer`; `ModalRoute.of` of the drawer is the same object as before the first resize; the panel's width is the literal above (`closeTo`, `1e-4`), its height is `size.height`, and it touches the start edge; `_root(tester).canPop()` is true. After the last step pop once and assert the drawer is gone and `canPop()` is false.

- [ ] **Step 3: Add the swipe-after-resize test**

Same group, one test per language. Open at 1440, resize to `Size(320, 900)`, settle. Then:

```dart
final dir = hebrew ? 1.0 : -1.0; // toward the start edge
double edge() => hebrew
    ? tester.getRect(find.byType(ZodiannDrawer)).right
    : tester.getRect(find.byType(ZodiannDrawer)).left;
final gesture = await tester.startGesture(
  tester.getCenter(find.byType(ZodiannDrawer)),
);
await gesture.moveBy(Offset(dir * (kTouchSlop + 12), 0));
await tester.pump();
final before = edge();
await gesture.moveBy(Offset(dir * 100, 0));
await tester.pump();
expect(edge() - before, closeTo(dir * 100, 1e-6));
await gesture.cancel();
await tester.pumpAndSettle();
```

`kTouchSlop` comes from `package:flutter/gestures.dart`. A width of 320 used for the drag on a 275.2 panel would move it by 86, not 100.

- [ ] **Step 4: Update the file's header comment** to say the drawer's width and overlay behaviour are checked at every breakpoint, in both languages, and across resizes (ZOD-NAV-005).

- [ ] **Step 5: Run the file**

From `apps/astro_mobile`: `../../.fvm/flutter_sdk/bin/flutter test test/navigation/drawer_shell_test.dart`; record the exit code and the counts. Expected: exit 0, 29 tests pass. These tests describe behaviour that already exists, so no RED run is expected; Step 6 is what shows they can fail.

- [ ] **Step 6: Mutation checks** — apply one mutant, run the file, confirm a non-zero exit with the named failures, restore the file (`git diff --stat` must then list only the test), and only then apply the next.

| # | Mutant | Must fail |
|---|---|---|
| M1 | `zodiann_dimensions.dart`: `drawerWidthFactor` 0.86 → 0.9 | the 320 and 360 width cases |
| M2 | same file: `drawerMaxWidth` 320.0 → 340.0 | the widths from 390 up |
| M3 | `zodiann_drawer_route.dart`, `_swipeable`: `final width = 320.0;` | swipe after resize (both languages) |
| M4 | `app_shell.dart`: at width ≥ 1100 the body is `Row(children: [_DrawerPanel(router: GoRouter.of(context)), Expanded(child: widget.child)])` | the 1100 and 1440 cases |
| M4b | `app_shell.dart`: the M4 `Row` when width ≥ 700 and < 1100, otherwise `widget.child` | the 700 and 1099 cases |
| M5 | `app_shell.dart`: `onMenuPressed: width >= 1100 ? null : _openDrawer` | the 1100 and 1440 cases |
| M6 | `app_shell.dart`, `_openDrawer`: `final openWidth = ZodiannDrawer.widthFor(MediaQuery.sizeOf(context).width);` and `builder: (_) => SizedBox(width: openWidth, child: _DrawerPanel(router: router))` | resize and swipe after resize (both languages) |

If a mutant survives, strengthen the test and rerun that mutant.

- [ ] **Step 7: Format, then commit**

From `apps/astro_mobile`: `../../.fvm/flutter_sdk/bin/dart format test/navigation/drawer_shell_test.dart`; if it changed the file, rerun Step 5. Then, from the root:

```bash
git add apps/astro_mobile/test/navigation/drawer_shell_test.dart
git commit -m "test(ZOD-NAV-005): pin the drawer's width and overlay across breakpoints"
```

### Task 2: Verify, review, device check and records

**Files:**
- Modify: the task file (criteria, a Notes entry), `docs/development/TASKS.md`, `docs/PROGRESS.md`

- [ ] **Step 1: Verify.** Record exit codes and counts for each: in `apps/astro_mobile`, `../../.fvm/flutter_sdk/bin/flutter test`; in `packages/shared_ui`, the two drawer test files (`test/widgets/drawer_test.dart`, `test/widgets/drawer_route_test.dart`); from the root, `.fvm/flutter_sdk/bin/dart run melos run lint`.

- [ ] **Step 2: Independent review** of the whole branch (`superpowers:requesting-code-review`); fix Critical and Important findings.

- [ ] **Step 3: Device check (Android phone, only after the owner approves how the build is installed).** The installed app is not overwritten or removed without that approval. In English and Hebrew: open in portrait (a scrim strip shows beside the panel); rotate to landscape with the drawer open (the panel stays 320 wide, the list scrolls to About); swipe it closed; rotate back. Tablet and desktop widths rest on the host tests only.

- [ ] **Step 4: Records.** Tick both acceptance criteria, naming the tests and the commit, and set the task file's Status to Done. Say in its Notes that no production code changed, that the drawer is deliberately not breakpoint-aware (NAV-7, MASTER §5: the three breakpoints are applied as test widths), that no tablet capture exists, and what the device check covered. Update `TASKS.md` and PROGRESS. Commit, push, open the pull request, record its link.

## Plan review

**Round 1 (2026-12-14): Approve.** No Critical or Important finding, nothing needing an owner decision, so no round 2. The reviewer ran the planned tests on unchanged code in a scratch copy: 29 of 29 passed, and mutants M1 to M5, M4b and M6 failed the cases named. All five Minors applied:

- R1: M4 reuses `_DrawerPanel` instead of an unspecified `ZodiannDrawer(...)`.
- R2: added mutants M4b (docking in the tablet band) and M6 (width captured at open).
- R3: format before the commit.
- R4: task Status and the not-breakpoint-aware reading recorded in the task file.
- R5: expected test count (29).

Open items: none.
