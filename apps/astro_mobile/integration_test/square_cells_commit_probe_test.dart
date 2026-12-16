// ZOD-NFR-003: why the typed count of the Cells field was not applied on the
// phone. Prints the state after each step; judges nothing. Profile build only.
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/bootstrap.dart';
import 'package:feature_square/feature_square.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shared_storage/shared_storage.dart';

import 'support/full_load.dart';
import 'support/square_load.dart';

void _print(String line) {
  // ignore: avoid_print
  print(line);
}

String _state(WidgetTester tester, String step) {
  final edit = tester.widget<EditableText>(cellsField());
  return 'PROBE $step side=${readSquareInputs(tester).side} '
      'text=${edit.controller.text} focus=${edit.focusNode.hasFocus} '
      'primary=${FocusManager.instance.primaryFocus?.debugLabel} '
      'enabled=${!edit.readOnly}';
}

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('the Cells field on the phone', semanticsEnabled: false, (
    tester,
  ) async {
    final base = await bootstrapOverrides(
      store: PrefsSettingsStore(SharedPreferencesAsync()),
      deviceLocales: tester.binding.platformDispatcher.locales,
      ephemeris: fullLoadDependencies(),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: squareOverrides(base: base),
        child: const ZodiannApp(),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    for (final variant in ['summary tap', 'done action', 'blank tap']) {
      await setUpSquare(
        tester,
        mode: SquareMode.numbers,
        side: 17,
        customSize: true,
      );
      final field = await bringIntoView(tester, cellsField());
      _print(_state(tester, '$variant 0 start'));
      await tester.tapAt(field);
      await tester.pump(const Duration(milliseconds: 300));
      _print(_state(tester, '$variant 1 field tapped'));
      typeInto(tester, cellsField(), '3721');
      await tester.pump();
      _print(_state(tester, '$variant 2 typed'));
      switch (variant) {
        case 'summary tap':
          final point = await bringIntoView(
            tester,
            find.byType(SquareCellsSummary),
          );
          _print(_state(tester, '$variant 3 summary in view $point'));
          await tester.tapAt(point);
        case 'done action':
          await tester.testTextInput.receiveAction(TextInputAction.done);
        case 'blank tap':
          await tester.tapAt(const Offset(5, 400));
      }
      await tester.pump(const Duration(milliseconds: 500));
      _print(_state(tester, '$variant 4 after'));
    }
    _print('PROBE done');
  });
}
