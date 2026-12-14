# ZOD-NAV-004: Drawer and Top-Bar Accessibility Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** TalkBack announces the hamburger's state, focus lands on the active drawer item on open, and focus returns to the hamburger on every close.

**Architecture:** `shared_ui` gains the semantics inputs on the hamburger and the focus-on-open behaviour inside the drawer. `AppShell` owns the drawer-open state and the hamburger's `FocusNode`, and restores focus when the drawer route has finished closing. No new packages.

**Tech Stack:** Flutter 3.50.0 (FVM), `material_ui`, `go_router`, `flutter_test`.

**Spec:** `docs/development/navigation/ZOD-NAV-004-implement-drawer-top-bar-accessibility-behavior.md`; `assets/zodiann-specification.md` NAV-6, NFR-X2, NFR-X3.

## Global Constraints

- Branch `task/ZOD-NAV-004-drawer-accessibility`. Never commit to `main`.
- Sequential, in this session. No subagent implementation: the tasks share interfaces.
- `shared_ui` receives finished strings and never imports `AppRoute`.
- Visuals do not change. The one permitted exception is the focus ring on a control this task focuses (D4).
- Tests run one package at a time with the pinned SDK by path: `/c/Users/user/fvm/versions/3.50.0/bin/flutter`. Below, `flutter` means that binary, run in the package named by the task.

## Decisions

- **D1, spoken state.** Flutter 3.50.0's Android bridge (`AccessibilityBridge.java`) reads the expanded flag only to send a change event on API 36; it sets nothing on the node, so `Semantics(expanded:)` alone is silent in TalkBack. The hamburger therefore also gets a semantics `value`: new strings `menuCollapsed` ("collapsed" / "מכווץ") and `menuExpanded` ("expanded" / "מורחב"). They are not in `kit.js`: a documented exception to the copy rule, as `squareCellNotSelected` is.
- **D2:** `expanded` is set as well, for semantic correctness. Neither Android nor iOS speaks it in 3.50.0, so D1's value is the spoken state on both.
- **D3:** while the drawer is open the hamburger is behind the modal scrim and not in the semantics tree, so "expanded" cannot be heard there. The state is still tracked and tested. Criterion 1 counts as met when TalkBack is heard to say "collapsed" on the closed hamburger; the task Notes say why "expanded" cannot be heard.
- **D4:** focus is requested on touch too. Flutter shows the ring only in the traditional highlight mode (keyboard or mouse), so a mouse user sees a ring on the active item on open and on the hamburger on close. This is the one exception to the keyboard-only ring.
- **D5:** input focus alone is not relied on for TalkBack. The app also sends `FocusSemanticEvent` once the open or close transition has finished. Only a device can prove TalkBack follows it (Task 6). Android also reports the input-focus change from autofocus at the start of the slide; the timing test covers only the explicit event.
- **D6:** the drawer route is named by its wordmark (`namesRoute`, no new copy), following the dialog convention.

## Review Focus

1. The hamburger is activated while the drawer is still closing: the old close must not pull focus out of the new drawer or mark it collapsed (Task 5).
2. An item tap changes the screen: focus still returns to the hamburger, not into the new screen (Task 5).
3. Reduced motion (zero-length transitions): the active item still gets focus (Task 4).
4. Phone landscape with the active item below the fold (Settings): it is scrolled into view (Task 4).
5. Two quick activations: one drawer, and one focus return when it closes (Task 5).
6. A warm link pops the drawer mid-swipe: the drawer leaves without a jump and the screen below stays (Task 3).

---

### Task 1: Menu state copy

**Files:**
- Modify: `packages/shared_ui/lib/l10n/app_en.arb`, `app_he.arb`, generated `zodiann_localizations*.dart`
- Create: `packages/shared_ui/test/l10n/menu_state_copy_test.dart`

**Interfaces:** Produces `ZodiannLocalizations.menuCollapsed`, `.menuExpanded` (getters).

