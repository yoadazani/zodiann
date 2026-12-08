import 'package:flutter/widgets.dart';

/// A screen-reader tap sends no pointer event, so a focused text field is left
/// here, which applies its typed value before the caller acts.
void leaveTextField() {
  final focus = FocusManager.instance.primaryFocus;
  if (focus?.context?.findAncestorStateOfType<EditableTextState>() != null) {
    focus!.unfocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
  }
}
