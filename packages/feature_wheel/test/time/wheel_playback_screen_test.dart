// ZOD-WHL-017: playback seen from the screen: the "under the pointer" readout
// follows it (ZOD-WHL-009 criterion 2), and steps are instant with motion
// reduced or not (NFR-X6, MASTER §12). The date field's behaviour while
// playing is here too.
import 'package:astro_core/astro_core.dart' show SupportedDateRange;
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/drag_harness.dart' show readoutText;
import '../support/fake_port.dart';
import '../support/load_wheel_fonts.dart';
import '../support/test_moment.dart';
import '../support/transport_harness.dart';

const _tick = WheelController.playbackInterval;
const _day = Duration(hours: 24);

/// The wheel screen, the transport row and the readout fed with the positions
/// at the state's moment.
Future<void> _pumpScreen(
  WidgetTester tester, {
  required bool reducedMotion,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1440, 2000);
  addTearDown(tester.view.reset);
  final port = FakePort();
  await tester.pumpWidget(
    ProviderScope(
      key: UniqueKey(),
      overrides: [
        wheelClockProvider.overrideWithValue(() => testMoment),
        wheelTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(120)),
        wheelEphemerisProvider.overrideWithValue(port),
      ],
      child: MaterialApp(
        theme: ZodiannTheme.porcelain,
        localizationsDelegates: const [
          ZodiannLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: ZodiannLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(disableAnimations: reducedMotion),
          child: child!,
        ),
        home: Material(
          child: Column(
            children: [
              const SizedBox.square(dimension: 600, child: WheelDrawing()),
              const SizedBox(width: 428, child: WheelTransportRow()),
              Consumer(
                builder: (context, ref, _) => UnderPointerReadout(
                  longitudes: wheelLongitudes(
                    computeWheelPositions(
                      port,
                      ref.watch(wheelStateProvider.select((s) => s.moment)),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  // These tests assume the pointer starts at 0, not at the Sun the state opens
  // on (ZOD-WHL-023).
  _controller(tester).setPointerLongitude(0);
  await tester.pump();
}

WheelController _controller(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(WheelTransportRow)))
        .read(wheelStateProvider.notifier);

TextEditingController _field(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText)).controller;

bool _fieldFocused(WidgetTester tester) =>
    tester.widget<EditableText>(find.byType(EditableText)).focusNode.hasFocus;

Future<void> _focusField(WidgetTester tester) async {
  await tester.tap(find.byType(EditableText));
  await tester.pump();
  expect(_fieldFocused(tester), isTrue);
}

String _shown(DateTime moment) => formatWheelMoment(
  moment,
  FixedOffsetTimeZone(120),
  rule: const DateFormatRule(hebrew: false),
);

void main() {
  setUpAll(loadWheelMediumFonts);

  testWidgets('the readout changes during playback', (tester) async {
    await _pumpScreen(tester, reducedMotion: false);
    expect(readoutText(tester), contains('Jupiter'));
    final before = readoutText(tester);
    _controller(tester).play();
    await tester.pump(_tick);
    await tester.pump();
    expect(readoutText(tester), isNot(before));
    expect(readoutText(tester), isNot(contains('Jupiter')));
    _controller(tester).pause();
  });

  for (final reducedMotion in [false, true]) {
    testWidgets('each tick is one step with no animation, reduced motion '
        '$reducedMotion', (tester) async {
      await _pumpScreen(tester, reducedMotion: reducedMotion);
      _controller(tester).play();
      await tester.pump();
      for (var i = 1; i <= 3; i++) {
        await tester.pump(_tick);
        await tester.pump();
        expect(transportState(tester).moment, testMoment.add(_day * i));
        expect(tester.hasRunningAnimations, isFalse, reason: 'tick $i');
      }
      _controller(tester).pause();
    });
  }

  group('the date field while playing', () {
    testWidgets('an unfocused field follows each tick', (tester) async {
      await pumpTransport(tester);
      _controller(tester).play();
      await tester.pump(_tick);
      expect(_field(tester).text, '10/11/2026 12:00');
      await tester.pump(_tick);
      expect(_field(tester).text, '11/11/2026 12:00');
      _controller(tester).pause();
    });

    testWidgets('a focused field keeps its text and cursor, and leaving it '
        'does not go back in time', (tester) async {
      await pumpTransport(tester);
      await _focusField(tester);
      const cursor = TextSelection.collapsed(offset: 5);
      _field(tester).selection = cursor;
      _controller(tester).play();
      for (var i = 0; i < 3; i++) {
        await tester.pump(_tick);
      }
      expect(transportState(tester).moment, testMoment.add(_day * 3));
      expect(_field(tester).text, '09/11/2026 12:00');
      expect(_field(tester).selection, cursor);

      FocusManager.instance.primaryFocus!.unfocus();
      await tester.pump();
      expect(transportState(tester).moment, testMoment.add(_day * 3));
      expect(_field(tester).text, '12/11/2026 12:00');
      _controller(tester).pause();
    });

    testWidgets('typed text stays, and submitting it plays on from there', (
      tester,
    ) async {
      await pumpTransport(tester);
      _controller(tester).play();
      await _focusField(tester);
      await tester.enterText(find.byType(EditableText), '15/03/2027 08:00');
      await tester.pump(_tick);
      await tester.pump(_tick);
      expect(_field(tester).text, '15/03/2027 08:00');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(transportState(tester).moment, DateTime.utc(2027, 3, 15, 6));
      await tester.pump(_tick);
      expect(transportState(tester).moment, DateTime.utc(2027, 3, 16, 6));
      _controller(tester).pause();
    });

    testWidgets('a focused, untouched field catches up when playback stops at '
        'the range edge', (tester) async {
      await pumpTransport(
        tester,
        initial: SupportedDateRange.end.subtract(_day),
      );
      await _focusField(tester);
      _controller(tester).play();
      await tester.pump(_tick);
      await tester.pump();
      expect(transportState(tester).playing, isFalse);
      expect(_fieldFocused(tester), isTrue);
      expect(_field(tester).text, _shown(SupportedDateRange.end));
    });

    testWidgets('typed text stays when playback stops at the range edge', (
      tester,
    ) async {
      await pumpTransport(
        tester,
        initial: SupportedDateRange.end.subtract(_day),
      );
      await _focusField(tester);
      await tester.enterText(find.byType(EditableText), '10/1');
      _controller(tester).play();
      await tester.pump(_tick);
      await tester.pump();
      expect(transportState(tester).playing, isFalse);
      expect(_field(tester).text, '10/1');
    });
  });
}
