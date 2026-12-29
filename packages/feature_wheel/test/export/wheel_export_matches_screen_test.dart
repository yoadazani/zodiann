// ZOD-XLS-015, criterion 1: the exported wheel is the screen's wheel. The live
// screen at a tablet width and the export view draw the same canvas, so its
// pixels are the same (the export differs from the screen only around it).
import 'dart:typed_data';

import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/fake_port.dart';
import '../support/screen_harness.dart';
import '../support/test_moment.dart';

Future<Uint8List> _canvasPixels(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find
        .descendant(
          of: find.byType(WheelCanvas),
          matching: find.byType(RepaintBoundary),
        )
        .first,
  );
  final image = (await tester.runAsync(boundary.toImage))!;
  final data = (await tester.runAsync(image.toByteData))!;
  image.dispose();
  return data.buffer.asUint8List();
}

void main() {
  testWidgets('the exported canvas has the live screen\'s pixels', (
    tester,
  ) async {
    // A tablet width: the live stage is as wide as the export's (680).
    await pumpWheelScreen(tester, size: const Size(1099, 1600));
    final live = await _canvasPixels(tester);
    final liveSize = tester.getSize(find.byType(WheelCanvas));
    await tester.pumpWidget(const SizedBox());

    tester.view.physicalSize = const Size(1200, 1600);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          wheelClockProvider.overrideWithValue(() => testMoment),
          wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(120)),
          wheelEphemerisProvider.overrideWithValue(FakePort()),
        ],
        child: MaterialApp(
          theme: ZodiannTheme.graphite,
          localizationsDelegates: const [
            ZodiannLocalizations.delegate,
            ...GlobalMaterialLocalizations.delegates,
          ],
          supportedLocales: ZodiannLocalizations.supportedLocales,
          home: const Material(
            child: Align(
              alignment: Alignment.topLeft,
              child: WheelExportView(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    final exported = await _canvasPixels(tester);
    expect(tester.getSize(find.byType(WheelCanvas)), liveSize);
    expect(exported, live);
  });
}
