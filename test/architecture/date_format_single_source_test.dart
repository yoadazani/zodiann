// ZOD-L10-010: no production file builds a date string by hand; every displayed
// date goes through `DateFormatRule` (L-12). A file that has a reason to do so
// is in `dateFormatAllowList`, and an entry nothing needs any more fails too.
import 'dart:io';

import 'package:test/test.dart';

import 'date_format_sources.dart';
import 'production_sources.dart';

void main() {
  final sources = productionSources(Directory('.'));

  test('no production file builds a date string by hand', () {
    final offenders = {
      for (final e in sources.entries)
        if (!dateFormatAllowList.containsKey(e.key) &&
            handBuiltDates(e.value).isNotEmpty)
          e.key: handBuiltDates(e.value),
    };
    expect(
      offenders,
      isEmpty,
      reason:
          'Format dates with DateFormatRule (shared_ui), or add the file '
          'to dateFormatAllowList with a reason.',
    );
  });

  test('every allow-list entry is a production file that needs it', () {
    for (final path in dateFormatAllowList.keys) {
      expect(sources, contains(path), reason: '$path does not exist');
      expect(
        handBuiltDates(sources[path]!),
        isNotEmpty,
        reason: '$path no longer builds a date by hand; remove the entry',
      );
    }
  });
}
