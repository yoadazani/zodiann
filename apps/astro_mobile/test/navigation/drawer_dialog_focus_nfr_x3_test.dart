// ZOD-NFR-007: the NFR-X3 sign-off. "The navigation drawer opens as a dialog
// with focus retained, and returns to the hamburger button on close."
//
// The behaviour was built and tested piecemeal in ZOD-NAV-004
// (`drawer_focus_test.dart`, and `drawer_route_test.dart` in `shared_ui`). This
// file checks the whole contract in the real app shell, with a focusable screen
// behind the drawer, at desktop and phone size. It adds what those tests do not
// cover: Shift+Tab, a leak into the screen behind, focus returning after it had
// moved inside the drawer, and the phone-sized shell.
//
// The trap test guards the observable contract. It does not guard the route's
// `traversalEdgeBehavior` line: Flutter's default is `parentScope` and the
// framework already disables focus on the routes below a modal route, so
// removing or changing that line fails no host test.
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey, SystemChannels;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:shared_ui/src/widgets/zodiann_pressable.dart';

/// Counts presses of the real screen's control behind the drawer.
int _screenPresses = 0;

Future<void> _pumpApp(WidgetTester tester, Size size) async {
  _screenPresses = 0;
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appRouterProvider.overrideWith((ref) {
          final router = buildAppRouter(
            screenBuilder: (_) => Center(
              child: ZodiannButton(
                label: 'Screen control',
                variant: ZodiannButtonVariant.secondary,
                onPressed: () => _screenPresses++,
              ),
            ),
          );
          ref.onDispose(router.dispose);
          return router;
        }),
      ],
      child: const ZodiannApp(),
    ),
  );
  await tester.pumpAndSettle();
}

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

Finder _hamburger() => find
    .descendant(
      of: find.byType(ZodiannTopBar),
      matching: find.byType(ZodiannIconButton),
    )
    .first;

/// The stub screen's own button (the Wheel's top bar has an Export button too,
/// ZOD-XLS-015).
Finder _screenControl() => find.widgetWithText(ZodiannButton, 'Screen control');

/// The Wheel's top-bar Export action: a labelled button, or on a phone an icon
/// button.
Finder _wheelExport() => find.descendant(
  of: find.byType(ZodiannTopBar),
  matching: find.byWidgetPredicate(
    (w) =>
        (w is ZodiannButton && w.label == 'Export') ||
        (w is ZodiannIconButton && w.semanticLabel == 'Export'),
  ),
);

Finder _closeButton() => find.descendant(
  of: find.byType(ZodiannDrawer),
  matching: find.byType(ZodiannIconButton),
);

Finder _itemNamed(String name) => find.ancestor(
  of: find.descendant(
    of: find.byType(ZodiannDrawer),
    matching: find.text(name),
  ),
  matching: find.byType(ZodiannPressable),
);

/// The labels a screen reader can reach (the simulated traversal).
Set<String> _labels(WidgetTester tester) => {
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (node.label.isNotEmpty) node.label,
};

Future<void> _open(WidgetTester tester) async {
  await tester.tap(_hamburger());
  await tester.pumpAndSettle();
}

Future<void> _tab(WidgetTester tester, {bool shift = false}) async {
  if (shift) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.tab);
  if (shift) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump();
}

