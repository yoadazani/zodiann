import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_port.dart';

import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;

Future<void> pumpBar(
  WidgetTester tester, {
  Size size = const Size(1200, 800),
  Locale locale = const Locale('en'),
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        wheelEphemerisProvider.overrideWithValue(sunAtZeroPort()),
        wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
      ],
      child: MaterialApp(
        theme: ZodiannTheme.porcelain,
        darkTheme: ZodiannTheme.graphite,
        themeMode: ThemeMode.dark,
        locale: locale,
        localizationsDelegates: const [
          ZodiannLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: ZodiannLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: Theme(
            data: withZodiannScript(
              Theme.of(context),
              ZodiannScript.forLocale(Localizations.localeOf(context)),
            ),
            child: child!,
          ),
        ),
        home: const Material(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [WheelDragModeBar()],
          ),
        ),
      ),
    ),
  );
}

WheelDragMode modeOf(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(WheelDragModeBar)))
        .read(wheelStateProvider)
        .dragMode;

const rotateHint = 'Drag to turn the wheel. Time stays fixed.';
const changeHint =
    'Drag counterclockwise to move time forward, one degree per day.';

void main() {
  testWidgets('shows Rotate wheel selected with the rotate hint', (
    tester,
  ) async {
    await pumpBar(tester);
    expect(find.text('Rotate wheel'), findsOneWidget);
    expect(find.text('Change date'), findsOneWidget);
    expect(find.text(rotateHint), findsOneWidget);
    expect(find.text(changeHint), findsNothing);
    expect(modeOf(tester), WheelDragMode.rotateWheel);
  });

  testWidgets('tapping Change date switches the mode and the hint, and back', (
    tester,
  ) async {
    await pumpBar(tester);
    await tester.tap(find.text('Change date'));
    await tester.pumpAndSettle();
    expect(modeOf(tester), WheelDragMode.changeDate);
    expect(find.text(changeHint), findsOneWidget);
    expect(find.text(rotateHint), findsNothing);
    await tester.tap(find.text('Rotate wheel'));
    await tester.pumpAndSettle();
    expect(modeOf(tester), WheelDragMode.rotateWheel);
    expect(find.text(rotateHint), findsOneWidget);
  });

  testWidgets('Hebrew copy is the kit\'s and the bar mirrors', (tester) async {
    await pumpBar(tester, locale: const Locale('he'));
    expect(find.text('סיבוב הגלגל'), findsOneWidget);
    expect(find.text('שינוי תאריך'), findsOneWidget);
    expect(
      find.text('גוררים כדי לסובב את הגלגל. הזמן לא משתנה.'),
      findsOneWidget,
    );
    // The first segment sits at the right in RTL.
    expect(
      tester.getCenter(find.text('סיבוב הגלגל')).dx,
      greaterThan(tester.getCenter(find.text('שינוי תאריך')).dx),
    );
    await tester.tap(find.text('שינוי תאריך'));
    await tester.pumpAndSettle();
    expect(
      find.text('גרירה נגד כיוון השעון מקדמת את הזמן, מעלה ליום.'),
      findsOneWidget,
    );
  });

  testWidgets('segments and hint are in the semantics tree', (tester) async {
    final handle = tester.ensureSemantics();
    await pumpBar(tester);
    expect(find.bySemanticsLabel(RegExp('Rotate wheel')), findsWidgets);
    expect(find.bySemanticsLabel(RegExp('Change date')), findsWidgets);
    expect(find.bySemanticsLabel(rotateHint), findsOneWidget);
    handle.dispose();
  });

  for (final locale in [const Locale('en'), const Locale('he')]) {
    testWidgets('fits 320 px at text scale 2.0 without overflow: $locale', (
      tester,
    ) async {
      await pumpBar(
        tester,
        size: const Size(320, 800),
        locale: locale,
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      final box = tester.getRect(find.byType(WheelDragModeBar));
      expect(box.width, lessThanOrEqualTo(320));
      final hint = tester.getRect(
        find.byWidgetPredicate(
          (w) =>
              w is Text &&
              (w.data == rotateHint ||
                  w.data == 'גוררים כדי לסובב את הגלגל. הזמן לא משתנה.'),
        ),
      );
      expect(hint.right, lessThanOrEqualTo(320));
      expect(hint.left, greaterThanOrEqualTo(0));
    });
  }

  testWidgets('the hint is 12 px regular in text-2', (tester) async {
    await pumpBar(tester);
    final text = tester.widget<Text>(find.text(rotateHint));
    final theme = Theme.of(tester.element(find.text(rotateHint)));
    expect(text.style!.fontSize, 12);
    expect(text.style!.fontWeight, FontWeight.w400);
    expect(text.style!.color, theme.extension<ZodiannSurfaces>()!.text2);
  });
}
