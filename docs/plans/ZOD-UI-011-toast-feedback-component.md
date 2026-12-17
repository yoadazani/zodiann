# ZOD-UI-011: Toast / Feedback Component (EX-6, NFR-P3) Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Give the app one toast system for the five states of the design's Feedback section (export preparing, saved with Share, canceled, error with a remedy, and long-computation progress with Stop), shown bottom-centre on every screen, where several independent operations can each own a toast without overwriting or hiding one another.

**Architecture:** `shared_ui` gets three small parts and no new dependency: `ZodiannToast` (the drawn toast, presentational), `ZodiannToastController` with per-operation handles (plain `ChangeNotifier`, so it works in a package that has no Riverpod), and `ZodiannToastHost` (a layer that draws the controller's toasts bottom-centre above its child and never changes the child's layout). `apps/astro_mobile` adds one provider that owns the controller and one `ToastLayer` widget that `AppShell` wraps its body in, the pattern `StorageFailureBanner` already uses. Callers (ZOD-XLS-010, ZOD-NFR-001) supply pre-localized strings and callbacks; this task adds no strings.

**Tech Stack:** Flutter 3.50.0 (pinned SDK, called by path), `material_ui`, Riverpod (app only), `flutter_test`.

**Spec:** `docs/development/shared-ui-design-system/ZOD-UI-011-implement-the-toast-feedback-component-export-status-progress-with.md`; `assets/zodiann-specification.md` EX-6 (line 212), EX-7 (213), NFR-P3 (611); `design-reference/zodiann/MASTER.md` §10 "Feedback" (315 to 319), §4 elevation (116 to 119), §12 motion; `design-reference/zodiann/_source/kit.css` lines 289 to 295 (`.toast`, `.progress`) and `components.html` lines 178 to 182; `design-reference/zodiann/components/components_{dark,light}.png` "Feedback".

## Global Constraints

- Branch `task/ZOD-UI-011-toast-feedback-component`, from `main` @ `2b030cc`. Never commit to `main`. **No push, no PR and no merge without the owner's explicit approval** (this overrides the pre-authorized push in the workflow for this task).
- Sequential, in this session: the tasks share one set of files and each builds on the last. No subagent implementation.
- Tests run one package at a time with the pinned SDK called by path (`<pinned SDK 3.50.0>/bin/flutter`; the `fvm` launcher can swallow exit codes), in `packages/shared_ui` and `apps/astro_mobile`; architecture tests with `<pinned SDK>/bin/dart test test/architecture` from the repo root, never `flutter test`. After an interrupted run, rerun only what is left. A root `pub get` deletes the tracked generated l10n files: restore with `git checkout -- packages/shared_ui/lib/l10n`.
- Public repo: no device ids or local SDK paths in anything committed.
- Dimensions come from `ZodiannSpace` / `ZodiannRadius` / `ZodiannSize` (new values go in `tokens/zodiann_dimensions.dart`), colours from `ZodiannSurfaces`, text from `ZodiannTextStyles` (`no_magic_dimensions`, `no_color_literals`, `no_text_literals` guard this). No string literal in `Text` in `lib/`.
- No entrance or exit animation (MASTER §12). Hover, pressed and focus come from `ZodiannPressable`.
- Acceptance criteria are not edited; the split of criterion 2 is recorded in Notes (Task 6).
- Device runs: the owner's physical phone only, side-by-side test build only (`-PzodiannDeviceTest=true`, `--debug`), never over the installed app, and only with the owner's approval.

## What exists today (verified)

