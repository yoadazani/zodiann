import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart'
    show StorageException, maxSavedSquares;
import 'package:shared_ui/shared_ui.dart';

import '../backup/backup_file.dart';
import '../backup/export_backup.dart';
import '../backup/import_backup.dart';
import 'delete_all_data.dart';
import 'settings_panel.dart';
import 'settings_row.dart';

/// The Your data panel of the Settings screen (ZOD-SET-005, ZOD-DAT-008;
/// MASTER §9, `screens/04-*`): Export backup, Import backup and Delete all
/// data.
///
/// Export shares one JSON file; Import checks a picked file, asks for
/// confirmation (how many squares it adds, that the settings are replaced),
/// then imports it. Delete opens the shared dialog; only an explicit confirm
/// calls [deleteAllDataProvider]. Escape, a tap on the scrim, the back button
/// and Cancel run nothing.
///
/// One busy flag covers all three: while an export, an import (its picker, its
/// dialog and its work) or a delete is pending, every button is disabled, so a
/// second operation can never start beside it (the import and the wipe both
/// hold the settings write queue).
class YourDataPanel extends ConsumerStatefulWidget {
  /// The panel.
  const YourDataPanel({super.key});

  @override
  ConsumerState<YourDataPanel> createState() => _YourDataPanelState();
}

class _YourDataPanelState extends ConsumerState<YourDataPanel> {
  bool _busy = false;

