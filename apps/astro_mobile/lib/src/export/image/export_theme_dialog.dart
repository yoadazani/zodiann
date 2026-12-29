import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Brightness, Theme;
import 'package:shared_export_xlsx/shared_export_xlsx.dart'
    show ExportImageTheme;
import 'package:shared_ui/shared_ui.dart';

/// Asks which theme the exported image is drawn in (ZOD-XLS-015), whatever
/// theme the app shows. It opens on the theme the app shows now, so exporting
/// what is on screen is one tap; nothing is remembered between exports.
///
/// Completes with the chosen theme, or null when the user cancels, presses
/// Escape or taps the scrim.
Future<ExportImageTheme?> showExportThemeDialog(BuildContext context) =>
    showZodiannDialog<ExportImageTheme>(
      context,
      builder: (dialogContext) => _ExportThemeDialog(
        initial: Theme.of(context).brightness == Brightness.dark
            ? ExportImageTheme.dark
            : ExportImageTheme.light,
      ),
    );

class _ExportThemeDialog extends StatefulWidget {
  const _ExportThemeDialog({required this.initial});

  final ExportImageTheme initial;

  @override
  State<_ExportThemeDialog> createState() => _ExportThemeDialogState();
}

class _ExportThemeDialogState extends State<_ExportThemeDialog> {
  late ExportImageTheme _choice = widget.initial;

  @override
  Widget build(BuildContext context) {
    final l = ZodiannLocalizations.of(context);
    return ZodiannDialog(
      title: l.exportThemeTitle,
      message: l.exportThemeMessage,
      content: ZodiannSegmentedControl<ExportImageTheme>(
        semanticLabel: l.exportThemeTitle,
        value: _choice,
        onChanged: (value) => setState(() => _choice = value),
        segments: [
          ZodiannSegment(
            value: ExportImageTheme.light,
            label: l.exportThemeLight,
          ),
          ZodiannSegment(
            value: ExportImageTheme.dark,
            label: l.exportThemeDark,
          ),
        ],
      ),
      actions: [
        ZodiannButton(
          label: l.exportThemeCancel,
          onPressed: () => Navigator.of(context).pop(),
        ),
        ZodiannButton(
          label: l.exportThemeConfirm,
          variant: ZodiannButtonVariant.primary,
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(_choice),
        ),
      ],
    );
  }
}
