// ZOD-NAV-002: the app shell opens the navigation drawer from the hamburger
// (NAV-2, NAV-3, NAV-7): the two groups in AppRoute order with the kit's copy
// in en and he, the active item following the route, the app version (generated from the pubspec)
// version, every close path (item taps navigate and close it since ZOD-NAV-003,
// see drawer_navigation_test.dart), its width min(320, 86 %) and its overlay
// behaviour at every breakpoint, in both languages and across resizes while
// open (ZOD-NAV-005), and the review-focus cases.
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/app_version.dart';
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:astro_mobile/src/navigation/screen_stub.dart';
import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/stub_router.dart';

const _enNames = [
  'Zodiac wheel',
  'Gann Square of Nine',
  'Saved squares',
  'Settings',
  'About and sources',
];
const _enDescs = [
  'Planet positions, aspects and degree crossings',
  'Numbers, days or 4-hour blocks on the spiral',
  'Return to squares you named',
  'Language, theme, orbs, defaults',
  'Computation sources and method',
];
const _heNames = [
  'גלגל המזלות',
  'ריבוע התשע של גאן',
  'ריבועים שמורים',
  'הגדרות',
  'אודות ומקורות',
];
const _heDescs = [
  'מיקומי כוכבים, היבטים ומעברי מעלות',
  'מספרים, ימים או בלוקים של 4 שעות בספירלה',
  'חזרה לריבועים ששמרת בשם',
  'שפה, ערכת נושא, אורבים',
  'מקורות החישוב והשיטה',
];

Future<void> _pumpApp(
  WidgetTester tester, {
  double width = 1440,
  bool hebrew = false,
  String? initialLocation,
}) async {
  tester.view.physicalSize = Size(width, 900);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  if (hebrew) {
    tester.platformDispatcher.localesTestValue = const [Locale('he')];
    addTearDown(tester.platformDispatcher.clearLocalesTestValue);
  }
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        if (initialLocation != null)
          appRouterProvider.overrideWith((ref) {
            final r = buildAppRouter(initialLocation: initialLocation);
            ref.onDispose(r.dispose);
            return r;
          })
        else
          stubRouter,
      ],
      child: const ZodiannApp(),
    ),
  );
  await tester.pumpAndSettle();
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

/// Text inside the drawer (the top bar behind the scrim repeats the title).
Finder _t(String text) =>
    find.descendant(of: find.byType(ZodiannDrawer), matching: find.text(text));

Future<void> _open(WidgetTester tester) async {
  await tester.tap(_hamburger());
  await tester.pumpAndSettle();
}

String _location(WidgetTester tester) =>
    GoRouter.of(tester.element(find.byType(ScreenStub)))
        .routerDelegate
        .currentConfiguration
        .uri
        .path;

Future<void> _go(WidgetTester tester, AppRoute route) async {
  GoRouter.of(tester.element(find.byType(ScreenStub))).go(route.path);
  await tester.pumpAndSettle();
}

NavigatorState _root(WidgetTester tester) =>
    tester.state<NavigatorState>(find.byType(Navigator).first);

