// The scanner of the ZOD-L10-010 guard: each pattern flags a sample, and clean
// code and comments are not flagged.
import 'package:test/test.dart';

import 'date_format_sources.dart';

void main() {
  test('flags an interpolated day or month', () {
    expect(handBuiltDates(r"final s = '${d.day}.${d.month}';"), isNotEmpty);
    expect(handBuiltDates(r"final s = '${wall.month}/x';"), isNotEmpty);
  });
  test('flags a padded month or day', () {
    expect(
      handBuiltDates('final s = d.month.toString().padLeft(2, "0");'),
      isNotEmpty,
    );
  });
  test('flags a day or month turned into text by concatenation', () {
    expect(handBuiltDates("final s = d.day.toString() + '/' + m;"), isNotEmpty);
    expect(handBuiltDates('final s = w.month.toString();'), isNotEmpty);
  });
  test('flags the framework'
      's own date formatters', () {
    expect(handBuiltDates('loc.formatShortDate(d);'), isNotEmpty);
    expect(handBuiltDates('loc.formatCompactDate(d);'), isNotEmpty);
    expect(handBuiltDates('loc.formatMediumDate(d);'), isNotEmpty);
    expect(handBuiltDates('loc.formatFullDate(d);'), isNotEmpty);
  });
  test('flags a direct DateFormat', () {
    expect(handBuiltDates("DateFormat('d/M/y').format(d);"), isNotEmpty);
    expect(handBuiltDates('DateFormat.yMd();'), isNotEmpty);
  });
  test('does not flag comments or unrelated code', () {
    expect(handBuiltDates(r'// the ${d.day} form'), isEmpty);
    expect(handBuiltDates('/* DateFormat(x) */ final a = 1;'), isEmpty);
    expect(handBuiltDates('final a = d.year;'), isEmpty);
    expect(handBuiltDates('final f = rule.formatDate(d);'), isEmpty);
  });
  test('every allow-list entry has a reason', () {
    for (final e in dateFormatAllowList.entries) {
      expect(e.value, isNotEmpty, reason: e.key);
    }
  });
}
