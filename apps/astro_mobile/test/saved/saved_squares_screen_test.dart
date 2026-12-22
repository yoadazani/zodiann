// ZOD-DAT-001: the Saved squares screen.
import 'dart:async';

import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:astro_mobile/src/saved/saved_square_row.dart';
import 'package:astro_mobile/src/saved/saved_square_thumbnail.dart';
import 'package:astro_mobile/src/saved/saved_squares_route.dart';
import 'package:astro_mobile/src/saved/saved_squares_screen.dart';
import 'package:astro_mobile/src/storage/square_store_provider.dart';
import 'package:feature_square/feature_square.dart' show squareTimeZoneProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';

import '../settings/settings_harness.dart';
import 'fake_square_store.dart';

List<Override> _overrides(SquareStore? store) => [
  squareStoreProvider.overrideWithValue(store),
  squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
];

Future<void> _pump(
  WidgetTester tester,
  SquareStore? store, {
  double width = 1200,
  Locale locale = const Locale('en'),
  double textScale = 1,
  VoidCallback? onSave,
  bool light = false,
}) async {
  await pumpAt(
    tester,
    SavedSquaresScreen(onSave: onSave),
    width: width,
    locale: locale,
    textScale: textScale,
    scroll: false,
    light: light,
    overrides: _overrides(store),
  );
  await tester.pumpAndSettle();
}

FakeSquareStore _store(int n) => FakeSquareStore([
  for (var i = 0; i < n; i++)
    fakeSquare(
      'Square $i',
      mode: i.isEven ? SquareMode.numbers : SquareMode.dates,
      day: 1 + i % 28,
    ),
]);

Finder _text(String t) => find.text(t);

