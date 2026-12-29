import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../export/export_delivery.dart';
import '../export/export_failure.dart';
import 'export_directory.dart';
import 'export_gateways.dart';

/// Writes [bytes] to [target], creating its folders. Tests override it to fail.
typedef ExportFileWriter = Future<void> Function(File target, Uint8List bytes);

Future<void> _writeFile(File target, Uint8List bytes) async {
  await target.parent.create(recursive: true);
  await target.writeAsBytes(bytes, flush: true);
}

/// The "no space left" codes of the operating systems (28 `ENOSPC` on Android,
/// iOS and Linux; 112 `ERROR_DISK_FULL` on Windows).
const Set<int> _outOfSpaceCodes = {28, 112};

/// The app's [ExportDelivery] (ZOD-XLS-011; EX-7): writes the built file to the
/// app's temporary storage and opens it in the system share sheet.
///
/// There is no save dialog, so [save] only makes the file ready and never
/// returns [ExportSaveOutcome.canceled]. A closed share sheet, and a platform
/// that cannot report the result, are [ExportShareOutcome.dismissed], not
/// errors.
///
/// Every export has a folder of its own (`<id>/<export file name>`), so a
/// later export never overwrites what an earlier share or the app that
/// received it still reads. A cleanup never takes a folder a share is using, nor
/// one whose share ended within [grace] (see [ExportShareTracker]).
final class FileExportDelivery implements ExportDelivery {
  /// A delivery that writes under the folder [directory] gives and shares
  /// with [shareFile].
  FileExportDelivery({
    required this.directory,
    required this.shareFile,
    required this.tracker,
    DateTime Function()? now,
    this.grace = exportCleanupGrace,
    ExportFileWriter? write,
  }) : _now = now ?? (() => DateTime.now().toUtc()),
       _write = write ?? _writeFile;

  /// The folder the export folders go in.
  final Future<Directory> Function() directory;

  /// Opens the share sheet for a file and completes when it closes.
  final Future<ExportShareOutcome> Function(File file) shareFile;

  /// The shares in flight.
  final ExportShareTracker tracker;

  /// How long an export is kept after it was made or last shared.
  final Duration grace;

  final DateTime Function() _now;
  final ExportFileWriter _write;
  final Expando<File> _saved = Expando<File>('saved export file');

  @override
  Future<ExportSaveOutcome> save(ExportFile file) async {
    final root = await directory();
    await deleteExportLeftovers(
      root,
      olderThan: grace,
      tracker: tracker,
      now: _now,
    );
    _saved[file] = await _writeNew(root, file);
    return ExportSaveOutcome.saved;
  }

  @override
  Future<ExportShareOutcome> share(ExportFile file) async {
    var target = _saved[file];
    // In use from the first moment, so no cleanup can take the folder while
    // it is checked, rewritten or shared.
    var end = target == null ? null : tracker.begin(target.parent.path);
    try {
      if (target == null || !await target.exists()) {
        // Never saved, or removed since (a wipe, a cleanup): write it again. A
        // Share tap after "Delete all data" on a toast still on screen therefore
        // makes the file again: the user asked for it with that tap.
        target = _saved[file] = await _writeNew(await directory(), file);
        end?.call();
        end = tracker.begin(target.parent.path);
      }
      return await shareFile(target);
    } finally {
      end?.call();
    }
  }

  /// Writes [file] into a new folder of [root] and returns it. Out of space is
  /// [ExportFailure.storageFull]; a partial file is removed.
  Future<File> _writeNew(Directory root, ExportFile file) async {
    var id = _now().microsecondsSinceEpoch;
    // `create` succeeds on an existing folder, so look first: two saves in one
    // microsecond (a fixed test clock) take the next number. Exports run one at
    // a time, so the look and the create cannot interleave.
    try {
      await root.create(recursive: true);
      while (await _folder(root, id).exists()) {
        id++;
      }
      await _folder(root, id).create();
    } on FileSystemException catch (error) {
      throw _mapped(error) ?? error;
    }
    final folder = _folder(root, id);
    final target = File('${folder.path}${Platform.pathSeparator}${file.name}');
    try {
      await _write(target, file.bytes);
    } on Object catch (error) {
      try {
        if (await folder.exists()) await folder.delete(recursive: true);
      } on Object {
        // Best effort.
      }
      final mapped = error is FileSystemException ? _mapped(error) : null;
      if (mapped != null) throw mapped;
      rethrow;
    }
    return target;
  }

  /// The storage-full error for an out-of-space [error], else `null`.
  ExportDeliveryException? _mapped(FileSystemException error) =>
      _outOfSpaceCodes.contains(error.osError?.errorCode)
      ? const ExportDeliveryException(ExportFailure.storageFull)
      : null;

  Directory _folder(Directory root, int id) =>
      Directory('${root.path}${Platform.pathSeparator}$id');
}

/// The app's [FileExportDelivery]; `appOverrides` binds it to
/// `exportDeliveryProvider`.
final Provider<ExportDelivery> fileExportDeliveryProvider =
    Provider<ExportDelivery>(
      (ref) => FileExportDelivery(
        directory: ref.watch(exportDirectoryProvider),
        shareFile: ref.watch(shareExportFileProvider),
        tracker: ref.watch(exportShareTrackerProvider),
      ),
    );
