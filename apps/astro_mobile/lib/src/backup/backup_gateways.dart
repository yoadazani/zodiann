import 'dart:convert';
import 'dart:io';
import 'dart:ui' show PlatformDispatcher, Rect, Size;

import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import 'backup_file.dart';

/// Opens the system share sheet for a backup file (ZOD-DAT-008). The only
/// place the app talks to `share_plus`; tests override it. Completes when the
/// sheet is dismissed. ZOD-XLS-011 reuses it for the Excel export.
final Provider<Future<void> Function(File file)> shareBackupProvider =
    Provider<Future<void> Function(File file)>(
      (ref) => (file) async {
        await SharePlus.instance.share(
          ShareParams(
            files: [XFile(file.path, mimeType: 'application/json')],
            // iPad needs an anchor for the popover; a point at the middle
            // of the first window is enough.
            sharePositionOrigin: shareSheetAnchor(),
          ),
        );
      },
    );

/// The anchor of the share sheet (the iPad popover needs one): a point at the
/// middle of the first window, or `null` with no window. Shared by the backup
/// and the Excel export (ZOD-XLS-011).
Rect? shareSheetAnchor() {
  final views = PlatformDispatcher.instance.views;
  if (views.isEmpty) return null;
  final view = views.first;
  return windowCentreOf(view.physicalSize / view.devicePixelRatio);
}

/// The anchor point for a window of [logicalSize], or `null` when there is no
/// window.
Rect? windowCentreOf(Size? logicalSize) => logicalSize == null
    ? null
    : Rect.fromLTWH(logicalSize.width / 2, logicalSize.height / 2, 1, 1);

/// Lets the user pick one backup file and returns its text, or `null` when the
/// picker is cancelled. Throws [BackupFormatException] (`tooLarge`, `notJson`)
/// without reading a file that is too large. The only place the app talks to
/// `file_picker`; tests override it.
final Provider<Future<String?> Function()> pickBackupProvider =
    Provider<Future<String?> Function()>(
      (ref) => () async {
        // Any type: the Android picker often greys out `.json` because the
        // provider reports another MIME type. The content is validated.
        final file = await FilePicker.pickFile();
        if (file == null) return null;
        try {
          return await readBackupText(await file.length(), file.readAsBytes);
        } finally {
          // The picker may have copied the file into the app cache.
          try {
            await FilePicker.clearTemporaryFiles();
          } on Object {
            // Best effort; not supported on every platform.
          }
        }
      },
    );

/// The text of a picked file of [length] bytes (`null` if unknown), read with
/// [read]. A file over [BackupFile.maxBytes] is refused before reading; the
/// bytes must be valid UTF-8.
Future<String> readBackupText(
  int? length,
  Future<List<int>> Function() read,
) async {
  if (length != null && length > BackupFile.maxBytes) {
    throw const BackupFormatException(BackupProblem.tooLarge);
  }
  final bytes = await read();
  if (bytes.length > BackupFile.maxBytes) {
    throw const BackupFormatException(BackupProblem.tooLarge);
  }
  try {
    return utf8.decode(bytes);
  } on FormatException catch (e) {
    throw BackupFormatException(BackupProblem.notJson, e.message);
  }
}
