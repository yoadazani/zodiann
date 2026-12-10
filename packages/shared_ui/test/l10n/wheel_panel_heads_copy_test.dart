// ZOD-WHL-025: the Time and Positions panel heads (kit.js time, positions,
// positionsMeta).
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

void main() {
  test('English wheel panel heads', () {
    final l = lookupZodiannLocalizations(const Locale('en'));
    expect(l.wheelTimeTitle, 'Time');
    expect(l.wheelPositionsTitle, 'Positions');
    expect(l.wheelPositionsCount(11), '11 bodies');
  });

  test('Hebrew wheel panel heads', () {
    final l = lookupZodiannLocalizations(const Locale('he'));
    expect(l.wheelTimeTitle, 'זמן');
    expect(l.wheelPositionsTitle, 'מיקומים');
    expect(l.wheelPositionsCount(11), '11 גופים');
  });
}
