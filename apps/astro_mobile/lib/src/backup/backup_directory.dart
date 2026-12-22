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

/// Deletes the export folder and the copy `share_plus` keeps of a shared file
/// (Android copies it into the `share_plus` folder of the same temporary
/// directory and empties that folder only at the next share). Only files named
/// like a backup go, so other exports sharing that folder (ZOD-XLS-011) are
/// not touched. Best effort: never throws.
Future<void> deleteBackupLeftovers(Directory directory) async {
  await deleteBackupDirectory(directory);
  try {
    final shareCache = Directory(
      '${directory.parent.path}${Platform.pathSeparator}share_plus',
    );
    if (!await shareCache.exists()) return;
    await for (final entry in shareCache.list()) {
      final name = entry.uri.pathSegments.where((s) => s.isNotEmpty).last;
      if (entry is File &&
          name.startsWith('zodiann-backup-') &&
          name.endsWith('.json')) {
        await entry.delete();
      }
    }
  } on Object {
    // A leftover file is not worth failing for.
  }
}