- [ ] **Step 1: Failing test**, in the shape of `test/l10n/square_cell_not_selected_copy_test.dart`: `test('menu state')` expects `lookupZodiannLocalizations(Locale('en'))` to give `'collapsed'` and `'expanded'`, and `Locale('he')` to give `'מכווץ'` and `'מורחב'`.
- [ ] **Step 2:** `flutter test test/l10n/menu_state_copy_test.dart` fails (getters undefined).
- [ ] **Step 3:** add both keys to both ARB files after `openMenu`. `app_en.arb` descriptions: "Spoken state of the top bar's hamburger (NAV-6); not kit.js copy (ZOD-NAV-004)." Run `flutter gen-l10n` in `packages/shared_ui`.
- [ ] **Step 4:** `flutter test test/l10n` passes.
- [ ] **Step 5:** commit `feat(ZOD-NAV-004): add the hamburger state copy`.

### Task 2: Hamburger semantics and focus node

**Files:**
- Modify: `packages/shared_ui/lib/src/widgets/zodiann_pressable.dart`, `zodiann_icon_button.dart`, `zodiann_top_bar.dart`
- Test: `packages/shared_ui/test/widgets/top_bar_test.dart`

**Interfaces:** Produces
- `ZodiannPressable({bool? expanded, String? semanticValue, ...})`, passed to its `Semantics(expanded:, value:)`.
- `ZodiannIconButton({bool? expanded, String? semanticValue, ...})`, forwarded.
- `ZodiannTopBar({bool? menuExpanded, String? menuStateLabel, FocusNode? menuFocusNode, ...})`, forwarded to the hamburger's `expanded`, `semanticValue`, `focusNode`.

All default to null: every other control's node is unchanged.

- [ ] **Step 1: Failing tests** in `top_bar_test.dart`, using its existing pump helper extended with the three parameters:
  - `'the hamburger exposes its collapsed state'`: with `menuExpanded: false, menuStateLabel: 'collapsed'`, the node labelled `'Open menu'` matches `isSemantics(label: 'Open menu', value: 'collapsed', hasExpandedState: true, isExpanded: false, isButton: true)`.
  - `'without a state the hamburger carries none'`: the node does not match `isSemantics(hasExpandedState: true)` and its value is empty.
  - `'menuFocusNode focuses the hamburger'`: `node.requestFocus()`, pump, `node.hasPrimaryFocus` is true.
- [ ] **Step 2:** `flutter test test/widgets/top_bar_test.dart` fails (parameters undefined).
- [ ] **Step 3:** add the parameters.
- [ ] **Step 4:** `flutter test test/widgets` passes (`ZodiannPressable` underlies every control).
- [ ] **Step 5:** commit `feat(ZOD-NAV-004): give the hamburger an expanded state and a focus node`.

### Task 3: Drawer route: name, focus loop, completion

**Files:**
- Modify: `packages/shared_ui/lib/src/widgets/zodiann_drawer_route.dart`, `zodiann_drawer.dart` (wordmark only)
- Test: `packages/shared_ui/test/widgets/drawer_route_test.dart`

**Interfaces:**
- A drawer popped by something else while it is being swiped (a warm link) must not act on the swipe again. `Navigator.pop` cancels the active pointers, so `_dragEnd` runs at once, on a route that is already leaving. Today a panel more than half open is animated back open and stays stuck on screen over an inactive route; at half or less, or under reduced motion, the screen below is popped as well. So when `!isActive`, `_dragUpdate` returns, and `_dragEnd` calls `_releaseNavigatorGesture()` and returns without touching the controller and **without** calling `_endGesture()`: `_gestureActive` stays true, so the progress stays linear and the panel does not jump while the pop's own reverse closes it. `dispose` also calls `_releaseNavigatorGesture()` (defensive; no test distinguishes it).
- `Future<void> showZodiannDrawer(...)` now completes when the drawer has **finished closing** (`route.completed`), not when the pop starts. A call ignored because a drawer is open returns that drawer's future. Update its doc comment.
- `_ZodiannDrawerRoute` passes `traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop` to `super`.
- The wordmark `Text` is wrapped in `Semantics(namesRoute: true, ...)`.

