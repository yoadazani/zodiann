import 'dart:io';

import 'package:flutter/services.dart' show MissingPluginException;
import 'package:path_provider/path_provider.dart';
import 'package:shared_storage/shared_storage.dart';

/// Opens the saved-squares database at the file [file] returns, reporting its
/// failures on [reporter] (ZOD-DAT-002, ZOD-NFR-014).
///
/// Any failure gives `null` so the app still starts (NFR-R1), and the Save
/// button is then disabled. A store that cannot be opened is reported to the
/// storage banner by `openSquareStore` itself. A directory that cannot be found
/// is reported here as `unavailable`, so the user is told why saving is off;
/// the one exception is a missing platform plugin ([MissingPluginException]),
/// which only a test run has and which is not a storage failure. The store
/// lives for the process and is never closed.
Future<SquareStore?> openAppSquareStore({
  required Future<File> Function() file,
  required StorageFailureReporter reporter,
}) async {
  final File database;
  try {
    database = await file();
  } on MissingPluginException {
    return null;
  } on Object catch (error) {
    reporter.report(
      StorageException(
        StorageFailureKind.unavailable,
        'The saved-squares directory could not be found: $error',
        cause: error,
      ),
    );
    return null;
  }
  try {
    return await openSquareStore(database, reporter: reporter);
  } on Object {
    // `openSquareStore` reported a storage failure before throwing it.
    return null;
  }
}

/// The production opener: `zodiann.db` in the application support directory.
///
/// Under `flutter test` the platform channel is absent, so this gives `null`
/// there without a report, which keeps the tests that run the real startup free
/// of a database and of a banner.
Future<SquareStore?> openProductionSquareStore(
  StorageFailureReporter reporter,
) => openAppSquareStore(
  file: () async {
    final support = await getApplicationSupportDirectory();
    return File('${support.path}/zodiann.db');
  },
  reporter: reporter,
);
