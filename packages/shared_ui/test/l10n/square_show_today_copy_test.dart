// ZOD-SQR-004: the "Show up to today / now" button and its two banner
// messages. The button labels and the English "today" messages are
// kit.js and components.html; the "now" messages and every Hebrew message are
// not in the design reference and are fixed by the plan (D8).
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

void main() {
  final en = lookupZodiannLocalizations(const Locale('en'));
  final he = lookupZodiannLocalizations(const Locale('he'));

  test('English button labels', () {
    expect(en.squareShowToday, 'Show up to today');
    expect(en.squareShowNow, 'Show up to now');
  });

  test('Hebrew button labels', () {
    expect(he.squareShowToday, 'הצגה עד היום');
    expect(he.squareShowNow, 'הצגה עד עכשיו');
  });

  test('English "anchor is after" messages', () {
    expect(
      en.squareShowTodayAnchorAfter,
      'The anchor is after today, so there is no today cell to show. '
      'Move the anchor back to see today.',
    );
    expect(
      en.squareShowNowAnchorAfter,
      'The anchor is after now, so there is no current cell to show. '
      'Move the anchor back to see now.',
    );
  });

  test('Hebrew "anchor is after" messages', () {
    expect(
      he.squareShowTodayAnchorAfter,
      'העוגן מאוחר מהיום, ולכן אין תא שמייצג את היום. '
      'הקדימו את העוגן כדי להציג את היום.',
    );
    expect(
      he.squareShowNowAnchorAfter,
      'העוגן מוגדר למועד מאוחר יותר מהרגע הנוכחי, ולכן אין תא שמייצג את '
      'הרגע הנוכחי. הקדימו את העוגן כדי להציג את הרגע הנוכחי.',
    );
  });

  test('English "too far" messages group the count', () {
    expect(
      en.squareShowTodayTooFar(3721, 61),
      'Today is more than 3,721 cells from the anchor. '
      'The square stopped at the largest size, 61 × 61.',
    );
    expect(
      en.squareShowNowTooFar(3721, 61),
      'Now is more than 3,721 cells from the anchor. '
      'The square stopped at the largest size, 61 × 61.',
    );
  });

  test('Hebrew "too far" messages group the count (with the maqaf)', () {
    expect(
      he.squareShowTodayTooFar(3721, 61),
      'היום נמצא במרחק של יותר מ־3,721 תאים מהעוגן. '
      'הריבוע נעצר בגודל הגדול ביותר, 61 × 61.',
    );
    expect(
      he.squareShowNowTooFar(3721, 61),
      'הרגע הנוכחי נמצא במרחק של יותר מ־3,721 תאים מהעוגן. '
      'הריבוע נעצר בגודל הגדול ביותר, 61 × 61.',
    );
  });
}
