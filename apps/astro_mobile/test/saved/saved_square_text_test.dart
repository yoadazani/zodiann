// ZOD-DAT-001: the text of a saved square's row.
import 'package:astro_mobile/src/saved/saved_square_text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_ui/shared_ui.dart' show DateFormatRule, DateOrder;

const _en = DateFormatRule(hebrew: false);
const _he = DateFormatRule(hebrew: true);
const _mdy = DateFormatRule(hebrew: false, order: DateOrder.monthDayYear);

SquareConfig _config(SquareMode mode, {OffsetDateTime? anchor, int size = 9}) =>
    SquareConfig(
      id: 'a',
      name: 'A',
      mode: mode,
      anchor: anchor,
      size: size,
      createdAt: DateTime.utc(2026),
      updatedAt: DateTime.utc(2026),
    );

void main() {
  monthFirstTests();
  test('isPresetSize is true only for 9, 13, 17 and 21', () {
    for (final s in [9, 13, 17, 21]) {
      expect(isPresetSize(s), isTrue, reason: '$s');
    }
    for (final s in [3, 11, 25, 43, 61]) {
      expect(isPresetSize(s), isFalse, reason: '$s');
    }
  });

  test('numbers mode has no anchor text', () {
    expect(savedAnchorText(_config(SquareMode.numbers), rule: _en), isNull);
  });

  test('dates mode shows the date', () {
    final c = _config(
      SquareMode.dates,
      anchor: OffsetDateTime(DateTime.utc(2022, 1, 3, 22), 120),
    );
    expect(savedAnchorText(c, rule: _en), '04/01/2022');
    expect(savedAnchorText(c, rule: _he), '4.1.2022');
  });

  test('date and time mode shows the date and the time', () {
    final c = _config(
      SquareMode.datetime,
      anchor: OffsetDateTime(DateTime.utc(2026, 11, 1), 0),
    );
    expect(savedAnchorText(c, rule: _en), '01/11/2026 00:00');
    expect(savedAnchorText(c, rule: _he), '1.11.2026 00:00');
  });

  test('the anchor shows its own wall clock, not the device zone (DATA-4)', () {
    final c = _config(
      SquareMode.dates,
      anchor: OffsetDateTime(DateTime.utc(2026, 3, 19, 19), 300),
    );
    expect(savedAnchorText(c, rule: _en), '20/03/2026');
  });

  test('updated text is the date in the given zone', () {
    final t = DateTime.utc(2026, 11, 9, 23, 30);
    expect(savedUpdatedText(t, FixedOffsetTimeZone(0), rule: _en), '9.11.26');
    expect(
      savedUpdatedText(t, FixedOffsetTimeZone(120), rule: _en),
      '10.11.26',
    );
  });
}

void monthFirstTests() {
  test('month-first reads the anchor and the updated date month first', () {
    final c = _config(
      SquareMode.dates,
      anchor: OffsetDateTime(DateTime.utc(2022, 1, 3, 22), 120),
    );
    expect(savedAnchorText(c, rule: _mdy), '01/04/2022');
    final t = DateTime.utc(2026, 11, 9, 23, 30);
    expect(savedUpdatedText(t, FixedOffsetTimeZone(0), rule: _mdy), '11.9.26');
  });

  test('Hebrew ignores the order', () {
    const heMdy = DateFormatRule(hebrew: true, order: DateOrder.monthDayYear);
    final c = _config(
      SquareMode.dates,
      anchor: OffsetDateTime(DateTime.utc(2022, 1, 3, 22), 120),
    );
    expect(savedAnchorText(c, rule: heMdy), '4.1.2022');
  });
}
