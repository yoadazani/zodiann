// ZOD-SET-005: the Your data panel's strings. The Export and Delete strings are
// the design kit's, verbatim; the Import strings, the dialog title and Cancel
// are the mock's inline text (`settings.html`); the dialog message is the mock's
// minus the saved-squares count (product owner, 2026-12-21).
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

final _en = lookupZodiannLocalizations(const Locale('en'));
final _he = lookupZodiannLocalizations(const Locale('he'));

/// kit.js key -> the generated getter.
final _keys = <String, String Function(ZodiannLocalizations)>{
  'backupExport': (l) => l.settingsDataExportLabel,
  'backupHint': (l) => l.settingsDataExportHint,
  'export': (l) => l.settingsDataExportButton,
  'backupImport': (l) => l.settingsDataImportLabel,
  'deleteAll': (l) => l.settingsDataDeleteLabel,
  'deleteAllHint': (l) => l.settingsDataDeleteHint,
  'del': (l) => l.settingsDataDeleteButton,
};

void main() {
  test('the Export and Delete strings are the kit.js strings', () {
    final kit = File('../../design-reference/zodiann/_source/kit.js')
        .readAsStringSync();
    final heStart = RegExp(
      r'^  he: \{',
      multiLine: true,
    ).firstMatch(kit)!.start;
    for (final entry in _keys.entries) {
      final matches = RegExp("[ ,{]${entry.key}: '([^']*)'")
          .allMatches(kit)
          .toList();
      final en = matches.firstWhere((m) => m.start < heStart).group(1);
      final he = matches.firstWhere((m) => m.start > heStart).group(1);
      expect(entry.value(_en), en, reason: '${entry.key} (en)');
      expect(entry.value(_he), he, reason: '${entry.key} (he)');
    }
  });

  test('the Import strings, dialog title and Cancel are the mock text', () {
    expect(
      _en.settingsDataImportHint,
      'Replaces settings and adds the squares from the file',
    );
    expect(
      _he.settingsDataImportHint,
      'מחליף את ההגדרות ומוסיף את הריבועים מהקובץ',
    );
    expect(_en.settingsDataImportButton, 'Import');
    expect(_he.settingsDataImportButton, 'ייבוא');
    expect(_en.settingsDataDeleteDialogTitle, 'Delete all data?');
    expect(_he.settingsDataDeleteDialogTitle, 'למחוק את כל הנתונים?');
    expect(_en.settingsDataDeleteCancel, 'Cancel');
    expect(_he.settingsDataDeleteCancel, 'ביטול');
    expect(_en.settingsDataDeleteConfirm, 'Delete all data');
    expect(_he.settingsDataDeleteConfirm, 'מחיקת כל הנתונים');
  });

  test('the dialog message is the approved count-free text', () {
    expect(
      _en.settingsDataDeleteDialogMessage,
      'Your settings and all saved squares will be removed from this device. '
      'This cannot be undone. Export a backup first if you may need them.',
    );
    expect(
      _he.settingsDataDeleteDialogMessage,
      'ההגדרות וכל הריבועים השמורים יימחקו מהמכשיר. אי אפשר לבטל את הפעולה. '
      'כדאי לייצא גיבוי קודם.',
    );
  });
}