- `ZodiannBanner` (ZOD-UI-012) is the pattern: caller-supplied localized `message`, icon plus words, one semantics node. `StorageFailureBanner` (apps/astro_mobile) wraps the shell body.
- `ZodiannElevation` (theme extension) has `floating` and `floatingOutline`; its doc says to paint the outline outside the box as `BoxShadow(color: side.color, spreadRadius: side.width)` after `floating`.
- `ZodiannPressable` gives hover, press, focus ring, a 44 × 44 hit slot, `semanticLabel` and `semanticHint`.
- `ZodiannSurfaces` has `surface3`, `line`, `accent`, `accentStrong`, `ok`, `danger`, `text`, `text3`. `ZodiannTextStyles.small` is the 13 px `fs-sm` role.
- `AppShell` is the `ShellRoute` builder, so it persists across navigation; its body is `StorageFailureBanner(child: widget.child)`. Dialogs and the drawer are root-navigator routes above it (a toast sits under their scrim, which is fine).
- No toast code, no toast strings, and `shared_ui` does not depend on Riverpod. Nothing in the app can report progress yet: ZOD-NFR-001 and ZOD-XLS-010 are the consumers.

## Decisions

D1 to D3 and the Stop split are fixed by the owner's brief (placement, the five states, the design, Stop and cancellation, the dependency correction, several operations); the rest are this plan's calls, marked **[call]**.

- **D1 Placement:** bottom-centre, above the bottom safe area, drawn as a layer above the body (a `Stack` child), never in the body's layout, so it cannot push or resize content. It rises above the on-screen keyboard (the Scaffold body shrinks with the keyboard). Empty space in the layer passes taps through to the screen.
- **D2 Five states** (the component is one widget, `ZodiannToastKind { progress, saved, canceled, error }`):
  - preparing and computing are `progress`: accent dot, a 3 px bar, no dismissal; computing also has the trailing Stop action;
  - saved: `ok` dot, trailing Share action, dismissible;
  - canceled: `text-3` dot, text only, dismissible;
  - error: `danger` dot, text only (the caller writes cause and remedy into the message), dismissible.
- **D3 Anatomy (kit.css `.toast`):** a row with a 12 gap and 12 / 16 padding, radius `md` (`ZodiannRadius.control`), `surface-3` fill, 1 px `line` outline painted outside the box, `floating` shadow, `small` text in `text`; an 8 px dot; the action pushed to the end in `accent-strong`, weight 600; a progress bar (3 px high, radius 3, `surface-3` track, `accent` fill) 8 below the text, inside the text column. The action's hit box is 44 × 44 (`ZodiannPressable`) while its drawing stays the text. Text wraps; nothing is cut off at large text scale.
- **D4 Dismissal [call]:** the sheet shows no close button, so none is added. A dismissible toast's status area (dot and text) is itself the dismiss control: tap, Enter and Space, and the screen reader's dismiss action. Its hint is the caller's `dismissLabel` (no new string). A progress toast has no dismissal at all: not by tap, key, gesture or the screen reader, and the controller refuses a user dismissal of one, not only the widget. The operation's owner ends a progress toast by updating or dismissing its handle.
- **D5 Auto-dismiss [call]:** none by default. A terminal spec may carry `autoDismiss: Duration?`; the consumer decides (ZOD-XLS-010 chooses for saved and canceled; an error should stay, since a timeout hides the remedy). Never for progress.
- **D6 Progress [call]:** determinate only, a fraction clamped to 0 to 1 (the sheet shows 62 % and 18 %). An indeterminate bar is not built; ZOD-XLS-009 may add it if the export cannot report a fraction.
- **D7 Several operations:** every operation owns a handle (`ZodiannToastController.show` returns one). `handle.update(spec)` changes its own toast in place and never moves or touches another; `handle.dismiss()` removes only its own. Toasts stack bottom-up in the order they were shown (the newest is nearest the bottom edge; an update keeps its place). A progress toast is never evicted. Terminal toasts (saved, canceled, error) are capped at **3 [call]**: showing a fourth evicts the oldest terminal one, never a progress one. If the stack is taller than half the screen it scrolls inside that height, so nothing is hidden without a way to reach it.
- **D8 Actions fire once [call]:** an action (Stop, Share) is delivered once per spec; a second tap before the owner updates the handle with a new spec does nothing. This stops a double tap opening two share sheets or cancelling twice. Pressing Stop does not change the toast: the owner's cancellation code updates the handle (for example to canceled).
- **D9 Dismissal is never an error (criterion 3):** a user dismissal calls only the optional `onDismissed`, never an action callback, and cannot throw into the app.
- **D10 Width [call]:** the toast fills the width minus a 16 gutter up to `ZodiannSize.toastMaxWidth` = 480, centred, so it does not stretch across a tablet. The reference shows only a full-width list on a sheet.
- **D11 Screen reader [call]:** a terminal toast is a live region (announced when it appears). A progress toast is not a live region, because a changing percent would be read on every update; its appearance and its change of kind are announced once by the host. The bar is excluded from semantics; the percent is in the caller's message.
- **D12 Strings:** none added. The caller passes `message`, `stopLabel`, `shareLabel` and `dismissLabel`, as `ZodiannBanner` takes `message`. A string already on screen is not retranslated when the language changes (a toast is short-lived); this is documented.

