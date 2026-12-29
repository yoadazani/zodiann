import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'crossing_export_provider.dart';

/// The Export button of the degree-crossings panel head (MASTER 7.3, small),
/// with a menu of the two formats (ZOD-XLS-013). Disabled when [onChosen] is
/// null; its menu is the app's menu look (`surface-2`, `line` outline).
class CrossingExportButton extends StatefulWidget {
  /// A button that calls [onChosen] with the chosen format.
  const CrossingExportButton({super.key, required this.onChosen});

  /// Called with the chosen format; null disables the button.
  final ValueChanged<WheelCrossingExportFormat>? onChosen;

  @override
  State<CrossingExportButton> createState() => _CrossingExportButtonState();
}

class _CrossingExportButtonState extends State<CrossingExportButton> {
  void _toggle(MenuController controller) =>
      controller.isOpen ? controller.close() : controller.open();

  @override
  Widget build(BuildContext context) {
    final l = ZodiannLocalizations.of(context);
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    final choose = widget.onChosen;

    MenuItemButton item(
      String label,
      WheelCrossingExportFormat format, {
      bool autofocus = false,
    }) => MenuItemButton(
      autofocus: autofocus,
      onPressed: choose == null ? null : () => choose(format),
      style: ButtonStyle(
        textStyle: WidgetStatePropertyAll(styles.body),
        foregroundColor: WidgetStatePropertyAll(s.text),
        minimumSize: const WidgetStatePropertyAll(
          Size.fromHeight(ZodiannSize.minTouchTarget),
        ),
      ),
      child: Text(label),
    );

    return MenuAnchor(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(s.surface2),
        elevation: const WidgetStatePropertyAll(0),
        side: WidgetStatePropertyAll(
          BorderSide(color: s.line, width: ZodiannSize.hairline),
        ),
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: ZodiannRadius.control),
        ),
      ),
      menuChildren: [
        item(
          l.crossingsExportXlsx,
          WheelCrossingExportFormat.xlsx,
          // The keyboard that opened the menu then reaches its items.
          autofocus: true,
        ),
        item(l.crossingsExportCsv, WheelCrossingExportFormat.csv),
      ],
      builder: (context, controller, _) => Semantics(
        label: l.crossingsExportSemantics,
        button: true,
        enabled: choose != null,
        excludeSemantics: true,
        onTap: choose == null ? null : () => _toggle(controller),
        child: ZodiannButton(
          label: l.crossingsExport,
          size: ZodiannButtonSize.small,
          onPressed: choose == null
              ? null
              : () =>
                    controller.isOpen ? controller.close() : controller.open(),
        ),
      ),
    );
  }
}