void main() {
  for (final (sizeName, size) in [
    ('desktop', const Size(1440, 900)),
    ('phone', const Size(390, 844)),
  ]) {
    group('NFR-X3 at $sizeName size', () {
      testWidgets('opens as a dialog', (tester) async {
        final handle = tester.ensureSemantics();
        await _pumpApp(tester, size);
        expect(_labels(tester), containsAll(['Open menu', 'Screen control']));
        await _open(tester);
        expect(find.byType(ZodiannDrawer), findsOneWidget);
        expect(
          tester.getSemantics(find.bySemanticsLabel('Zodiann')),
          isSemantics(label: 'Zodiann', namesRoute: true),
        );
        // Nothing behind the drawer is reachable for a screen reader.
        final labels = _labels(tester);
        expect(labels, containsAll(['Close menu', 'Zodiac wheel']));
        expect(labels, isNot(contains('Open menu')));
        expect(labels, isNot(contains('Screen control')));
        handle.dispose();
      });

      testWidgets('focus enters on open', (tester) async {
        final handle = tester.ensureSemantics();
        final events = _recordFocusEvents(tester);
        await _pumpApp(tester, size);
        await _open(tester);
        expect(_focusIsIn(tester, _itemNamed('Zodiac wheel')), isTrue);
        final item = tester.getSemantics(
          find.descendant(
            of: find.byType(ZodiannDrawer),
            matching: find.bySemanticsLabel('Zodiac wheel'),
          ),
        );
        expect(events.last, item.id);
        handle.dispose();
      });

      testWidgets('focus is retained inside while open', (tester) async {
        await _pumpApp(tester, size);
        await _open(tester);
        // The drawer holds the close button and the route items, so twelve
        // keys go round it more than once.
        for (final shift in [false, true]) {
          for (var i = 0; i < 12; i++) {
            await _tab(tester, shift: shift);
            final where = 'key $i, shift $shift';
            expect(
              _focusIsIn(tester, find.byType(ZodiannDrawer)),
              isTrue,
              reason: 'inside the drawer: $where',
            );
            expect(
              _focusIsIn(tester, _screenControl()),
              isFalse,
              reason: 'not in the screen: $where',
            );
            expect(
              _focusIsIn(tester, _hamburger()),
              isFalse,
              reason: 'not in the hamburger: $where',
            );
          }
        }
        expect(_screenPresses, 0);
        expect(find.byType(ZodiannDrawer), findsOneWidget);
      });

      for (final (name, close)
          in <(String, Future<void> Function(WidgetTester))>[
            ('Escape', (t) => t.sendKeyEvent(LogicalKeyboardKey.escape)),
            ('the close button', (t) => t.tap(_closeButton())),
            ('Android back', (t) => t.binding.handlePopRoute()),
            (
              'a backdrop tap',
              (t) =>
                  t.tapAt(Offset(ZodiannDrawer.widthFor(size.width) + 20, 450)),
            ),
          ]) {
        testWidgets(
          'focus returns to the hamburger after moving inside the drawer '
          '($name)',
          (tester) async {
            final handle = tester.ensureSemantics();
            final events = _recordFocusEvents(tester);
            await _pumpApp(tester, size);
            await _open(tester);
            await _tab(tester);
            await _tab(tester);
            // Focus has left the active item but is still in the drawer, so
            // this cannot pass by the focus never having moved.
            expect(_focusIsIn(tester, _itemNamed('Zodiac wheel')), isFalse);
            expect(_focusIsIn(tester, find.byType(ZodiannDrawer)), isTrue);
            await close(tester);
            await tester.pumpAndSettle();
            expect(find.byType(ZodiannDrawer), findsNothing);
            expect(_focusIsIn(tester, _hamburger()), isTrue);
            final node = tester.getSemantics(_hamburger());
            expect(events.last, node.id, reason: 'screen-reader focus');
            expect(node.value, 'collapsed');
            handle.dispose();
          },
        );
      }

      testWidgets('focus moves on from the hamburger after a round trip', (
        tester,
      ) async {
        await _pumpApp(tester, size);
        for (var i = 0; i < 10 && !_focusIsIn(tester, _hamburger()); i++) {
          await _tab(tester);
        }
        expect(_focusIsIn(tester, _hamburger()), isTrue);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pumpAndSettle();
        expect(find.byType(ZodiannDrawer), findsOneWidget);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(_focusIsIn(tester, _hamburger()), isTrue);
        // The initial route is the wheel, whose top bar has the Export action
        // (ZOD-XLS-015): the next stop is that, then the screen's own control.
        await _tab(tester);
        expect(_focusIsIn(tester, _wheelExport()), isTrue);
        await _tab(tester);
        expect(_focusIsIn(tester, _screenControl()), isTrue);
      });
    });
  }
}
