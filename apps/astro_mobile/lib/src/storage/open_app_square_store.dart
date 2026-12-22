import 'dart:io';

import 'package:path_provider/path_provider.dart';
import 'package:shared_storage/shared_storage.dart';

/// Opens the saved-squares database at the file [file] returns, reporting its
/// failures on [reporter] (ZOD-DAT-002, ZOD-NFR-014).
///
/// Any failure gives `null` so the app still starts (NFR-R1): a store that
/// cannot be opened is reported to the storage banner by `openSquareStore`
/// itself, and a directory that cannot be found is not (the Save button is
/// then disabled with no explanation; ZOD-DAT-002 records this limit). The
/// store lives for the process and is never closed.
Future<SquareStore?> openAppSquareStore({
  required Future<File> Function() file,
  required StorageFailureReporter reporter,
}) async {
  try {
    return await openSquareStore(await file(), reporter: reporter);
  } on Object {
    return null;
  }
}

/// The production opener: `zodiann.db` in the application support directory.
///
/// Under `flutter test` the platform channel is absent, so this gives `null`
/// there, which keeps the tests that run the real startup free of a database.
Future<SquareStore?> openProductionSquareStore(
  StorageFailureReporter reporter,
) => openAppSquareStore(
  file: () async {
    final support = await getApplicationSupportDirectory();
    return File('${support.path}/zodiann.db');
  },
  reporter: reporter,
);
