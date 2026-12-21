import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'delete_all_data.dart';
import 'settings_panel.dart';
import 'settings_row.dart';

/// The Your data panel of the Settings screen (ZOD-SET-005; MASTER §9,
/// `screens/04-*`): Export backup and Import backup, shown but disabled until
/// ZOD-DAT-008 connects them, and Delete all data behind a confirmation.
///
/// Delete opens the shared dialog; only an explicit confirm calls
/// [deleteAllDataProvider]. Escape, a tap on the scrim, the back button and
/// Cancel run nothing. The Delete button stays disabled while the dialog and
/// the action are pending, so a second tap cannot stack a second dialog.
class YourDataPanel extends ConsumerStatefulWidget {
  /// The panel.
  const YourDataPanel({super.key});

  @override
  ConsumerState<YourDataPanel> createState() => _YourDataPanelState();
}

class _YourDataPanelState extends ConsumerState<YourDataPanel> {
  bool _confirming = false;

  Future<void> _confirmDelete() async {
    // Read before the first await: the panel may leave the tree while the
    // dialog is open, and `ref` is unusable then.
    final deleteAll = ref.read(deleteAllDataProvider);
    setState(() => _confirming = true);
    try {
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
      if (confirmed == true) await deleteAll();
    } on Object catch (error, stack) {
      // A failed action must not leave the button disabled or escape into the
      // zone; it is reported like any framework error.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'Zodiann settings',
          context: ErrorDescription('while deleting all data'),
        ),
      );
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = ZodiannLocalizations.of(context);
    return SettingsPanel(
      title: l.settingsPanelYourData,
      children: [
        // ZOD-DAT-008 enables Export and Import by passing callbacks here.
        _row(
          label: l.settingsDataExportLabel,
          hint: l.settingsDataExportHint,
          button: l.settingsDataExportButton,
          icon: ZodiannIcons.download,
          onPressed: null,
        ),
        _row(
          label: l.settingsDataImportLabel,
          hint: l.settingsDataImportHint,
          button: l.settingsDataImportButton,
          icon: ZodiannIcons.upload,
          onPressed: null,
        ),
        _row(
          label: l.settingsDataDeleteLabel,
          hint: l.settingsDataDeleteHint,
          button: l.settingsDataDeleteButton,
          icon: ZodiannIcons.trash,
          onPressed: _confirming ? null : _confirmDelete,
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
