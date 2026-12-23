// ZOD-DAT-007: the saved form of the last screen and its state (D3).
import 'dart:convert';

import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/restore/last_state_codec.dart';
import 'package:feature_square/feature_square.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show OffsetDateTime, SquareMode;

WheelState _wheel() => WheelState(
  moment: DateTime.utc(2024, 3, 9, 14, 30),
  dragMode: WheelDragMode.changeDate,
  step: WheelStep.week,
  playing: true,
  pointerLongitude: 123,
);

SquareState _square() => SquareState(
  anchor: OffsetDateTime(DateTime.utc(2025, 3, 2, 4, 30), 330),
  mode: SquareMode.datetime,
  size: 21,
  stepHours: 6,
  customSize: true,
  pickedCell: 5,
);

Map<String, Object?> _wheelJson() =>
    jsonDecode(encodeWheel(_wheel())) as Map<String, Object?>;
Map<String, Object?> _squareJson() =>
    jsonDecode(encodeSquare(_square())) as Map<String, Object?>;

String _with(Map<String, Object?> json, String key, Object? value) =>
    jsonEncode({...json, key: value});
String _without(Map<String, Object?> json, String key) =>
    jsonEncode({...json}..remove(key));

void main() {
  group('keys', () {
    test('names are stable and listed', () {
      expect(lastScreenKey.name, 'lastScreen');
      expect(lastWheelStateKey.name, 'lastWheelState');
      expect(lastSquareStateKey.name, 'lastSquareState');
      expect(lastStateKeyNames, {
        'lastScreen',
        'lastWheelState',
        'lastSquareState',
      });
    });
  });

  group('route', () {
    test('every screen decodes to itself', () {
      for (final route in AppRoute.values) {
        expect(decodeRoute(route.name), route);
      }
    });
    test('unknown or unset is null', () {
      expect(decodeRoute('nope'), isNull);
      expect(decodeRoute('/square'), isNull);
      expect(decodeRoute(null), isNull);
    });
  });

  group('wheel', () {
    test('round trip keeps the moment, drag mode and step only', () {
      final restore = decodeWheel(encodeWheel(_wheel()))!;
      expect(restore.moment, DateTime.utc(2024, 3, 9, 14, 30));
      expect(restore.dragMode, WheelDragMode.changeDate);
      expect(restore.step, WheelStep.week);
      expect(encodeWheel(_wheel()), isNot(contains('playing')));
      expect(encodeWheel(_wheel()), isNot(contains('pointer')));
    });

    test('an offset is normalised to UTC', () {
      final text = _with(_wheelJson(), 'moment', '2026-12-23T05:30:00+05:30');
      expect(decodeWheel(text)!.moment, DateTime.utc(2026, 12, 23));
    });

    test('anything invalid is null', () {
      final json = _wheelJson();
      final bad = <String?>[
        null,
        '',
        'not json',
        '[]',
        '"x"',
        _with(json, 'v', 2),
        _with(json, 'v', '1'),
        _without(json, 'v'),
        _without(json, 'moment'),
        _without(json, 'dragMode'),
        _without(json, 'step'),
        _with(json, 'moment', 5),
        _with(json, 'moment', '2026-12-23T00:00:00'),
        _with(json, 'moment', '20261223'),
        _with(json, 'moment', '1500-01-01T00:00:00Z'),
        _with(json, 'moment', '3500-01-01T00:00:00Z'),
        _with(json, 'dragMode', 'spin'),
        _with(json, 'step', 'year'),
        _with(json, 'step', 1),
      ];
      for (final text in bad) {
        expect(decodeWheel(text), isNull, reason: '$text');
      }
    });
  });

  group('square', () {
    test('round trip keeps mode, size, step, Custom flag and anchor', () {
      final state = decodeSquare(encodeSquare(_square()))!;
      expect(state.mode, SquareMode.datetime);
      expect(state.size, 21);
      expect(state.stepHours, 6);
      expect(state.customSize, isTrue);
      expect(state.anchor, _square().anchor);
      expect(state.anchor.offsetMinutes, 330);
      expect(state.pickedCell, isNull, reason: 'the tapped cell is not saved');
    });

    test('numbers mode keeps its anchor for the next date mode', () {
      final numbers = _square().copyWith(mode: SquareMode.numbers);
      expect(decodeSquare(encodeSquare(numbers))!.anchor, _square().anchor);
    });

    test('stepHours 1 to 24 is accepted, nothing else', () {
      final json = _squareJson();
      expect(decodeSquare(_with(json, 'stepHours', 1)), isNotNull);
      expect(decodeSquare(_with(json, 'stepHours', 24)), isNotNull);
      for (final hours in [0, -1, 25, 1000000000]) {
        expect(decodeSquare(_with(json, 'stepHours', hours)), isNull);
      }
    });

    test('an anchor whose wall-clock year is 1 to 9999 is accepted', () {
      final json = _squareJson();
      for (final text in [
        '0001-01-01T00:00:00Z',
        '0001-01-01T00:00:00+05:00',
        '9999-12-31T23:59:00Z',
        '9999-12-31T23:00:00-05:00',
      ]) {
        expect(
          decodeSquare(_with(json, 'anchor', text)),
          isNotNull,
          reason: text,
        );
      }
    });

    test('anything invalid is null', () {
      final json = _squareJson();
      final bad = <String?>[
        null,
        '',
        'not json',
        '[]',
        _with(json, 'v', 2),
        _without(json, 'v'),
        _without(json, 'mode'),
        _without(json, 'size'),
        _without(json, 'stepHours'),
        _without(json, 'customSize'),
        _without(json, 'anchor'),
        _with(json, 'mode', 'weeks'),
        _with(json, 'mode', 1),
        _with(json, 'size', 4),
        _with(json, 'size', 2),
        _with(json, 'size', 1),
        _with(json, 'size', 63),
        _with(json, 'size', 'big'),
        _with(json, 'size', 21.5),
        _with(json, 'stepHours', 'six'),
        _with(json, 'customSize', 'yes'),
        _with(json, 'anchor', '2026-12-23T00:00:00'),
        _with(json, 'anchor', '2026-12-23T00:00:00Z '),
        _with(json, 'anchor', 5),
        // Outside the anchor field's years 1 to 9999: the board would throw.
        _with(json, 'anchor', '+275000-01-01T00:00:00Z'),
        _with(json, 'anchor', '-000001-06-01T00:00:00Z'),
        _with(json, 'anchor', '+010000-01-01T00:00:00Z'),
        _with(json, 'anchor', '+275760-09-01T00:00:00Z'),
        _with(json, 'anchor', '+010000-12-31T23:00:00-05:00'),
      ];
      for (final text in bad) {
        expect(decodeSquare(text), isNull, reason: '$text');
      }
    });
  });
}
