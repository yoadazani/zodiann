// ZOD-L10-006 (L-7, D7): the supported range's ends in a Hebrew message are
// date-times that never wrap or reorder; English is as formatted.
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;
import 'package:shared_ui/shared_ui.dart';

void main() {
  final zone = FixedOffsetTimeZone(0);

  test('Hebrew: both ends are one left-to-right unit each', () {
    final l = lookupZodiannLocalizations(const Locale('he'));
    const rule = DateFormatRule(hebrew: true);
    final text = wheelRangeMessage(l, zone, rule: rule);
    final ends = RegExp('\u2066[^\u2066\u2069 ]+\u2069').allMatches(text);
    expect(ends, hasLength(2), reason: text);
    for (final m in ends) {
      expect(m.group(0), contains('\u00A0'));
    }
  });

  test('English is the text as formatted', () {
    final l = lookupZodiannLocalizations(const Locale('en'));
    const rule = DateFormatRule(hebrew: false);
    final text = wheelRangeMessage(l, zone, rule: rule);
    expect(text, isNot(contains('\u2066')));
    expect(text, isNot(contains('\u00A0')));
  });
}