## Review Focus

- Text scale 2.0 and a long Hebrew or English error: no overflow in the toast, and several long toasts together stay inside the half-screen cap and scroll.
- The keyboard open and a non-zero bottom inset: the toast sits above both and does not cover the field being typed in.
- Right-to-left: the action is at the start side of the end, the dot at the start, nothing mirrored wrongly in the bar (the bar fills from the start edge).
- Updating, dismissing or using a handle after it was dismissed, evicted or the controller disposed: no throw, no stale toast, no notification after dispose.
- A double tap on Stop or Share, and a Stop tap while the same operation finishes: one action, and a finished operation's toast is not stuck in the progress state.

---

### Task 1: The toast widget, its tokens and the sheet comparison

**Files:**
- Modify: `packages/shared_ui/lib/src/theme/tokens/zodiann_dimensions.dart` (`ZodiannSize.toastDot` = 8, `toastProgressHeight` = 3, `toastProgressRadius` = 3, `toastMaxWidth` = 480, with doc lines citing kit.css)
- Create: `packages/shared_ui/lib/src/widgets/zodiann_toast.dart`
- Modify: `packages/shared_ui/lib/shared_ui.dart` (export)
- Create: `packages/shared_ui/test/widgets/toast_test.dart`, `packages/shared_ui/test/widgets/toast_sheet_test.dart`

**Interfaces:**
- Produces: `enum ZodiannToastKind { progress, saved, canceled, error }`; `class ZodiannToast extends StatelessWidget` with `const ZodiannToast({super.key, required ZodiannToastKind kind, required String message, double? progress, String? actionLabel, VoidCallback? onAction, String? dismissLabel, VoidCallback? onDismiss})`. Asserts: `kind == progress` requires `progress` in 0..1 and `onDismiss == null`; other kinds forbid `progress`; `actionLabel` and `onAction` are both set or both null.
- The widget is stateless and draws one toast at its parent's width; `ZodiannToastHost` (Task 4) sizes and positions it.

