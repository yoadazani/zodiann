import 'dart:io';

import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:astro_core/astro_core.dart' show Body;
import 'package:feature_wheel/src/notices/wheel_notice_banner.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/fake_port.dart';
import '../support/repo_root.dart';
import '../support/screen_harness.dart';
import '../support/test_moment.dart';

Future<void> _pumpExport(
  WidgetTester tester, {
  ThemeData? theme,
  Locale locale = const Locale('en'),
  FakePort? port,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1200, 1600);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        wheelClockProvider.overrideWithValue(() => testMoment),
        wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
        wheelEphemerisProvider.overrideWithValue(port ?? FakePort()),
      ],
      child: MaterialApp(
        theme: theme ?? ZodiannTheme.porcelain,
        locale: locale,
        localizationsDelegates: const [
          ZodiannLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: ZodiannLocalizations.supportedLocales,
        builder: (context, child) => Theme(
          data: withZodiannScript(
            Theme.of(context),
            ZodiannScript.forLocale(Localizations.localeOf(context)),
          ),
          child: child!,
        ),
        home: const Material(
          child: SingleChildScrollView(
            child: Align(
              alignment: Alignment.topLeft,
              child: WheelExportView(),
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('has nothing interactive', (tester) async {
    await _pumpExport(tester);
    final view = find.byType(WheelExportView);
    expect(find.byType(WheelDragSurface), findsNothing);
    expect(
      find.descendant(of: view, matching: find.byType(RawGestureDetector)),
      findsNothing,
    );
    expect(
      find.descendant(of: view, matching: find.byType(Focus)),
      findsNothing,
    );
    expect(
      find.descendant(of: view, matching: find.byType(Listener)),
      findsNothing,
    );
    expect(find.byType(WheelDragModeBar), findsNothing);
    expect(find.byType(WheelNoticeBanner), findsNothing);
    expect(find.byType(WheelCanvas), findsOneWidget);
  });

  testWidgets('a default WheelDrawing is still interactive', (tester) async {
    await pumpWheelScreen(tester);
    expect(find.byType(WheelDragSurface), findsOneWidget);
  });

  testWidgets('shows the readout of the same positions as WheelScreen', (
    tester,
  ) async {
    await _pumpExport(tester);
    final exported = tester
        .widget<WheelReadoutPanel>(find.byType(WheelReadoutPanel))
        .longitudes;
    expect(exported, isNotEmpty);
    await tester.pumpWidget(const SizedBox());
    await pumpWheelScreen(tester);
    final live = tester
        .widget<WheelReadoutPanel>(find.byType(WheelReadoutPanel))
        .longitudes;
    expect(exported, live);
  });

  testWidgets('keeps the drawing\'s failed-body line', (tester) async {
    await _pumpExport(tester, port: FakePort(failing: {Body.mars}));
    expect(find.byType(WheelCanvas), findsOneWidget);
    expect(find.textContaining('Mars'), findsWidgets);
  });

  testWidgets('is 1080 wide on the theme\'s surface', (tester) async {
    for (final theme in [ZodiannTheme.graphite, ZodiannTheme.porcelain]) {
      await _pumpExport(tester, theme: theme);
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(WheelExportView)).width, 1080);
      final surfaces = theme.extension<ZodiannSurfaces>()!;
      final box = tester.widget<ColoredBox>(
        find.byKey(const Key('wheel-export-surface')),
      );
      expect(box.color, surfaces.surface);
    }
  });

  testWidgets('draws the compact wheel, whatever the live width', (
    tester,
  ) async {
    await _pumpExport(tester);
    final canvas = tester.widget<WheelCanvas>(find.byType(WheelCanvas));
    expect(canvas.proportions, WheelProportions.compact);
  });

  test('the export view names no colour of its own', () {
    final source = File(
      '${repoRoot().path}/packages/feature_wheel/lib/src/export/wheel_export_view.dart',
    ).readAsStringSync();
    expect(source, isNot(contains('Color(0x')));
    expect(source, isNot(contains('Colors.')));
  });
}
