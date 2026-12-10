import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;
import 'package:material_ui/material_ui.dart';

import '../support/fake_zone.dart';
import '../support/time_harness.dart';

// Left-to-right isolate and pop (U+2066, U+2069) around the Latin runs.
final String _lri = String.fromCharCode(0x2066);
final String _pdi = String.fromCharCode(0x2069);
String _ltr(String text) => '$_lri$text$_pdi';
// The word joiner (U+2060) the label puts after each slash in a zone name.
final String _wj = String.fromCharCode(0x2060);

void main() {
  testWidgets('names the device zone and the offset at the shown moment', (
    tester,
  ) async {
    await pumpTimePanel(tester);
    expect(
      find.text(
        'Device time, ${_ltr('Asia/${_wj}Jerusalem')} (${_ltr('UTC+2')})',
      ),
      findsOneWidget,
    );
  });

  testWidgets('the offset follows daylight saving at the shown moment', (
    tester,
  ) async {
    await pumpTimePanel(tester, zone: RuleZone.israel2026());
    expect(find.textContaining('UTC+2'), findsOneWidget);
    containerOf(tester)
        .read(wheelStateProvider.notifier)
        .setMoment(DateTime.utc(2026, 7, 1, 10));
    await tester.pump();
    expect(find.textContaining('UTC+3'), findsOneWidget);
  });

  testWidgets('is not hard-coded: another zone shows its own name and '
      'offset', (tester) async {
    await pumpTimePanel(
      tester,
      zone: FixedOffsetTimeZone(-300),
      zoneName: 'America/New_York',
    );
    expect(find.textContaining('America/${_wj}New_York'), findsOneWidget);
    expect(find.textContaining('UTC-5'), findsOneWidget);
    expect(find.textContaining('Jerusalem'), findsNothing);
  });

  testWidgets('without a zone name it shows the offset alone', (tester) async {
    await pumpTimePanel(tester, zoneName: null);
    expect(find.text('Device time (${_ltr('UTC+2')})'), findsOneWidget);
  });

  testWidgets('Hebrew: the Latin runs are isolated left to right', (
    tester,
  ) async {
    await pumpTimePanel(tester, locale: const Locale('he'));
    expect(
      find.text(
        'שעון המכשיר, ${_ltr('Asia/${_wj}Jerusalem')} (${_ltr('UTC+2')})',
      ),
      findsOneWidget,
    );
  });
}