- [ ] **Step 1: Failing widget tests** (`toast_test.dart`, pumped with the real theme, both themes). Anatomy: `surface3` fill, radius `ZodiannRadius.control`, the outline ring and `floating` shadow from `ZodiannElevation` in both themes; padding 12 / 16; dot 8 px in accent / `ok` / `text3` / `danger` for the four kinds; text is `small` in `text`; the bar is 3 px, the track `surface3`, the fill `accent` at `progress` of the track width (0, 0.18, 0.62, 1; values outside 0..1 are asserts); the action is `accentStrong`, weight 600, laid out at the end side. RTL: dot at the right, action at the left, the bar's fill grows from the right. Interaction: Stop and Share call `onAction`; a progress toast has no dismiss semantics and a tap on it does nothing; a dismissible toast's status area calls `onDismiss` on tap, Enter and Space and exposes a dismiss action with `dismissLabel` as its hint, and a tap on the action does not dismiss. Semantics: terminal kinds are live regions labelled with `message`; progress is not a live region; the bar adds no node. Large text: `textScaler` 2.0 with a 200-character message and the action present lays out with no overflow exception and the action still at least 44 × 44. A hover or focus on the action uses the shared states (one test that the action is focusable and shows the focus ring from the keyboard).
- [ ] **Step 2: Run, confirm they fail** (missing library): `flutter test test/widgets/toast_test.dart` in `packages/shared_ui`.
- [ ] **Step 3: Implement** `ZodiannToast`: the floating outline as the second `BoxShadow` after `floating`; the status area is `ZodiannPressable(onPressed: onDismiss, semanticLabel: message, semanticHint: dismissLabel)` only when `onDismiss != null`, otherwise a plain labelled node; the action is a `ZodiannPressable` whose child is the label text; the bar is a `LinearProgressIndicator`-free pair of `DecoratedBox`/`FractionallySizedBox` (no animation, start-aligned so it mirrors).
- [ ] **Step 4: Run, confirm they pass; then the sheet test.** `toast_sheet_test.dart` follows `banner_sheet_test.dart`: it measures the five Feedback toasts once in `components_dark.png` and `components_light.png` (position, box height, fill, outline, dot colour and the bar's fill fraction) and compares the widget's render, with the same tolerances and the same reasoning about Chrome versus Flutter anti-aliasing recorded in the file header. Where the two disagree by more than the tolerance, decide per `kit.css` (authoritative) and record the deviation in the test header. Run it.
- [ ] **Step 5: Commit** `feat(ZOD-UI-011): add the toast widget and its tokens`. Also run `<pinned SDK>/bin/dart test test/architecture` from the root for the dimension and colour guards.

### Task 2: The toast specs, controller and handles

**Files:**
- Create: `packages/shared_ui/lib/src/widgets/zodiann_toast_controller.dart` (spec, entry, handle, controller in one file; they change together)
- Modify: `packages/shared_ui/lib/shared_ui.dart` (export)
- Create: `packages/shared_ui/test/widgets/toast_controller_test.dart`

**Interfaces:**
- Produces:
  - `class ZodiannToastSpec` (immutable) with named factories `preparing({required String message, required double progress})`, `computing({required String message, required double progress, required String stopLabel, required VoidCallback onStop})`, `saved({required String message, required String shareLabel, required VoidCallback onShare, String? dismissLabel, VoidCallback? onDismissed, Duration? autoDismiss})`, `canceled({required String message, String? dismissLabel, VoidCallback? onDismissed, Duration? autoDismiss})`, `error({same as canceled})`. Fields: `kind`, `message`, `progress`, `actionLabel`, `onAction`, `dismissLabel`, `onDismissed`, `autoDismiss`. `canceled`, `error` and `saved` without a `dismissLabel` are not user-dismissible (they can still be auto-dismissed or dismissed by the handle); with one they are.
  - `final class ZodiannToastEntry { int id; ZodiannToastSpec spec; bool get actionSpent; }` (the host's read model).
  - `final class ZodiannToastHandle { bool get isActive; bool update(ZodiannToastSpec); bool dismiss(); }` (both return false and do nothing when the toast is gone).
  - `class ZodiannToastController extends ChangeNotifier { static const int maxTerminal = 3; ZodiannToastHandle show(ZodiannToastSpec); List<ZodiannToastEntry> get entries; /* unmodifiable, insertion order */ bool dismissByUser(int id); void fireAction(int id); void dispose(); }`. `dismissByUser` and `fireAction` are the host's entry points; `dismissByUser` returns false for a progress toast or one without a `dismissLabel`.
- Consumes: nothing from Task 1 (the controller never builds widgets).

- [ ] **Step 1: Failing tests** (plain Dart with `fakeAsync` for timers). Lifecycle: `show` adds one entry and notifies once; entries are in insertion order and the list is unmodifiable; `update` replaces that entry's spec in place (same id, same index) and leaves every other entry identical; `dismiss` removes only its own and a second `dismiss` or an `update` afterwards returns false with no notification; `isActive` is false after dismiss, eviction and controller dispose. Coexistence: two progress toasts (export and computation) update independently and neither's update changes the other's entry; a terminal toast shown while two progress toasts are active leaves both; with four terminal toasts shown in turn the oldest is evicted and the progress toasts are not; a progress toast that finishes by update to `error` counts as terminal and may trigger the cap but is itself the newest, so another (older) terminal is the one evicted; many progress toasts (6) with terminal ones: no progress toast is ever evicted. Dismissal: `dismissByUser` on a progress toast returns false and keeps it; on a terminal toast with a `dismissLabel` removes it and calls `onDismissed` once and no action callback; on a terminal toast without one returns false; a throwing `onDismissed` does not break the controller (caught, state consistent). Actions: `fireAction` calls `onAction` once per spec, a second call before an update does nothing, an `update` with a new spec re-arms it, `actionSpent` reflects it; `fireAction` does not mutate the entry otherwise (Stop leaves the toast as it is); a throwing action callback propagates to the caller of `fireAction` only after the spent flag is set (so it cannot fire twice). Auto-dismiss: a terminal spec with `autoDismiss` dismisses at that time; an `update` before it cancels and restarts per the new spec; an update to a progress spec cancels it; `dispose` cancels every timer; a progress spec with `autoDismiss` is impossible (no factory takes it). Dispose: `show`, `update`, `dismiss` after dispose do not throw and notify nothing; listeners are not called during dispose. Reentrancy: a listener that calls `handle.dismiss()` while notified does not corrupt the list.
- [ ] **Step 2: Run, confirm they fail** (`flutter test test/widgets/toast_controller_test.dart`).
- [ ] **Step 3: Implement** the controller: entries in a growing list with ids from a counter; the cap check after every `show` and every `update` into a terminal kind; one `notifyListeners` per public mutation; timers keyed by id.
- [ ] **Step 4: Run, confirm they pass.** Commit `feat(ZOD-UI-011): add the toast controller with per-operation handles`.

### Task 3: The host layer

**Files:**
- Create: `packages/shared_ui/lib/src/widgets/zodiann_toast_host.dart`
- Modify: `packages/shared_ui/lib/shared_ui.dart` (export)
- Create: `packages/shared_ui/test/widgets/toast_host_test.dart`

**Interfaces:**
- Produces: `class ZodiannToastHost extends StatefulWidget { const ZodiannToastHost({super.key, required ZodiannToastController controller, required Widget child}) }`. It listens to `controller`, draws `child` unchanged and, above it, the stack of `ZodiannToast`s.
- Consumes: Task 1's `ZodiannToast` and `ZodiannSize.toastMaxWidth`; Task 2's controller, entries, `dismissByUser`, `fireAction`.

- [ ] **Step 1: Failing tests** (pump the host over a scrollable page and a text field): with no entries the child's size and position are identical to the child without the host, and a tap on the child anywhere is received; with entries the child's rect is unchanged and a tap on the child outside the toasts still reaches it. Placement: the stack's bottom edge is 16 above the bottom safe area (set `tester.view.padding` and `viewPadding`), centred, at most `toastMaxWidth` wide and the full width minus 2 × 16 on a phone; with `viewInsets.bottom` set (keyboard) the toasts are above the keyboard. Order and coexistence: three toasts appear top to bottom in insertion order; updating the first changes its text and leaves the other two's elements (same widget state); a progress and a saved toast together both visible; the cap evicts only a terminal one. Dismissal and actions through the host: tapping a dismissible toast removes it and calls `onDismissed`; tapping Stop calls `onStop` once even on a double tap in the same frame; the same for Share; a tap on a progress toast does nothing. Height: with five long messages at text scale 2.0 the stack is at most half the screen high and scrolls (the last toast reachable by scrolling), with no overflow exception. RTL and both themes build. No animation: a toast shown is fully drawn after one `pump()`, and the host's own tree contains no `AnimatedFoo` or `FadeTransition`. Announcements: a `flutter/accessibility` channel mock sees one announcement when a progress toast appears and one when it turns terminal, none when only its progress or message changes; a terminal toast is a live region and a progress toast is not. A handle updated or dismissed after the host is disposed throws nothing.
- [ ] **Step 2: Run, confirm they fail. Step 3: Implement.** A `Stack` with `child` and an `Align(alignment: bottomCenter)` layer (so empty space is not hit-testable) holding a `ConstrainedBox(maxWidth: toastMaxWidth, maxHeight: half the available height)` around a bottom-aligned `SingleChildScrollView(reverse: true)` of the toasts with an 8 gap (`ZodiannSpace.s2`); safe-area bottom from `MediaQuery.viewPaddingOf` and the keyboard from `viewInsets`; each toast keyed by entry id so an update keeps its element; the announcement through the SDK's non-deprecated semantics announcement call (check the pinned SDK; the test pins the channel message).
- [ ] **Step 4: Run, confirm they pass.** Commit `feat(ZOD-UI-011): add the bottom-centre toast host`.

### Task 4: Wire the host into the app

**Files:**
- Create: `apps/astro_mobile/lib/src/toast/toast.dart` (`toastControllerProvider`, `ToastLayer`)
- Modify: `apps/astro_mobile/lib/src/navigation/app_shell.dart` (body: `ToastLayer(child: StorageFailureBanner(child: widget.child))`, and a class-doc paragraph)
- Create: `apps/astro_mobile/test/toast/toast_shell_test.dart`

**Interfaces:**
- Produces: `final Provider<ZodiannToastController> toastControllerProvider` (creates the controller, `ref.onDispose(controller.dispose)`; tests and consumers override or read it); `class ToastLayer extends ConsumerWidget { const ToastLayer({super.key, required Widget child}) }`. The way a consumer shows a toast: `ref.read(toastControllerProvider).show(ZodiannToastSpec.saved(...))`.
- Consumes: Tasks 2 and 3.

- [ ] **Step 1: Failing tests** (pump `ZodiannApp` with `stubRouter`, as `app_shell_test.dart` does): with no toast the screen's rect on every route equals what it was before; a toast shown through the provider appears on every route and survives navigation (open the drawer, go to another screen; the same entry is still there and an in-progress toast keeps updating); it does not change the screen's rect, nor the position of the storage banner when both show (the banner under the top bar, the toast at the bottom); with the drawer or a dialog open the toast sits under the scrim (it is not tappable) and is still there when they close; a locale or theme change keeps the toasts with their text; a handle updated from a provider read outside any widget (as a background operation would) updates the screen; the provider is disposed with the container (no timer left running, `autoDismiss` timers cancelled). Two operations: an export-style and a computing-style toast shown together stay together while the screen navigates, and finishing one leaves the other.
- [ ] **Step 2: Run, confirm they fail. Step 3: Implement.** Run `test/toast/`, `test/app_shell_test.dart`, `test/navigation/` and `test/storage/` (one directory at a time), plus every test directory that pumps `AppShell` (`rg -l "AppShell|ZodiannApp" apps/astro_mobile/test packages/feature_*/test`).
- [ ] **Step 4: Commit** `feat(ZOD-UI-011): show toasts above every screen in the app shell`.

### Task 5: Device preview, contract and documentation

**Files:**
- Create: `apps/astro_mobile/tool/toast_preview.dart` (a side-by-side preview, as `storage_banner_preview.dart` is: the real app and router, posting the five states through the real provider, with a computing toast that counts up and a Stop that ends it as canceled; no storage or production data touched)
- Modify: the task file (Notes), `docs/development/TASKS.md` (the status when verified), `docs/development/performance-accessibility-reliability/ZOD-NFR-001-...md` and `docs/development/excel-export/ZOD-XLS-010-...md` (a Notes hand-off each), `docs/PROGRESS.md`

- [ ] **Step 1: Task file Notes (criterion 2 split, and the reference corrected).** Add a Notes entry to the task file: criterion 2 has two halves; this task delivers the Stop action and its `onStop` callback (the component half, tested); stopping the underlying isolate computation is owned by ZOD-NFR-001 and is that task's criterion 2, because ZOD-NFR-001 depends on this task and `Isolate.run` has no cancellation handle. Correct the criterion's pointer "(ties to ZOD-NFR-001/003)" to ZOD-NFR-001 only (ZOD-NFR-003 is the square-latency measurement, unrelated), in a Notes line that says what was corrected; the criterion text itself is left as written, per the rule on acceptance criteria. Add a hand-off Note to ZOD-NFR-001 (consume `toastControllerProvider`; show `computing`, update progress, update the handle to canceled or error at the end; progress throttling is the caller's; the actual cancel is its criterion 2) and to ZOD-XLS-010 (the four export states, the strings and `dismissLabel` it must add to the ARB files, its choice of `autoDismiss`, that the unknown-fraction case is open under D6).
- [ ] **Step 2: Architecture Conventions (PROGRESS)**: a "Toasts" entry: the controller, handle and host contract (D1, D7, D8, D9), the rule that progress toasts are never user-dismissed or evicted, the cap, who owns strings, the provider and where the layer sits, and that cancellation of work is the operation owner's.
- [ ] **Step 3: Verification**, one package at a time with the pinned SDK: `flutter analyze` and `dart format --set-exit-if-changed` in `packages/shared_ui` and `apps/astro_mobile`; `flutter test` in `packages/shared_ui` (by directory if memory is tight) and `apps/astro_mobile`; `dart test test/architecture` at the root; the root Melos scripts `l10n:check`, `format:check` and `lint`. Record the commands, results and head commit in PROGRESS Verification.
- [ ] **Step 4: Mutation checks** (recorded in the task Notes as the earlier tasks do): (a) allow `dismissByUser` on progress, expect the host and controller tests to fail; (b) drop the cap, expect the cap test to fail; (c) let `update` replace by index 0, expect the coexistence tests to fail; (d) remove the actions-once guard, expect the double-tap tests to fail; (e) make the host a `Column` sibling, expect the layout-unchanged tests to fail.
- [ ] **Step 5: Device check, only with the owner's approval.** A side-by-side debug build of `tool/toast_preview.dart` on the physical phone (device id never committed): the five states in dark and light, English and Hebrew, a phone width, TalkBack announcing a new toast and not every percent, the keyboard open over a text field, and a double tap on Stop. If approval is not given, record that it was not run.
- [ ] **Step 6: Independent whole-branch code review** by a fresh reviewer (not the plan review), resolve Important findings test-first, then update the task status, `TASKS.md` and PROGRESS (Current Task, Completed, Git State), and commit locally. **Stop there: pushing and the PR wait for the owner's explicit approval.**

## Risks

- **The Feedback sheet is Chrome's render**; anti-aliasing and the bar's rounded ends differ from Flutter's, which is why the sheet comparison uses tolerances like the banner's. `kit.css` decides a real disagreement.
- **Semantics announcements:** the platform call differs between SDK versions; Task 3's channel-mock test pins what is sent on the pinned SDK, and the device check is the only proof of what TalkBack says.
- **Layering:** a toast under a dialog's scrim is not reachable while the dialog is open; for an in-progress export that is acceptable (the work continues and the toast is there after), and it is the simplest layer that never blocks content. Showing toasts above dialogs would need a root-navigator overlay; not done unless the owner asks.
- **Terminal cap and an unseen error:** evicting the oldest of four terminal toasts can drop an error nobody read. Three is a call; the consumer can keep errors longer by dismissing its saved or canceled toasts itself.
- **No string reuse across languages:** a toast on screen keeps its language when the user switches (D12).

## Open items for the owner (not blocking the plan)

- Confirm the calls marked **[call]**: D4 (the status area is the dismiss control, no close button), D5 (no auto-dismiss unless the consumer asks), D6 (determinate progress only), D7 (cap of 3 terminal toasts, half-screen scroll), D8 (an action fires once per spec), D10 (480 maximum width) and D11 (progress is announced once, not per update).
- Task status when done: "Done for its scope, criterion 2's cancellation closed by ZOD-NFR-001" is recommended (ZOD-NFR-001 depends on this task, so "In Progress until NFR-001" would be circular). The alternative is In Progress.
