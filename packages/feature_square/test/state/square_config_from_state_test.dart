import 'package:feature_square/feature_square.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart'
    show
        OffsetDateTime,
        SpiralRotation,
        SpiralStart,
        SquareConfig,
        SquareMode,
        defaultHighlightRules;

// 2026-04-15 03:30 at +05:30 (not a whole-hour or zero offset).
final OffsetDateTime _anchor = OffsetDateTime(
  DateTime.utc(2026, 4, 14, 22),
  330,
);
final DateTime _now = DateTime.utc(2026, 12, 22, 8, 30);

SquareConfig _map(SquareState state) =>
    squareConfigFromState(state, id: 'abc', name: 'Spring', nowUtc: _now);

void main() {
  group('squareConfigFromState (ZOD-DAT-002)', () {
    test('captures mode, anchor with its offset, size, step and defaults', () {
      final config = _map(
        SquareState(
          anchor: _anchor,
          mode: SquareMode.datetime,
          size: 21,
          stepHours: 6,
          customSize: true,
          pickedCell: 5,
        ),
      );
      expect(config.mode, SquareMode.datetime);
      expect(config.anchor, _anchor);
      expect(config.anchor!.offsetMinutes, 330);
      expect(config.size, 21);
      expect(config.stepHours, 6);
      expect(config.highlights, defaultHighlightRules);
      expect(config.spiralStart, SpiralStart.left);
      expect(config.spiralRotation, SpiralRotation.cw);
    });

    test('numbers mode has no anchor although the state keeps one', () {
      final config = _map(
        SquareState(anchor: _anchor, mode: SquareMode.numbers),
      );
      expect(config.anchor, isNull);
    });

    test('uses the given id, name and time for both timestamps', () {
      final config = _map(SquareState(anchor: _anchor));
      expect(config.id, 'abc');
      expect(config.name, 'Spring');
      expect(config.createdAt, _now);
      expect(config.updatedAt, _now);
    });

    test('a non-UTC time is rejected', () {
      expect(
        () => squareConfigFromState(
          SquareState(anchor: _anchor),
          id: 'a',
          name: 'n',
          nowUtc: DateTime(2026),
        ),
        throwsArgumentError,
      );
    });

    test('survives a JSON round trip unchanged', () {
      final config = _map(SquareState(anchor: _anchor, stepHours: 6));
      final again = SquareConfig.fromJson(config.toJson());
      expect(again.toJson(), config.toJson());
      expect(again.anchor, _anchor);
    });
  });
}
