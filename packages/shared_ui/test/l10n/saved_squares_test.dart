// ZOD-DAT-001: the Saved squares screen's strings. The Hebrew rows marked K in
// the plan are the design kit's, the empty-state English is the component
// sheet's; the error copy and the Hebrew empty-state copy are drafted.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

final _en = lookupZodiannLocalizations(const Locale('en'));
final _he = lookupZodiannLocalizations(const Locale('he'));

void main() {
  test('English strings', () {
    expect(_en.savedCount(7, 100), '7 of 100 saved');
    expect(_en.savedSave, 'Save current square');
    expect(_en.savedOpen, 'Open');
    expect(_en.savedUpdated, 'Updated');
    expect(_en.savedRename('A'), 'Rename A');
    expect(_en.savedDelete('A'), 'Delete A');
    expect(_en.savedMore('A'), 'More actions for A');
    expect(_en.savedMenuRename, 'Rename');
    expect(_en.savedMenuDelete, 'Delete');
    expect(_en.savedSizeMeta(9), '9×9');
    expect(_en.savedSizeMetaCustom(25), '25×25 (Custom)');
    expect(_en.savedAnchorMeta('04/01/2022'), 'Anchor 04/01/2022');
    expect(_en.savedEmptyTitle, 'No saved squares yet');
    expect(
      _en.savedEmptyBody,
      'Build a square, then use Save to keep its mode, anchor and size here.',
    );
    expect(_en.savedEmptyAction, 'Open the Square of Nine');
    expect(_en.savedLoadError, 'Saved squares could not be read.');
    expect(_en.savedLoadRetry, 'Try again');
  });

  test('Hebrew strings', () {
    expect(_he.savedCount(7, 100), '7 מתוך 100 שמורים');
    expect(_he.savedSave, 'שמירת הריבוע הנוכחי');
    expect(_he.savedOpen, 'פתיחה');
    expect(_he.savedUpdated, 'עודכן');
    expect(_he.savedRename('A'), 'שינוי שם: A');
    expect(_he.savedDelete('A'), 'מחיקה: A');
    expect(_he.savedMore('A'), 'פעולות נוספות עבור A');
    expect(_he.savedMenuRename, 'שינוי שם');
    expect(_he.savedMenuDelete, 'מחיקה');
    expect(_he.savedSizeMeta(9), '9×9');
    expect(_he.savedSizeMetaCustom(25), '25×25 (מותאם)');
    expect(_he.savedAnchorMeta('4.1.2022'), 'עוגן 4.1.2022');
    expect(_he.savedEmptyTitle, 'אין עדיין ריבועים שמורים');
    expect(
      _he.savedEmptyBody,
      'בנו ריבוע ואז שמרו אותו כדי לשמור כאן את המצב, העוגן והגודל שלו.',
    );
    expect(_he.savedEmptyAction, 'פתיחת ריבוע התשע');
    expect(_he.savedLoadError, 'לא ניתן היה לקרוא את הריבועים השמורים.');
    expect(_he.savedLoadRetry, 'נסו שוב');
  });

  test('the footer reuses drawerOffline', () {
    expect(_en.drawerOffline, 'All data stays on this device');
    expect(_he.drawerOffline, 'כל הנתונים נשארים במכשיר');
  });

  test('delete confirmation strings (ZOD-DAT-004)', () {
    // The name sits inside the quotes, wrapped in first-strong isolates.
    expect(_en.savedDeleteDialogTitle('A'), 'Delete “A”?');
    expect(
      _en.savedDeleteDialogMessage,
      'This saved square will be removed from this device. '
      'This cannot be undone.',
    );
    expect(_en.savedDeleteCancel, 'Cancel');
    expect(_en.savedDeleteConfirm, 'Delete');
    expect(_he.savedDeleteDialogTitle('A'), 'מחיקת ״A״?');
    expect(_he.savedDeleteDialogTitle('שם'), 'מחיקת ״שם״?');
    expect(
      _he.savedDeleteDialogMessage,
      'הריבוע השמור הזה יוסר מהמכשיר. אי אפשר לבטל את הפעולה.',
    );
    expect(_he.savedDeleteCancel, 'ביטול');
    expect(_he.savedDeleteConfirm, 'מחיקה');
  });
}
