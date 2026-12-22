import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

/// Where the export file is written: the `zodiann-backup` folder of the app's
/// temporary directory (ZOD-DAT-008). It is the app's own scratch space, never
/// a place the user chose. Tests override it.
final Provider<Future<Directory> Function()>
backupDirectoryProvider = Provider<Future<Directory> Function()>(
  (ref) =>
      () async => Directory(
        '${(await getTemporaryDirectory()).path}${Platform.pathSeparator}zodiann-backup',
      ),
);

/// The time the backup is made at. Tests override it.
final Provider<DateTime Function()> backupClockProvider =
    Provider<DateTime Function()>(
      (ref) =>
          () => DateTime.now().toUtc(),
    );

/// Deletes the export folder and what it holds: used by the next export and by
/// "Delete all data" (ZOD-DAT-008 D12). Best effort: never throws.
Future<void> deleteBackupDirectory(Directory directory) async {
  try {
    if (await directory.exists()) await directory.delete(recursive: true);
  } on Object {
    // A leftover file is not worth failing for.
  }
}
