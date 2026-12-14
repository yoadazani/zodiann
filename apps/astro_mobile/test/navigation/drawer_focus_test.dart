// ZOD-NAV-004: the shell tracks the drawer for the hamburger's spoken state and
// gives the hamburger the keyboard and screen-reader focus back on every close
// (NAV-6).
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:astro_mobile/src/navigation/screen_stub.dart';
import 'package:flutter/services.dart'
    show LogicalKeyboardKey, SystemChannels;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:shared_ui/src/widgets/zodiann_pressable.dart';

import '../support/stub_router.dart';

Future<void> _pumpApp(
  WidgetTester tester, {
  bool hebrew = false,
  Override? router,
}) async {
  tester.view.physicalSize = const Size(1440, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  if (hebrew) {
    tester.platformDispatcher.localesTestValue = const [Locale('he')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [router ?? stubRouter],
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

int _itemId(WidgetTester tester, String name) => tester
    .getSemantics(
      find.descendant(
        of: find.byType(ZodiannDrawer),
        matching: find.bySemanticsLabel(name),
      ),
    )
    .id;

Future<void> _open(WidgetTester tester) async {
  await tester.tap(_hamburger());
  await tester.pumpAndSettle();
}

/// The hamburger holds the keyboard focus, was asked for the screen reader's,
/// and reads collapsed again.
void _expectFocusReturned(WidgetTester tester, List<int> events) {
  expect(find.byType(ZodiannDrawer), findsNothing);
  expect(_focusIsIn(tester, _hamburger()), isTrue, reason: 'keyboard focus');
  final node = tester.getSemantics(_hamburger());
  expect(events.last, node.id, reason: 'screen-reader focus');
  expect(node.value, 'collapsed');
}

void main() {
  for (final (lang, label, state, hebrew) in [
    ('en', 'Open menu', 'collapsed', false),
    ('he', 'פתיחת תפריט', 'מכווץ', true),
  ]) {
    testWidgets('the hamburger reads collapsed ($lang)', (tester) async {
      final handle = tester.ensureSemantics();
      await _pumpApp(tester, hebrew: hebrew);
      expect(
        tester.getSemantics(_hamburger()),
        isSemantics(
          label: label,
          value: state,
          hasExpandedState: true,
          isExpanded: false,
        ),
      );
      handle.dispose();
    });
  }

  testWidgets('the hamburger is tracked as expanded while open', (
    tester,
  ) async {
    await _pumpApp(tester);
    await _open(tester);
    // Behind the scrim it has no semantics node, so the widget is read.
    final bar = tester.widget<ZodiannTopBar>(find.byType(ZodiannTopBar));
    expect(bar.menuExpanded, isTrue);
    expect(bar.menuStateLabel, 'expanded');
  });

  for (final (name, close) in <(String, Future<void> Function(WidgetTester))>[
    ('the close button', (t) => t.tap(_closeButton())),
    ('a backdrop tap', (t) => t.tapAt(const Offset(1000, 450))),
    ('Android back', (t) => t.binding.handlePopRoute()),
    (
      'a swipe',
      (t) => t.fling(find.byType(ZodiannDrawer), const Offset(-300, 0), 1000),
    ),
    ('Escape', (t) => t.sendKeyEvent(LogicalKeyboardKey.escape)),
    ('the active item', (t) => t.tap(_itemNamed('Zodiac wheel'))),
    (
      'a warm link',
      (t) => t.binding.handlePushRoute('zodiann://square'),
    ),
  ]) {
    testWidgets('focus returns after $name', (tester) async {
      final handle = tester.ensureSemantics();
      final events = _recordFocusEvents(tester);
      await _pumpApp(tester);
      await _open(tester);
      await close(tester);
      await tester.pumpAndSettle();
      _expectFocusReturned(tester, events);
      handle.dispose();
    });
  }

  testWidgets('focus returns after navigating from an item', (tester) async {
    final handle = tester.ensureSemantics();
    final events = _recordFocusEvents(tester);
    await _pumpApp(tester);
    await _open(tester);
    await tester.tap(_itemNamed('Settings'));
    await tester.pumpAndSettle();
    expect(
      GoRouter.of(tester.element(find.byType(ScreenStub)))
          .routerDelegate
          .currentConfiguration
          .uri
          .path,
      '/settings',
    );
    _expectFocusReturned(tester, events);
    handle.dispose();
  });

  testWidgets('a keyboard round trip', (tester) async {
    // A blank stub has nothing focusable, so Tab would never reach the bar.
    await _pumpApp(
      tester,
      router: appRouterProvider.overrideWith((ref) {
        final router = buildAppRouter(
          screenBuilder: (_) => Center(
            child: ZodiannButton(
              label: 'Screen control',
              variant: ZodiannButtonVariant.secondary,
              onPressed: () {},
            ),
          ),
        );
        ref.onDispose(router.dispose);
        return router;
      }),
    );
    for (var i = 0; i < 10 && !_focusIsIn(tester, _hamburger()); i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(_focusIsIn(tester, _hamburger()), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(_focusIsIn(tester, _itemNamed('Zodiac wheel')), isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(_focusIsIn(tester, _hamburger()), isTrue);
  });

  testWidgets('reopening during the close keeps focus in the new drawer', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final events = _recordFocusEvents(tester);
    await _pumpApp(tester);
    final onPressed = tester
        .widget<ZodiannIconButton>(_hamburger())
        .onPressed!;
    await _open(tester);
    await tester.tap(_closeButton());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    onPressed();
    await tester.pumpAndSettle();
    expect(_focusIsIn(tester, find.byType(ZodiannDrawer)), isTrue);
    expect(events.last, _itemId(tester, 'Zodiac wheel'));
    expect(
      tester.widget<ZodiannTopBar>(find.byType(ZodiannTopBar)).menuExpanded,
      isTrue,
    );
    await tester.tap(_closeButton());
    await tester.pumpAndSettle();
    _expectFocusReturned(tester, events);
    handle.dispose();
  });

  testWidgets('two quick activations restore focus once', (tester) async {
    final handle = tester.ensureSemantics();
    final events = _recordFocusEvents(tester);
    await _pumpApp(tester);
    final hamburgerId = tester.getSemantics(_hamburger()).id;
    final onPressed = tester
        .widget<ZodiannIconButton>(_hamburger())
        .onPressed!;
    onPressed();
    onPressed();
    await tester.pumpAndSettle();
    await tester.tap(_closeButton());
    await tester.pumpAndSettle();
    _expectFocusReturned(tester, events);
    expect(events.where((id) => id == hamburgerId), hasLength(1));
    handle.dispose();
  });
}