void main() {
  testWidgets('shows the head, the rows in store order and the footer', (
    tester,
  ) async {
    await _pump(tester, _store(3));
    expect(_text('Saved squares'), findsOneWidget);
    expect(_text('3 of 100 saved'), findsOneWidget);
    final save = tester.widget<ZodiannButton>(
      find.widgetWithText(ZodiannButton, 'Save current square'),
    );
    expect(save.variant, ZodiannButtonVariant.primary);
    expect(save.onPressed, isNull);
    expect(find.byType(SavedSquareRow), findsNWidgets(3));
    final ys = [
      for (var i = 0; i < 3; i++) tester.getTopLeft(_text('Square $i')).dy,
    ];
    expect(ys, orderedEquals([...ys]..sort()));
    final en = lookupZodiannLocalizations(const Locale('en'));
    expect(_text(en.drawerOffline), findsOneWidget);
  });

  testWidgets('no store bound shows the empty state', (tester) async {
    await _pump(tester, null);
    expect(_text('0 of 100 saved'), findsOneWidget);
    expect(_text('No saved squares yet'), findsOneWidget);
    expect(
      _text(
        'Build a square, then use Save to keep its mode, anchor and size here.',
      ),
      findsOneWidget,
    );
    expect(find.byType(SavedSquareRow), findsNothing);
    final thumb = find.byType(SavedSquareThumbnail);
    expect(tester.getSize(thumb), const Size(64, 64));
    expect(
      find.widgetWithText(ZodiannButton, 'Open the Square of Nine'),
      findsOneWidget,
    );
  });

  testWidgets('the empty-state button opens the Square screen', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router = GoRouter(
      initialLocation: AppRoute.saved.path,
      routes: [
        GoRoute(
          path: AppRoute.saved.path,
          builder: (_, _) => const SavedSquaresScreen(),
        ),
        GoRoute(
          path: AppRoute.square.path,
          builder: (_, _) => const Text('SQUARE SCREEN'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: _overrides(null),
        child: MaterialApp.router(
          theme: ZodiannTheme.graphite,
          localizationsDelegates: const [
            ZodiannLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: ZodiannLocalizations.supportedLocales,
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(ZodiannButton, 'Open the Square of Nine'),
    );
    await tester.pumpAndSettle();
    expect(find.text('SQUARE SCREEN'), findsOneWidget);
  });

  testWidgets(
    'a failing store shows the error, never the empty state, and retries',
    (tester) async {
      final store = _store(2)
        ..failure = StorageException(StorageFailureKind.unavailable, 'x');
      await _pump(tester, store);
      expect(_text('Saved squares could not be read.'), findsOneWidget);
      expect(find.textContaining('of 100 saved'), findsNothing);
      expect(_text('No saved squares yet'), findsNothing);
      store.failure = null;
      await tester.tap(find.widgetWithText(ZodiannButton, 'Try again'));
      await tester.pumpAndSettle();
      expect(find.byType(SavedSquareRow), findsNWidgets(2));
      expect(_text('Saved squares could not be read.'), findsNothing);
    },
  );

  testWidgets('phone: the head stacks, Save is full width, rows are compact', (
    tester,
  ) async {
    await _pump(tester, _store(2), width: 360);
    final save = tester.getRect(
      find.widgetWithText(ZodiannButton, 'Save current square'),
    );
    final title = tester.getRect(_text('Saved squares'));
    expect(save.top, greaterThan(title.bottom));
    expect(save.width, greaterThan(360 - 2 * 24 - 1));
    for (final row in tester.widgetList<SavedSquareRow>(
      find.byType(SavedSquareRow),
    )) {
      expect(row.compact, isTrue);
    }
  });

  testWidgets('desktop rows are not compact', (tester) async {
    await _pump(tester, _store(1));
    expect(
      tester.widget<SavedSquareRow>(find.byType(SavedSquareRow)).compact,
      isFalse,
    );
  });

  testWidgets('Hebrew: the counter and the mirrored head', (tester) async {
    await _pump(tester, _store(7), locale: const Locale('he'));
    expect(_text('7 מתוך 100 שמורים'), findsOneWidget);
    final title = tester.getCenter(_text('ריבועים שמורים')).dx;
    final save = tester
        .getCenter(find.widgetWithText(ZodiannButton, 'שמירת הריבוע הנוכחי'))
        .dx;
    expect(title, greaterThan(save));
  });

  testWidgets('100 squares render and count', (tester) async {
    await _pump(tester, _store(100), width: 600);
    expect(_text('100 of 100 saved'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('onSave is called by the Save button', (tester) async {
    var saved = 0;
    await _pump(tester, _store(1), onSave: () => saved++);
    await tester.tap(find.widgetWithText(ZodiannButton, 'Save current square'));
    expect(saved, 1);
  });

  for (final locale in [const Locale('en'), const Locale('he')]) {
    for (final width in [360.0, 600.0, 1200.0]) {
      for (final scale in [1.0, 2.0]) {
        testWidgets('layout: ${locale.languageCode} $width x$scale', (
          tester,
        ) async {
          await _pump(
            tester,
            _store(3),
            width: width,
            locale: locale,
            textScale: scale,
          );
          expect(tester.takeException(), isNull);
          for (final e in [
            ...find.byType(ZodiannButton).evaluate(),
            ...find.byType(ZodiannIconButton).evaluate(),
          ]) {
            final r = tester.getRect(find.byWidget(e.widget));
            expect(r.height, greaterThanOrEqualTo(minTarget));
            expect(r.width, greaterThanOrEqualTo(minTarget));
          }
        });
      }
    }
  }

  testWidgets('the real /saved route builds the screen', (tester) async {
    expect(appScreenFor(AppRoute.saved), isA<SavedSquaresRoute>());
  });

  group('the counter is the true stored count (ZOD-DAT-006)', () {
    testWidgets('a damaged row takes a slot: 100 of 100 over 99 rows', (
      tester,
    ) async {
      final store = _store(99)..unreadable = 1;
      await _pump(tester, store);
      expect(_text('100 of 100 saved'), findsOneWidget);
      expect(_text('Square 98'), findsOneWidget);
    });

    testWidgets('a count failure hides the counter, the list still shows', (
      tester,
    ) async {
      final store = _store(2)
        ..countFailure = StorageException(StorageFailureKind.unavailable, 'x');
      await _pump(tester, store);
      expect(find.textContaining('of 100 saved'), findsNothing);
      expect(_text('Square 1'), findsOneWidget);
    });

    testWidgets('while the count is loading nothing is shown, never 0', (
      tester,
    ) async {
      final gate = Completer<void>();
      final store = _store(2)..countGate = gate;
      await pumpAt(
        tester,
        const SavedSquaresScreen(),
        width: 1200,
        scroll: false,
        overrides: _overrides(store),
      );
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('of 100 saved'), findsNothing);
      gate.complete();
      await tester.pumpAndSettle();
      expect(_text('2 of 100 saved'), findsOneWidget);
    });
  });
}
