import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show SquareConfig;
import 'package:shared_storage/shared_storage.dart';

import '../restore/last_state_codec.dart' show lastStateKeyNames;
import '../storage/settings_store_provider.dart';
import '../storage/settings_write_queue.dart';
import '../storage/square_store_provider.dart';
import '../storage/storage_failure.dart';
import 'backup_directory.dart';
import 'backup_file.dart';
import 'backup_gateways.dart';

/// How an export ended (ZOD-DAT-008).
sealed class ExportResult {
  const ExportResult();
}

/// The share sheet was opened with every saved square in the file.
final class ExportShared extends ExportResult {
  const ExportShared();
}

/// The share sheet was opened, but [skipped] saved squares could not be read
/// and are not in the file.
final class ExportSharedWithSkipped extends ExportResult {
  const ExportSharedWithSkipped(this.skipped);
  final int skipped;
}

/// Storage failed; the storage banner already says why. Nothing was shared.
final class ExportFailed extends ExportResult {
  const ExportFailed();
}

/// Makes the backup file and opens the share sheet for it (ZOD-DAT-008;
/// DATA-3, DATA-9).
///
/// It waits for the settings writes in flight (so a setting the user just
/// changed is in the file), clears leftovers of earlier exports, writes
/// `zodiann-backup-YYYY-MM-DD.json` (UTC date) into the app's temporary
/// backup folder and shares it. The file stays after a successful share
/// (a target app can read it after the share call returns); it is deleted at
/// once only when sharing throws, otherwise by the next export or by "Delete
/// all data".
///
/// A `StorageException` goes to the storage banner and gives [ExportFailed];
/// any other error is a bug and is rethrown for the panel to report.
final Provider<Future<ExportResult> Function()> exportBackupProvider =
    Provider<Future<ExportResult> Function()>((ref) {
      Future<ExportResult> export() async {
        final settingsStore = ref.read(settingsStoreProvider);
        final squareStore = ref.read(squareStoreProvider);
        final reporter = ref.read(storageFailureReporterProvider);
        final share = ref.read(shareBackupProvider);
        final directory = await ref.read(backupDirectoryProvider)();
        final now = ref.read(backupClockProvider)().toUtc();

        await ref.read(settingsWriteQueueProvider).idle();
        final Map<String, Object> settings;
        final List<SquareConfig> squares;
        var skipped = 0;
        try {
          // The saved screen state is view state, not data (ZOD-DAT-007, D2).
          settings = {
            for (final entry
                in (await settingsStore?.readAll() ?? const {}).entries)
              if (!lastStateKeyNames.contains(entry.key))
                entry.key: entry.value,
          };
          squares = await squareStore?.list() ?? const [];
          final stored = await squareStore?.count() ?? 0;
          if (stored > squares.length) skipped = stored - squares.length;
        } on StorageException catch (failure) {
          reporter.report(failure);
          return const ExportFailed();
        }

        final text = BackupFile(
          exportedAt: now,
          settings: settings,
          squares: squares,
        ).encode();
        await deleteBackupLeftovers(directory);
        await directory.create(recursive: true);
        final date = now.toIso8601String().substring(0, 10);
        final file = File(
          '${directory.path}${Platform.pathSeparator}zodiann-backup-$date.json',
        );
        await file.writeAsString(text, flush: true);
        try {
          await share(file);
        } on Object {
          try {
            await file.delete();
          } on Object {
            // Already gone.
          }
          rethrow;
        }
        return skipped > 0
            ? ExportSharedWithSkipped(skipped)
            : const ExportShared();
      }

      return export;
    });