- [ ] **Step 1: Failing tests**, new group `'accessibility'`:
  - `'the future completes only after the close animation'`: call `showZodiannDrawer` directly from a captured context, set a flag in `.then`; pop; `pump(Duration(milliseconds: 90))`, flag false; `pumpAndSettle()`, flag true.
  - `'a call while open completes with the same close'`: two calls, both flags false while open, both true after one close.
  - `'the drawer names its route'`: the node labelled `'Zodiann'` matches `isSemantics(namesRoute: true)`.
  - `'Tab stays inside the drawer'`: with `nested: true` pumped, open, send Tab 8 times; after each, the primary focus's context has a `ZodiannDrawer` ancestor.
  - `'Escape closes it'`: `sendKeyEvent(LogicalKeyboardKey.escape)`, settle, no `ZodiannDrawer`.
  - `'a pop during a swipe closes only the drawer ($case)'`, with `nested: false`, for three cases: one move of 40 px (panel 7/8 open); 40 px then 200 px (panel 1/4 open); one move of 40 px with `reduce: true`. Open and settle; start a drag on the panel at (300, 450) and move toward the start edge, pumping after each move; record `_fraction`; `_root(tester).pop()`; `pump()`; without reduced motion, `_fraction` is `closeTo` the recorded value (0.01: no jump); release; settle. No `ZodiannDrawer`, `find.text('Body button')` finds one widget, `_root(tester).userGestureInProgress` is false, and no exception.
- [ ] **Step 2:** `flutter test test/widgets/drawer_route_test.dart`; the two future tests, the route-name test and the three pop-during-swipe cases fail (7/8 open: the drawer is still found; 1/4 open: the fraction assertion, and behind it the screen below is popped; reduced motion: `Body button` is not found). Tab and Escape pass already: they pin current behaviour, and no test distinguishes `closedLoop`, which is kept for consistency with the dialog route. If a pop-during-swipe case passes before the change, the bug is not reproduced: stop and report.
- [ ] **Step 3:** implement.
- [ ] **Step 4:** `flutter test test/widgets/drawer_route_test.dart test/widgets/drawer_test.dart test/widgets/drawer_reference_test.dart` passes.
- [ ] **Step 5:** commit `fix(ZOD-NAV-004): name the drawer route, report when it has closed and ignore a swipe on a popped drawer`.

### Task 4: Focus lands on the active item

**Files:**
- Modify: `packages/shared_ui/lib/src/widgets/zodiann_drawer.dart`, `packages/shared_ui/test/widgets/drawer_test.dart`
- Test: `packages/shared_ui/test/widgets/drawer_route_test.dart`

**Interfaces:** `_DrawerItem` becomes stateful and records `item.selected` once, at `initState` (a later selection change while open moves nothing). The recorded flag chooses only the focus target; the visual and semantic `selected` still follow `item.selected` live (ZOD-NAV-003). That item:
1. passes `autofocus: true` to its `ZodiannPressable`;
2. once `ModalRoute.of(context)?.animation` is completed (immediately if it already is, otherwise from a status listener, removed on dispose), in a post-frame callback (call `ensureVisualUpdate()`), runs `Scrollable.ensureVisible(context, alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd)` and `context.findRenderObject()?.sendSemanticsEvent(const FocusSemanticEvent())`, **once** per drawer (a swipe that settles open again sends nothing).

