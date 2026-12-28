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
          (input, {required exportedAt}) => gate.future,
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

/// Frames pass without waiting for the indeterminate bar's endless ticker.
Future<void> _frames(WidgetTester tester) =>
    tester.pump(const Duration(milliseconds: 100));

void main() {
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
    await tester.tap(_export());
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
    await tester.tap(_export());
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
    await tester.tap(_export());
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
    await tester.tap(_export());
    await _frames(tester);
    gate.complete(Uint8List.fromList([1]));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Share'));
    await tester.pumpAndSettle();
    expect(delivery.shared.single.name, delivery.saved.single.name);
  });

  testWidgets('the phone bar has a working Export icon button', (tester) async {
    final gate = Completer<Uint8List>();
    final delivery = _Delivery();
    await _pump(tester, gate: gate, delivery: delivery, width: 390);
    await tester.tap(find.bySemanticsLabel('Export to Excel'));
    await _frames(tester);
    expect(find.textContaining('Preparing'), findsOneWidget);
    gate.complete(Uint8List.fromList([1]));
    await tester.pumpAndSettle();
    expect(delivery.saved, hasLength(1));
  });
}