  /// Runs [action] with every button disabled. A failure that escapes it is a
  /// bug: it is reported like any framework error and the buttons come back.
  Future<void> _run(Future<void> Function() action, String what) async {
    setState(() => _busy = true);
    try {
      await action();
    } on Object catch (error, stack) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'Zodiann settings',
          context: ErrorDescription(what),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  /// A message with one OK button.
  Future<void> _notice(String title, String message) async {
    if (!mounted) return;
    await showZodiannDialog<void>(
      context,
      builder: (dialogContext) {
        final l = ZodiannLocalizations.of(dialogContext);
        return ZodiannDialog(
          title: BidiIsolate.latinRuns(dialogContext, title),
          message: BidiIsolate.latinRuns(dialogContext, message),
          actions: [
            ZodiannButton(
              label: l.settingsDataResultOk,
              autofocus: true,
              onPressed: () => Navigator.of(dialogContext).pop(),
            ),
          ],
        );
      },
    );
  }

  Future<void> _export() => _run(() async {
    // Read before the first await: the panel may leave the tree meanwhile.
    final export = ref.read(exportBackupProvider);
    final l = ZodiannLocalizations.of(context);
    final ExportResult result;
    try {
      result = await export();
    } on Object {
      await _notice(
        l.settingsDataExportFailedTitle,
        l.settingsDataExportFailedMessage,
      );
      rethrow;
    }
    switch (result) {
      case ExportShared():
        break;
      case ExportSharedWithSkipped(:final skipped):
        await _notice(
          l.settingsDataExportSkippedTitle,
          l.settingsDataExportSkippedMessage(skipped),
        );
      case ExportFailed():
        await _notice(
          l.settingsDataExportFailedTitle,
          l.settingsDataExportFailedMessage,
        );
    }
  }, 'while exporting a backup');

  Future<void> _import() => _run(() async {
    final session = ref.read(importBackupProvider)();
    final l = ZodiannLocalizations.of(context);

    final ImportPreview? preview;
    try {
      preview = await session.pick();
    } on BackupFormatException catch (e) {
      await _notice(
        l.settingsDataImportRejectedTitle,
        _rejection(l, e.problem),
      );
      return;
    } on BackupTooManySquaresException catch (e) {
      await _notice(
        l.settingsDataImportCapTitle,
        l.settingsDataImportCapMessage(e.inFile, e.stored, maxSavedSquares),
      );
      return;
    } on StorageException {
      // The store has already told the storage banner why.
      await _notice(
        l.settingsDataImportFailedTitle,
        l.settingsDataImportFailedMessage,
      );
      return;
    } on Object {
      // A picker or file-read failure (a revoked or cloud-only file): the user
      // is told, and the bug is reported by `_run`.
      await _notice(
        l.settingsDataImportFailedTitle,
        l.settingsDataImportFailedMessage,
      );
      rethrow;
    }
    if (preview == null || !mounted) return;

    final confirmed = await showZodiannDialog<bool>(
      context,
      builder: (dialogContext) {
        final d = ZodiannLocalizations.of(dialogContext);
        return ZodiannDialog(
          title: d.settingsDataImportConfirmTitle,
          message: d.settingsDataImportConfirmMessage(preview!.squaresToAdd),
          actions: [
            ZodiannButton(
              label: d.settingsDataImportCancel,
              autofocus: true,
              onPressed: () => Navigator.of(dialogContext).pop(false),
            ),
            ZodiannButton(
              label: d.settingsDataImportButton,
              variant: ZodiannButtonVariant.primary,
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        );
      },
    );
    // Only an explicit `true` is consent; a dismissal gives null.
    if (confirmed != true) return;

    final ImportResult result;
    try {
      result = await session.apply();
    } on Object {
      await _notice(
        l.settingsDataImportFailedTitle,
        l.settingsDataImportFailedMessage,
      );
      rethrow;
    }
    // A backup can switch the language: speak the one that is on screen now.
    final after = await _current(l);
    switch (result) {
      case ImportResult.done:
        await _notice(
          after.settingsDataImportDoneTitle,
          after.settingsDataImportDoneMessage(preview.squaresToAdd),
        );
      case ImportResult.squaresAddedSettingsFailed:
        await _notice(
          after.settingsDataImportPartialTitle,
          after.settingsDataImportPartialMessage,
        );
      case ImportResult.full:
        await _notice(
          after.settingsDataImportCapTitle,
          after.settingsDataImportFullMessage,
        );
      case ImportResult.failed:
        await _notice(
          after.settingsDataImportFailedTitle,
          after.settingsDataImportFailedMessage,
        );
    }
  }, 'while importing a backup');

  /// The strings for the language now on screen. A new language reaches the
  /// tree on the next frame, so wait for it; the panel's own if it left.
  Future<ZodiannLocalizations> _current(ZodiannLocalizations fallback) async {
    if (!mounted) return fallback;
    await WidgetsBinding.instance.endOfFrame;
    return mounted ? ZodiannLocalizations.of(context) : fallback;
  }

  String _rejection(ZodiannLocalizations l, BackupProblem problem) =>
      switch (problem) {
        BackupProblem.notJson => l.settingsDataImportNotJson,
        BackupProblem.notABackup => l.settingsDataImportNotABackup,
        BackupProblem.noVersion => l.settingsDataImportNoVersion,
        BackupProblem.newerVersion => l.settingsDataImportNewerVersion,
        BackupProblem.invalid => l.settingsDataImportInvalid,
        BackupProblem.tooLarge => l.settingsDataImportTooLarge(
          BackupFile.maxBytes ~/ (1024 * 1024),
        ),
        BackupProblem.tooManySquares => l.settingsDataImportTooManySquares(
          maxSavedSquares,
        ),
      };

  Future<void> _confirmDelete() => _run(() async {
    // Read before the first await: the panel may leave the tree while the
    // dialog is open, and `ref` is unusable then.
    final deleteAll = ref.read(deleteAllDataProvider);
    final confirmed = await showZodiannDialog<bool>(
      context,
      builder: (dialogContext) {
        final l = ZodiannLocalizations.of(dialogContext);
        return ZodiannDialog(
          title: l.settingsDataDeleteDialogTitle,
          message: l.settingsDataDeleteDialogMessage,
          actions: [
            ZodiannButton(
              label: l.settingsDataDeleteCancel,
              autofocus: true,
              onPressed: () => Navigator.of(dialogContext).pop(false),
            ),
            ZodiannButton(
              label: l.settingsDataDeleteConfirm,
              variant: ZodiannButtonVariant.dangerSolid,
              onPressed: () => Navigator.of(dialogContext).pop(true),
            ),
          ],
        );
      },
    );
    // Only an explicit `true` is consent; a dismissal gives null.
    if (confirmed != true) return;
    final result = await deleteAll();
    if (result == DeleteAllResult.busy && mounted) {
      final l = ZodiannLocalizations.of(context);
      await _notice(
        l.settingsDataDeleteBusyTitle,
        l.settingsDataDeleteBusyMessage,
      );
    }
  }, 'while deleting all data');

  @override
  Widget build(BuildContext context) {
    final l = ZodiannLocalizations.of(context);
    return SettingsPanel(
      title: l.settingsPanelYourData,
      children: [
        _row(
          label: l.settingsDataExportLabel,
          hint: BidiIsolate.latinRuns(context, l.settingsDataExportHint),
          button: l.settingsDataExportButton,
          icon: ZodiannIcons.download,
          onPressed: _busy ? null : _export,
        ),
        _row(
          label: l.settingsDataImportLabel,
          hint: l.settingsDataImportHint,
          button: l.settingsDataImportButton,
          icon: ZodiannIcons.upload,
          onPressed: _busy ? null : _import,
        ),
        _row(
          label: l.settingsDataDeleteLabel,
          hint: l.settingsDataDeleteHint,
          button: l.settingsDataDeleteButton,
          icon: ZodiannIcons.trash,
          onPressed: _busy ? null : _confirmDelete,
          danger: true,
        ),
      ],
    );
  }

  Widget _row({
    required String label,
    required String hint,
    required String button,
    required ZodiannIconData icon,
    required VoidCallback? onPressed,
    bool danger = false,
  }) => SettingsRow(
    label: label,
    hint: hint,
    danger: danger,
    control: ZodiannButton(
      label: button,
      size: ZodiannButtonSize.small,
      variant: danger
          ? ZodiannButtonVariant.danger
          : ZodiannButtonVariant.secondary,
      icon: ZodiannIcon(icon),
      onPressed: onPressed,
    ),
  );
}
