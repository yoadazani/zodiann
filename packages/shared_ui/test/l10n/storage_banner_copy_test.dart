// ZOD-NFR-014: the two storage banner messages (NFR-R1). The copy is not in
// kit.js; the owner approved these exact strings, English and Hebrew, on
// 2026-12-17.
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

void main() {
  final en = lookupZodiannLocalizations(const Locale('en'));
  final he = lookupZodiannLocalizations(const Locale('he'));

  test('English is the approved text', () {
    expect(
      en.storageUnavailableBanner,
      "Storage isn't available on this device, so changes can't be saved. "
      'The app keeps working, but your changes will be lost when you close it.',
    );
    expect(
      en.storageFullBanner,
      'This device is out of storage space, so changes can\'t be saved. '
      'The app keeps working, but your changes will be lost when you close it.',
    );
  });

  test('Hebrew is the approved text', () {
    expect(
      he.storageUnavailableBanner,
      'האחסון במכשיר אינו זמין, ולכן לא ניתן לשמור שינויים. '
      'האפליקציה ממשיכה לעבוד, אך השינויים יאבדו עם סגירתה.',
    );
    expect(
      he.storageFullBanner,
      'אין מקום פנוי באחסון המכשיר, ולכן לא ניתן לשמור שינויים. '
      'האפליקציה ממשיכה לעבוד, אך השינויים יאבדו עם סגירתה.',
    );
  });

  test('Hebrew has no Latin letters', () {
    for (final text in [he.storageUnavailableBanner, he.storageFullBanner]) {
      expect(text, isNot(matches(RegExp('[A-Za-z]'))));
    }
  });
}
