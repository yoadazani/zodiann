// ZOD-NFR-001: the readout measures its texts to choose one line or two. A
// drag changes only the degree each frame, so the sign's glyph and name are
// measured once, not sixty times a second.
import 'package:feature_wheel/src/readout/text_width_memo.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the same inputs are measured once', () {
    final memo = TextWidthMemo();
    var measured = 0;
    double measure() {
      measured++;
      return 42;
    }

    expect(memo.of(('Aries', const TextStyle(fontSize: 12)), measure), 42);
    expect(memo.of(('Aries', const TextStyle(fontSize: 12)), measure), 42);
    expect(measured, 1);
  });

  test('changed text, style or setting is measured again', () {
    final memo = TextWidthMemo();
    var measured = 0;
    double measure() => ++measured * 10.0;

    expect(memo.of(('Aries', const TextStyle(fontSize: 12)), measure), 10);
    expect(memo.of(('Taurus', const TextStyle(fontSize: 12)), measure), 20);
    expect(memo.of(('Taurus', const TextStyle(fontSize: 14)), measure), 30);
    expect(
      memo.of((
        'Taurus',
        const TextStyle(fontSize: 14),
        TextScaler.linear(2),
      ), measure),
      40,
    );
    expect(measured, 4);
  });
}
