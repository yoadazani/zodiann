import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// The "Save square" dialog (ZOD-DAT-002; components sheet): a labelled Name
/// field pre-filled with [initialName], Cancel and Save.
///
/// Pops the trimmed name when Save is pressed (or Enter in the field) with a
/// non-blank name, and `null` on Cancel or any dismissal. A blank name keeps the
/// dialog open with an error under the field.
class SaveSquareDialog extends StatefulWidget {
  /// A dialog whose field starts as [initialName], fully selected.
  const SaveSquareDialog({super.key, required this.initialName});

  /// The suggested name.
  final String initialName;

  @override
  State<SaveSquareDialog> createState() => _SaveSquareDialogState();
}

class _SaveSquareDialogState extends State<SaveSquareDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialName)
        ..selection = TextSelection(
          baseOffset: 0,
          extentOffset: widget.initialName.length,
        );
  bool _blank = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final name = _controller.text.trim();
    if (name.isEmpty) {
      setState(() => _blank = true);
      return;
    }
    Navigator.of(context).pop(name);
  }

  @override
  Widget build(BuildContext context) {
    final l = ZodiannLocalizations.of(context);
    return ZodiannDialog(
      title: l.savedSaveDialogTitle,
      message: l.savedSaveDialogMessage,
      content: ZodiannTextField(
        label: l.savedSaveNameLabel,
        controller: _controller,
        autofocus: true,
        errorText: _blank ? l.savedSaveNameRequired : null,
        textInputAction: TextInputAction.done,
        onChanged: (_) {
          if (_blank) setState(() => _blank = false);
        },
        onSubmitted: (_) => _submit(),
      ),
      actions: [
        ZodiannButton(
          label: l.savedSaveCancel,
          variant: ZodiannButtonVariant.quiet,
          onPressed: () => Navigator.of(context).pop(),
        ),
        ZodiannButton(
          label: l.savedSaveConfirm,
          variant: ZodiannButtonVariant.primary,
          onPressed: _submit,
        ),
      ],
    );
  }
}
