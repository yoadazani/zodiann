// ZOD-XLS-010: the Export button in the top bar runs the export, is
// non-interactive while it runs, and the toast follows EX-6. The builder and the
// delivery are fakes; the app, the shell and the toast layer are real.
import 'dart:async';
import 'dart:typed_data';

import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/export/export_controller.dart';
import 'package:astro_mobile/src/export/export_delivery.dart';
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/stub_router.dart';

class _Delivery implements ExportDelivery {
  final saved = <ExportFile>[];
  final shared = <ExportFile>[];

  @override
  Future<ExportSaveOutcome> save(ExportFile file) async {
    saved.add(file);
    return ExportSaveOutcome.saved;
  }

  @override
  Future<ExportShareOutcome> share(ExportFile file) async {
    shared.add(file);
    return ExportShareOutcome.shared;
  }
}

Future<void> _pump(
  WidgetTester tester, {
  required Completer<Uint8List> gate,
  required _Delivery delivery,
  double width = 1440,
}) async {
  tester.view
    ..physicalSize = Size(width, 900)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        stubRouter,
        exportBuilderProvider.overrideWithValue(
          (input, {required exportedAt, required text}) => gate.future,
        ),
        exportDeliveryProvider.overrideWithValue(delivery),
      ],
      child: const ZodiannApp(),
    ),
  );
  await tester.pumpAndSettle();
  GoRouter.of(tester.element(find.byType(ZodiannTopBar)))
      .go(AppRoute.square.path);
  await tester.pumpAndSettle();
}

Finder _export() => find.widgetWithText(ZodiannButton, 'Export to Excel');

/// The menu item that runs the Excel export (the menu of ZOD-XLS-014; the
/// action's own label is the same text, so the item is found by its type).
Finder _menuItem(String label) => find.descendant(
  of: find.byType(MenuItemButton),
  matching: find.text(label),
);

/// Opens the Export menu from [button] and chooses the Excel item.
Future<void> _startExport(WidgetTester tester, {Finder? button}) async {
  await tester.tap(button ?? _export());
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(_menuItem('Export to Excel'));
  // The menu closes; the export has started by the time it is gone.
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

/// Frames pass without waiting for the indeterminate bar's endless ticker.
Future<void> _frames(WidgetTester tester) =>
    tester.pump(const Duration(milliseconds: 100));

void main() {
  testWidgets('the Export menu has the Excel workbook first, then the images, '
      'and no CSV or cell-list item', (tester) async {
    await _pump(tester, gate: Completer(), delivery: _Delivery());
    expect(_menuItem('Export to Excel'), findsNothing);
    await tester.tap(_export());
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final order = [
      for (final w in tester.widgetList<MenuItemButton>(
        find.byType(MenuItemButton),
      ))
        ((w.child! as Text).data!),
    ];
    expect(order, ['Export to Excel', 'Export image (PNG)', 'Export as PDF']);
    expect(order.where((s) => s.contains('CSV')), isEmpty);
    expect(order.where((s) => s.contains('cell list')), isEmpty);
    // Opening the menu starts no export.
    expect(find.textContaining('Preparing'), findsNothing);
  });

  test('the Excel menu label is the decided English and Hebrew text', () {
    final en = lookupZodiannLocalizations(const Locale('en'));
    final he = lookupZodiannLocalizations(const Locale('he'));
    expect(en.actionExportMenuXlsx, 'Export to Excel');
    expect(he.actionExportMenuXlsx, 'ייצוא ל-Excel');
  });

  testWidgets('Export is enabled on the Square route', (tester) async {
    await _pump(tester, gate: Completer(), delivery: _Delivery());
    expect(tester.widget<ZodiannButton>(_export()).onPressed, isNotNull);
  });

  testWidgets('tapping Export shows preparing and disables the button', (
    tester,
  ) async {
    final gate = Completer<Uint8List>();
    final delivery = _Delivery();
    await _pump(tester, gate: gate, delivery: delivery);
    await _startExport(tester);
    await _frames(tester);
    expect(
      find.textContaining('Preparing gann-square-of-nine_'),
      findsOneWidget,
    );
    expect(tester.widget<ZodiannButton>(_export()).onPressed, isNull);
    // A second tap on the disabled button starts nothing.
    await tester.tap(_export(), warnIfMissed: false);
    await _frames(tester);
    expect(find.textContaining('Preparing'), findsOneWidget);
    gate.complete(Uint8List.fromList([0x50, 0x4B]));
    await _frames(tester);
    await _frames(tester);
    expect(delivery.saved, hasLength(1));
  });

  testWidgets('after the export the saved toast shows and Export is enabled', (
    tester,
  ) async {
    final gate = Completer<Uint8List>();
    await _pump(tester, gate: gate, delivery: _Delivery());
    await _startExport(tester);
    await _frames(tester);
    gate.complete(Uint8List.fromList([1]));
    await tester.pumpAndSettle();
    expect(find.textContaining('Saved gann-square-of-nine_'), findsOneWidget);
    expect(find.text('Share'), findsOneWidget);
    expect(tester.widget<ZodiannButton>(_export()).onPressed, isNotNull);
  });

  testWidgets('a failing build shows the error toast and frees the button', (
    tester,
  ) async {
    final gate = Completer<Uint8List>();
    await _pump(tester, gate: gate, delivery: _Delivery());
    await _startExport(tester);
    await _frames(tester);
    gate.completeError(StateError('boom'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Export failed:'), findsOneWidget);
    expect(tester.widget<ZodiannButton>(_export()).onPressed, isNotNull);
    tester.takeException();
  });

  testWidgets('Share on the saved toast offers the file', (tester) async {
    final gate = Completer<Uint8List>();
    final delivery = _Delivery();
    await _pump(tester, gate: gate, delivery: delivery);
    await _startExport(tester);
    await _frames(tester);
    gate.complete(Uint8List.fromList([1]));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();
    expect(delivery.shared.single.name, delivery.saved.single.name);
  });

  test('every export menu label is short enough for a phone menu', () {
    // The widget-test font cannot measure text, so the guard is the length;
    // the width on a real phone is checked by integration_test/export_menu_test.
    for (final code in ['en', 'he']) {
      final l = lookupZodiannLocalizations(Locale(code));
      for (final label in [
        l.actionExportMenuXlsx,
        l.actionExportMenuImagePng,
        l.actionExportMenuPdf,
        l.crossingsExportXlsx,
      ]) {
        expect(label.length, lessThanOrEqualTo(36), reason: '$code: $label');
      }
    }
  });

  testWidgets('the phone bar has a working Export icon button', (tester) async {
    final gate = Completer<Uint8List>();
    final delivery = _Delivery();
    await _pump(tester, gate: gate, delivery: delivery, width: 390);
    await _startExport(
      tester,
      button: find.bySemanticsLabel('Export to Excel'),
    );
    await _frames(tester);
    expect(find.textContaining('Preparing'), findsOneWidget);
    gate.complete(Uint8List.fromList([1]));
    await tester.pumpAndSettle();
    expect(delivery.saved, hasLength(1));
  });
}
