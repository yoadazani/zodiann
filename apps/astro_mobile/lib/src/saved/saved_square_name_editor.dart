import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// The inline name input of a Saved squares row while it is renamed
/// (ZOD-DAT-003; `saved.html` `.item .input.focus`): a 36 px field no wider
/// than 380, with no visible label. The row owns [controller] and [focusNode]
/// and the blank-name error, because its Save buttons sit outside this widget.
///
/// [label] is what a screen reader announces (the square's name is part of it).
class SavedSquareNameEditor extends StatelessWidget {
  /// An editor over [controller].
  const SavedSquareNameEditor({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.label,
    required this.onSubmit,
    this.errorText,
    this.onChanged,
  });

  /// The draft name; the row selects all of it when editing starts.
  final TextEditingController controller;

  /// Focused when the editor appears.
  final FocusNode focusNode;

  /// The screen reader label.
  final String label;

  /// The message under the field, or `null`.
  final String? errorText;

  /// Called when the text changes.
  final ValueChanged<String>? onChanged;

  /// Called on Enter.
  final VoidCallback onSubmit;

  // `saved.html`: `.item .input.focus { max-width: 380px }`.
  static const double _maxWidth = 380;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _maxWidth),
        child: ZodiannTextField(
          label: label,
          inline: true,
          controller: controller,
          focusNode: focusNode,
          autofocus: true,
          errorText: errorText,
          textInputAction: TextInputAction.done,
          onChanged: onChanged,
          onSubmitted: (_) => onSubmit(),
        ),
      ),
    );
  }
}