void main() {
  for (final (lang, names, descs, hebrew) in [
    ('en', _enNames, _enDescs, false),
    ('he', _heNames, _heDescs, true),
  ]) {
    testWidgets('the hamburger opens the drawer with the kit copy ($lang)', (
      tester,
    ) async {
      await _pumpApp(tester, hebrew: hebrew);
      expect(find.byType(ZodiannDrawer), findsNothing);
      expect(
        tester.widget<ZodiannIconButton>(_hamburger()).onPressed,
        isNotNull,
      );
      await _open(tester);
      expect(find.byType(ZodiannDrawer), findsOneWidget);

      final l = lookupZodiannLocalizations(Locale(lang));
      expect(_t('Zodiann'), findsOneWidget);
      expect(_t(l.drawerGroupAnalysis), findsOneWidget);
      expect(_t(l.drawerGroupLibrary), findsOneWidget);
      for (var i = 0; i < 5; i++) {
        expect(_t(names[i]), findsOneWidget, reason: names[i]);
        expect(_t(descs[i]), findsOneWidget, reason: descs[i]);
      }
      // Group labels and items in AppRoute (table) order, top to bottom.
      final tops = <double>[
        tester.getTopLeft(_t(l.drawerGroupAnalysis)).dy,
        tester.getTopLeft(_t(names[0])).dy,
        tester.getTopLeft(_t(names[1])).dy,
        tester.getTopLeft(_t(l.drawerGroupLibrary)).dy,
        tester.getTopLeft(_t(names[2])).dy,
        tester.getTopLeft(_t(names[3])).dy,
        tester.getTopLeft(_t(names[4])).dy,
      ];
      expect(tops, orderedEquals([...tops]..sort()));
      expect(AppRoute.values.map((r) => r.name), [
        'wheel',
        'square',
        'saved',
        'settings',
        'about',
      ]);
      // The footer: the app version (from the pubspec), and the privacy line.
      expect(
        _t(
          l.drawerVersion(
            l.localeName == 'he' ? '\u2066$appVersion\u2069' : appVersion,
          ),
        ),
        findsOneWidget,
      );
      expect(_t(l.drawerOffline), findsOneWidget);
    });
  }

  testWidgets('the active item follows the route', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpApp(tester);
    Future<void> expectSelected(int selected) async {
      await _open(tester);
      for (var i = 0; i < 5; i++) {
        final node = tester.getSemantics(
          find.descendant(
            of: find.byType(ZodiannDrawer),
            matching: find.bySemanticsLabel(_enNames[i]),
          ),
        );
        if (i == selected) {
          expect(
            node,
            isSemantics(
              label: _enNames[i],
              hint: _enDescs[i],
              hasSelectedState: true,
              isSelected: true,
            ),
            reason: _enNames[i],
          );
        } else {
          expect(
            node,
            isNot(isSemantics(hasSelectedState: true)),
            reason: _enNames[i],
          );
        }
      }
      await tester.tapAt(const Offset(1000, 450));
      await tester.pumpAndSettle();
    }

    await expectSelected(0);
    await _go(tester, AppRoute.square);
    await expectSelected(1);
    await _go(tester, AppRoute.settings);
    await expectSelected(3);
    handle.dispose();
  });

  group('closing', () {
    testWidgets('back closes it and leaves the route unchanged', (
      tester,
    ) async {
      await _pumpApp(tester, initialLocation: '/square');
      await _open(tester);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(ZodiannDrawer), findsNothing);
      expect(_location(tester), '/square');
    });

    testWidgets('the close button closes it', (tester) async {
      await _pumpApp(tester);
      await _open(tester);
      await tester.tap(_closeButton());
      await tester.pumpAndSettle();
      expect(find.byType(ZodiannDrawer), findsNothing);
      expect(_location(tester), '/wheel');
    });

    testWidgets('a tap on the backdrop closes it', (tester) async {
      await _pumpApp(tester);
      await _open(tester);
      await tester.tapAt(const Offset(1000, 450));
      await tester.pumpAndSettle();
      expect(find.byType(ZodiannDrawer), findsNothing);
    });
  });

  group('review focus', () {
    testWidgets('two quick activations open one drawer', (tester) async {
      await _pumpApp(tester);
      final onPressed = tester
          .widget<ZodiannIconButton>(_hamburger())
          .onPressed!;
      onPressed();
      onPressed();
      await tester.pumpAndSettle();
      expect(find.byType(ZodiannDrawer), findsOneWidget);
      _root(tester).pop();
      await tester.pumpAndSettle();
      expect(find.byType(ZodiannDrawer), findsNothing);
      expect(_root(tester).canPop(), isFalse);
    });

    testWidgets('an activation during the close animation ends with one', (
      tester,
    ) async {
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
      expect(find.byType(ZodiannDrawer), findsOneWidget);
      _root(tester).pop();
      await tester.pumpAndSettle();
      expect(find.byType(ZodiannDrawer), findsNothing);
      expect(_root(tester).canPop(), isFalse);
    });

    testWidgets('switching the locale while open shows the new copy', (
      tester,
    ) async {
      await _pumpApp(tester);
      await _open(tester);
      expect(_t(_enNames[0]), findsOneWidget);
      expect(tester.getRect(find.byType(ZodiannDrawer)).left, 0);

      tester.platformDispatcher.localesTestValue = const [Locale('he')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      await tester.pumpAndSettle();
      expect(find.byType(ZodiannDrawer), findsOneWidget);
      expect(_t(_enNames[0]), findsNothing);
      expect(_t(_heNames[0]), findsOneWidget);
      expect(
        _t(
          lookupZodiannLocalizations(const Locale('he'))
              .drawerVersion('\u2066$appVersion\u2069'),
        ),
        findsOneWidget,
      );
      // Mirrored: the panel is on the right now.
      expect(tester.getRect(find.byType(ZodiannDrawer)).right, 1440);
    });
  });

  group('never docked (NAV-7)', () {
    // Literal widths, min(320, 86 %): not ZodiannDrawer.widthFor, which would
    // check the function against itself. Both sides of 700 and 1100.
    const widths = [
      (320.0, 275.2),
      (360.0, 309.6),
      (390.0, 320.0),
      (699.0, 320.0),
      (700.0, 320.0),
      (1099.0, 320.0),
      (1100.0, 320.0),
      (1440.0, 320.0),
    ];
    for (final hebrew in [false, true]) {
      final lang = hebrew ? 'he' : 'en';
      for (final (width, expected) in widths) {
        testWidgets('width $width, $lang: an overlay of $expected, '
            'never docked', (tester) async {
          await _pumpApp(tester, width: width, hebrew: hebrew);
          expect(find.byType(ZodiannDrawer), findsNothing);
          expect(_hamburger().hitTestable(), findsOneWidget);
          expect(
            tester.widget<ZodiannIconButton>(_hamburger()).onPressed,
            isNotNull,
          );
          final scaffold = tester.widget<Scaffold>(
            find
                .descendant(
                  of: find.byType(MaterialApp),
                  matching: find.byType(Scaffold),
                )
                .first,
          );
          expect(scaffold.drawer, isNull);
          expect(scaffold.endDrawer, isNull);

          await _open(tester);
          expect(find.byType(ZodiannDrawer), findsOneWidget);
          final panel = tester.getRect(find.byType(ZodiannDrawer));
          expect(panel.width, closeTo(expected, 1e-4));
          expect(panel.height, 900);
          expect(
            hebrew ? panel.right : panel.left,
            closeTo(hebrew ? width : 0, 1e-4),
          );
          final drawerRoute = ModalRoute.of(
            tester.element(find.byType(ZodiannDrawer)),
          );
          final shellRoute = ModalRoute.of(
            tester.element(find.byType(ScreenStub)),
          );
          expect(drawerRoute, isNot(same(shellRoute)));
          expect(_root(tester).canPop(), isTrue);
          // The content behind is covered: a tap beside the panel hits the
          // scrim and closes the drawer instead of reaching the screen.
          await tester.tapAt(Offset(hebrew ? 5 : width - 5, 450));
          await tester.pumpAndSettle();
          expect(find.byType(ZodiannDrawer), findsNothing);
          expect(find.byType(ScreenStub), findsOneWidget);
        });
      }
    }
  });

  group('resized while open (NAV-7)', () {
    const steps = [
      (Size(1100, 900), 320.0),
      (Size(1099, 900), 320.0),
      (Size(700, 900), 320.0),
      (Size(699, 900), 320.0),
      (Size(360, 900), 309.6),
      (Size(320, 900), 275.2),
      (Size(844, 390), 320.0), // a rotated phone
      (Size(1440, 900), 320.0),
    ];
    for (final hebrew in [false, true]) {
      final lang = hebrew ? 'he' : 'en';

      testWidgets('the panel takes each new width and stays one overlay '
          '($lang)', (tester) async {
        await _pumpApp(tester, hebrew: hebrew);
        await _open(tester);
        final drawerRoute = ModalRoute.of(
          tester.element(find.byType(ZodiannDrawer)),
        );
        for (final (size, expected) in steps) {
          tester.view.physicalSize = size;
          await tester.pumpAndSettle();
          final at = 'at $size';
          expect(tester.takeException(), isNull, reason: at);
          expect(find.byType(ZodiannDrawer), findsOneWidget, reason: at);
          expect(
            ModalRoute.of(tester.element(find.byType(ZodiannDrawer))),
            same(drawerRoute),
            reason: at,
          );
          final panel = tester.getRect(find.byType(ZodiannDrawer));
          expect(panel.width, closeTo(expected, 1e-4), reason: at);
          expect(panel.height, size.height, reason: at);
          expect(
            hebrew ? panel.right : panel.left,
            closeTo(hebrew ? size.width : 0, 1e-4),
            reason: at,
          );
          expect(_root(tester).canPop(), isTrue, reason: at);
        }
        _root(tester).pop();
        await tester.pumpAndSettle();
        expect(find.byType(ZodiannDrawer), findsNothing);
        expect(_root(tester).canPop(), isFalse);
      });

      testWidgets('a swipe after a resize still follows the finger 1:1 '
          '($lang)', (tester) async {
        await _pumpApp(tester, hebrew: hebrew);
        await _open(tester);
        tester.view.physicalSize = const Size(320, 900);
        await tester.pumpAndSettle();

        final dir = hebrew ? 1.0 : -1.0; // toward the start edge
        double edge() {
          final panel = tester.getRect(find.byType(ZodiannDrawer));
          return hebrew ? panel.right : panel.left;
        }

        final gesture = await tester.startGesture(
          tester.getCenter(find.byType(ZodiannDrawer)),
        );
        await gesture.moveBy(Offset(dir * (kTouchSlop + 12), 0));
        await tester.pump();
        final before = edge();
        await gesture.moveBy(Offset(dir * 100, 0));
        await tester.pump();
        // Dividing by 320 on a 275.2 panel would move it 86, not 100.
        expect(edge() - before, closeTo(dir * 100, 1e-6));
        await gesture.cancel();
        await tester.pumpAndSettle();
      });
    }
  });
}