- [ ] **Step 1: Test helpers** in `drawer_route_test.dart` (it also needs `import 'package:shared_ui/src/widgets/zodiann_pressable.dart';`, which the barrel does not export; so does Task 5's test):

```dart
/// The semantics node ids the app asked the screen reader to focus.
List<int> _recordFocusEvents(WidgetTester tester) {
  final ids = <int>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockDecodedMessageHandler<Object?>(
    SystemChannels.accessibility,
    (message) async {
      final map = message! as Map<Object?, Object?>;
      if (map['type'] == 'focus') ids.add(map['nodeId']! as int);
      return null;
    },
  );
  addTearDown(
    () => messenger.setMockDecodedMessageHandler<Object?>(
      SystemChannels.accessibility,
      null,
    ),
  );
  return ids;
}

/// Whether the primary focus is inside [finder]'s element.
bool _focusIsIn(WidgetTester tester, Finder finder) {
  final focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null) return false;
  final target = tester.element(finder);
  var found = identical(focused, target);
  focused.visitAncestorElements((ancestor) {
    found = found || identical(ancestor, target);
    return !found;
  });
  return found;
}
```

- [ ] **Step 2: Failing tests** (`_show`/`_groups` gain an item count and a selected index, `_pump` a surface size; the item finder is `find.ancestor(of: <name text in the drawer>, matching: find.byType(ZodiannPressable))`):
  - `'opening focuses the active item'`: after settle, `_focusIsIn(tester, activeItem)`; the recorded ids equal `[tester.getSemantics(find.bySemanticsLabel('Zodiac wheel')).id]`.
  - `'no focus event before the panel has arrived'`: after `_open` and `pump(Duration(milliseconds: 100))`, ids are empty.
  - `'reduced motion focuses it too'`: `reduce: true`, same expectations as the first test.
  - `'a swipe that settles open sends no second event'`: open, drag 40 px toward start, release slowly, settle; ids length 1.
  - `'an active item below the fold is scrolled into view'`: surface 800 × 360, five items with the fourth selected; after settle its rect is inside the list's `SingleChildScrollView` rect.
- [ ] **Step 3:** `flutter test test/widgets/drawer_route_test.dart` fails on the new tests, except `'no focus event before the panel has arrived'`, which passes until the event exists.
- [ ] **Step 4:** implement. Autofocus moves the starting point of the keyboard test in `drawer_test.dart` ("items have a 44 px target and activate from the keyboard"): pump it with `onClose` counting into `closed`; Enter gives `taps == [0]` (the active item holds focus); then Shift+Tab, Enter gives `closed == 1`. Keep the 44 px assertion.
- [ ] **Step 5:** `flutter test test/widgets` passes. The pixel reference tests must pass unchanged; if a focus ring appears in one, stop and report.
- [ ] **Step 6:** commit `feat(ZOD-NAV-004): focus the active drawer item on open`.

### Task 5: The shell tracks the drawer and restores focus

**Files:**
- Modify: `apps/astro_mobile/lib/src/navigation/app_shell.dart`
- Create: `apps/astro_mobile/test/navigation/drawer_focus_test.dart` (pump helpers as in `drawer_shell_test.dart`; `_recordFocusEvents` and `_focusIsIn` as in Task 4)

**Interfaces:** `AppShell` becomes a `StatefulWidget` (same constructor). It owns `final FocusNode _menuFocus`, `bool _drawerOpen`, `int _opening`; passes `menuExpanded: _drawerOpen`, `menuStateLabel: _drawerOpen ? l.menuExpanded : l.menuCollapsed`, `menuFocusNode: _menuFocus`.

```dart
Future<void> _openDrawer() async {
  final router = GoRouter.of(context);
  final closed = showZodiannDrawer(
    context,
    builder: (_) => _DrawerPanel(router: router),
  );
  // Only the latest call acts on the close: a drawer replaced while it was
  // closing must not take focus from the new one.
  final opening = ++_opening;
  setState(() => _drawerOpen = true);
  await closed;
  if (!mounted || opening != _opening) return;
  setState(() => _drawerOpen = false);
  _menuFocus.requestFocus();
  await WidgetsBinding.instance.endOfFrame;
  if (!mounted || opening != _opening) return;
  _menuFocus.context?.findRenderObject()?.sendSemanticsEvent(
    const FocusSemanticEvent(),
  );
}
```

- [ ] **Step 1: Failing tests.** "Focus returned" means all of: `_focusIsIn(tester, hamburger)`, the last recorded id is the hamburger's node id, and that node has value `'collapsed'`.
  - `'the hamburger reads collapsed ($lang)'` for en and he.
  - `'focus returns after $name'` for: close button, backdrop tap, `handlePopRoute()` (Android back), a swipe toward the start edge, Escape, tapping the active item.
  - `'focus returns after navigating from an item'`: tap Settings; location is `/settings`; focus returned.
  - `'focus returns after a warm link closes the drawer'`: as `drawer_navigation_test.dart` sends one.
  - `'a keyboard round trip'`: Tab (at most 10) until the hamburger holds focus, Enter; the active item holds focus; Escape; the hamburger holds focus. Pump with `appRouterProvider` overridden by `buildAppRouter(screenBuilder: (_) => Center(child: ZodiannButton(label: 'Screen control', variant: ZodiannButtonVariant.secondary, onPressed: () {})))`, not `stubRouter`: a blank stub has nothing focusable, so Tab never reaches the top bar.
  - `'reopening during the close keeps focus in the new drawer'`: open; close; `pump(50 ms)`; call the hamburger's `onPressed`; settle; the focus is inside the drawer and the last recorded id is the active item's; close; focus returned.
  - `'two quick activations restore focus once'`: call `onPressed` twice, settle, close; exactly one recorded id equals the hamburger's.
- [ ] **Step 2:** `flutter test test/navigation/drawer_focus_test.dart` fails.
- [ ] **Step 3:** implement.
- [ ] **Step 4:** `flutter test` in `apps/astro_mobile` passes.
- [ ] **Step 5:** commit `feat(ZOD-NAV-004): restore focus to the hamburger when the drawer closes`.

### Task 6: Verification, device check, review, records

- [ ] **Step 1:** from the repository root: `/c/Users/user/fvm/versions/3.50.0/bin/dart run melos run lint` (exit 0); `/c/Users/user/fvm/versions/3.50.0/bin/dart test test/architecture`; `flutter test` in `packages/shared_ui`, then `apps/astro_mobile`, one at a time.
- [ ] **Step 2: Android phone, TalkBack on.** Build in `apps/astro_mobile`: `flutter build apk --debug -PzodiannDeviceTest=true`; `adb -s <device id> install -r build/app/outputs/flutter-apk/app-debug.apk` (package `com.zodiann.app.devicetest`). Ask before installing over anything. In Hebrew and English:
  1. The hamburger is read with "collapsed".
  2. Double-tap: TalkBack focus is on the active item and it is read as selected.
  3. Swiping through stays inside the drawer.
  4. Close by the close button, the scrim, system back and an item (same and other screen): focus is on the hamburger each time.
  5. With a hardware keyboard, if one is available, from the Wheel or Square screen: Tab, Enter, Escape round trip. Otherwise record as not tried.
  6. With Android's "Remove animations" on, repeat items 2 and 4 once.

  Results the session cannot observe are recorded as the user's report. If TalkBack does not follow the focus event, stop and report; do not tick criteria 2 or 3.
- [ ] **Step 3:** one independent review of the whole branch (`requesting-code-review`); resolve Critical and Important findings test-first.
- [ ] **Step 4:** records: the task file (criteria and notes, including D1 and D3), `TASKS.md`, `PROGRESS.md` (new Drawer conventions: `showZodiannDrawer` completes after the close; the shell restores focus). Tick ZOD-NAV-002 criterion 4, and record it in that task file, only if item 2 above was heard. Record in PROGRESS: on the placeholder screens (Saved, Settings, About) Tab is expected not to reach the top bar (seen with stubs in tests, not tried on a device); re-check when those screens are built (ZOD-NFR-006). Mark the deferred `_ZodiannDrawerRoute._dragEnd` item in PROGRESS as fixed by ZOD-NAV-004, with the behaviour as described in Task 3. Then commit, push and open the PR (skill Section 8).

## Out of scope

The VoiceOver checks (ZOD-IOS-011); responsive drawer behaviour (ZOD-NAV-005); the full TalkBack audit (ZOD-NFR-006).

## Plan review

### Round 1: needs user decision

| ID | Severity | Done |
|---|---|---|
| C1 keyboard test in `drawer_test.dart` breaks under autofocus | Critical | Applied (Task 4) |
| C2 keyboard round trip cannot reach the top bar on a stub | Critical | Applied (Task 5); placeholder-screen gap recorded in Task 6 |
| I1 device check misses reduced motion and where to try the keyboard | Important | Applied (Task 6) |
| M1 to M8 | Minor | Applied |
| M9 wording of D1 | Minor | Applied |
| U1 new copy | Decision | Two strings added (D1) |
| U2 "expanded" cannot be heard | Decision | "Collapsed" heard meets criterion 1 (D3) |
| U3 focus ring for mouse users | Decision | Mouse users see the ring (D4) |
| U4 pop during a swipe | Decision | Fixed in Task 3 |

### Round 2: approve after corrections

| ID | Severity | Done |
|---|---|---|
| I1 ending the gesture during the pop makes the panel jump | Important | Applied (Task 3) |
| I2 the swipe test covered one failure branch and could not see the jump | Important | Applied (Task 3, three cases) |
| M1 to M3 | Minor | Applied |

Open items: none.
