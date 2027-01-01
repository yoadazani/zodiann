// ZOD-XLS-015: the image items of the Export menus on the Square and the Wheel
// screens, the theme dialog they open, and what they ask the renderer for.
import 'dart:typed_data';

import 'package:astro_core/astro_core.dart';
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/export/export_delivery.dart';
import 'package:astro_mobile/src/export/image/image_export_renderer.dart';
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/theme/theme_mode_provider.dart';
import 'package:feature_square/feature_square.dart'
    show squareClockProvider, squareTimeZoneProvider;
import 'package:feature_wheel/feature_wheel.dart'
    show wheelClockProvider, wheelEphemerisProvider, wheelTimeZoneProvider;
import 'package:flutter/widgets.dart' show Locale, Size;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart' show MenuItemButton, ThemeMode;
import 'package:shared_export_xlsx/shared_export_xlsx.dart'
    show ExportImageTheme, ImageExportFormat;
import 'package:shared_ui/shared_ui.dart';

import '../support/stub_router.dart';

final _now = DateTime.utc(2026, 12, 29, 7, 5);

class _Port implements EphemerisPort {
  @override
  UtcRange get coveredRange => UtcRange(DateTime.utc(1800), DateTime.utc(2400));

  @override
  EphemerisResult position(Body body, DateTime utc) =>
      EphemerisSuccess(EclipticPosition(longitude: 0, speed: 1));

  @override
  EclipticPosition meanAscendingNode(DateTime utc) =>
      throw UnimplementedError();
}

class _Delivery implements ExportDelivery {
  final saved = <ExportFile>[];

  @override
  Future<ExportSaveOutcome> save(ExportFile file) async {
    saved.add(file);
    return ExportSaveOutcome.saved;
  }

  @override
  Future<ExportShareOutcome> share(ExportFile file) async =>
      ExportShareOutcome.shared;
}

typedef _Call = ({
  ImageExportTarget target,
  ExportImageTheme theme,
  ImageExportFormat format,
});

class _Renders {
  final calls = <_Call>[];

  Future<Uint8List> call({
    required ImageExportTarget target,
    required ExportImageTheme theme,
    required ImageExportFormat format,
    required ProviderContainer container,
    required Locale locale,
    required view,
  }) async {
    calls.add((target: target, theme: theme, format: format));
    return Uint8List.fromList([1, 2, 3]);
  }
}

Future<(_Renders, _Delivery)> _pump(
  WidgetTester tester,
  AppRoute route, {
  double width = 1440,
  ThemeMode themeMode = ThemeMode.dark,
}) async {
  final renders = _Renders();
  final delivery = _Delivery();
  tester.view
    ..physicalSize = Size(width, 900)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        stubRouter,
        initialThemeModeProvider.overrideWithValue(themeMode),
        wheelClockProvider.overrideWithValue(() => _now),
        wheelEphemerisProvider.overrideWithValue(_Port()),
        wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(120)),
        squareClockProvider.overrideWithValue(() => _now),
        squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(120)),
        imageRendererProvider.overrideWithValue(renders.call),
        exportDeliveryProvider.overrideWithValue(delivery),
      ],
      child: const ZodiannApp(),
    ),
  );
  await tester.pumpAndSettle();
  GoRouter.of(tester.element(find.byType(ZodiannTopBar))).go(route.path);
  await tester.pumpAndSettle();
  return (renders, delivery);
}

Finder _action(String label) => find.widgetWithText(ZodiannButton, label);

/// The dialog's own Export button (the Wheel's top-bar action has the same text).
Finder _dialogExport() => find.descendant(
  of: find.byType(ZodiannDialog),
  matching: find.widgetWithText(ZodiannButton, 'Export'),
);

Finder _item(String label) => find.descendant(
  of: find.byType(MenuItemButton),
  matching: find.text(label),
);

Future<void> _openMenu(WidgetTester tester, Finder action) async {
  await tester.tap(action);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('the Square menu lists the three items in order', (tester) async {
    await _pump(tester, AppRoute.square);
    await _openMenu(tester, _action('Export to Excel'));
    final labels = ['Export to Excel', 'Export image (PNG)', 'Export as PDF'];
    final tops = [for (final l in labels) tester.getTopLeft(_item(l)).dy];
    expect(tops, [...tops]..sort());
    expect(tops.toSet(), hasLength(3));
  });

  testWidgets('the Square PNG item asks for the theme, then renders', (
    tester,
  ) async {
    final (renders, delivery) = await _pump(tester, AppRoute.square);
    await _openMenu(tester, _action('Export to Excel'));
    await tester.tap(_item('Export image (PNG)'));
    await tester.pumpAndSettle();
    expect(find.text('Export theme'), findsWidgets);
    // The app is dark, so the dialog opens on Dark; the user picks Light.
    await tester.tap(find.text('Light'));
    await tester.pumpAndSettle();
    await tester.tap(_dialogExport());
    await tester.pumpAndSettle();
    expect(renders.calls, [
      (
        target: ImageExportTarget.square,
        theme: ExportImageTheme.light,
        format: ImageExportFormat.png,
      ),
    ]);
    expect(delivery.saved.single.name, endsWith('_light.png'));
  });

  testWidgets('Cancel in the dialog exports nothing and shows no toast', (
    tester,
  ) async {
    final (renders, delivery) = await _pump(tester, AppRoute.square);
    await _openMenu(tester, _action('Export to Excel'));
    await tester.tap(_item('Export as PDF'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(renders.calls, isEmpty);
    expect(delivery.saved, isEmpty);
    expect(find.textContaining('Preparing'), findsNothing);
    expect(find.textContaining('Saved'), findsNothing);
  });

  testWidgets('the Wheel has an Export action with the two image items', (
    tester,
  ) async {
    final (renders, delivery) = await _pump(tester, AppRoute.wheel);
    expect(_action('Save'), findsNothing);
    await _openMenu(tester, _action('Export'));
    expect(_item('Export image (PNG)'), findsOneWidget);
    expect(_item('Export as PDF'), findsOneWidget);
    expect(_item('Export to Excel'), findsNothing);
    expect(_item('Export cell list (CSV)'), findsNothing);
    expect(_item('Export cell list (Excel)'), findsNothing);
    await tester.tap(_item('Export as PDF'));
    await tester.pumpAndSettle();
    await tester.tap(_dialogExport());
    await tester.pumpAndSettle();
    expect(renders.calls.single.target, ImageExportTarget.wheel);
    expect(renders.calls.single.format, ImageExportFormat.pdf);
    expect(renders.calls.single.theme, ExportImageTheme.dark);
    expect(delivery.saved.single.name, startsWith('gann-zodiac-wheel_'));
    expect(delivery.saved.single.name, endsWith('_dark.pdf'));
  });

  testWidgets('a light app opens the dialog on Light', (tester) async {
    final (renders, _) = await _pump(
      tester,
      AppRoute.wheel,
      themeMode: ThemeMode.light,
    );
    await _openMenu(tester, _action('Export'));
    await tester.tap(_item('Export image (PNG)'));
    await tester.pumpAndSettle();
    await tester.tap(_dialogExport());
    await tester.pumpAndSettle();
    expect(renders.calls.single.theme, ExportImageTheme.light);
  });

  testWidgets('the other screens have no Export action', (tester) async {
    await _pump(tester, AppRoute.settings);
    expect(_action('Export'), findsNothing);
    expect(_action('Export to Excel'), findsNothing);
  });

  testWidgets(
    'Hebrew: the Excel, PNG and PDF labels are isolated (ZOD-L10-006)',
    (tester) async {
      tester.platformDispatcher.localesTestValue = [const Locale('he')];
      addTearDown(tester.platformDispatcher.clearLocalesTestValue);
      await _pump(tester, AppRoute.square);
      final l = lookupZodiannLocalizations(const Locale('he'));
      await _openMenu(tester, _action(l.actionExportXlsx));
      String i(String run) => '\u2066$run\u2069';
      expect(_item('ייצוא ל-${i('Excel')}'), findsOneWidget);
      expect(_item('ייצוא תמונה (${i('PNG')})'), findsOneWidget);
      expect(_item('ייצוא כ-${i('PDF')}'), findsOneWidget);
    },
  );
}
