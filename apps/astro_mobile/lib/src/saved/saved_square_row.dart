import 'package:feature_square/feature_square.dart' show squareTimeZoneProvider;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'saved_square_name_editor.dart';
import 'saved_square_text.dart';
import 'saved_square_thumbnail.dart';

/// One saved square in the Saved squares list (ZOD-DAT-001; MASTER §9,
/// `screens/03-*`): thumbnail, name, mode tag, size and anchor, "Updated" and
/// the Open, rename and delete actions.
///
/// An action whose callback is `null` is shown disabled. [compact] is the
/// phone layout: a smaller thumbnail, no "Updated", and one overflow (⋮) button
/// in place of the three actions. The row draws no divider; the list does.
///
/// **Editing (ZOD-DAT-003):** while [editing] the name is an inline field
/// (pre-filled, fully selected, focused). Wide: a primary Save replaces Open;
/// the pencil (which then cancels) and trash stay. Phone: the ⋮ button is
/// replaced by Cancel and Save under the meta line. Enter and Save call
/// [onRenameSubmit] with the typed text (a blank one shows an error instead);
/// Escape, anywhere in the row, calls [onRenameCancel]. The row owns the draft
/// and drops it when editing ends; the screen decides what ends it.
class SavedSquareRow extends ConsumerStatefulWidget {
  /// A row for [square].
  const SavedSquareRow({
    super.key,
    required this.square,
    required this.compact,
    this.onOpen,
    this.onRename,
    this.onDelete,
    this.editing = false,
    this.saving = false,
    this.onRenameSubmit,
    this.onRenameCancel,
  });

  /// The square shown.
  final SquareConfig square;

  /// The phone layout.
  final bool compact;

  /// Opens the square on the Square screen (ZOD-DAT-005).
  final VoidCallback? onOpen;

  /// Starts renaming (ZOD-DAT-003); the wide pencil calls it again to cancel.
  final VoidCallback? onRename;

  /// Starts deleting (ZOD-DAT-004).
  final VoidCallback? onDelete;

  /// Whether the name is being edited.
  final bool editing;

  /// Whether the new name is being written: Save is disabled meanwhile.
  final bool saving;

  /// Saves the typed (non-blank) name; the result is the caller's.
  final Future<bool> Function(String name)? onRenameSubmit;

  /// Leaves edit mode without saving.
  final VoidCallback? onRenameCancel;

  @override
  ConsumerState<SavedSquareRow> createState() => _SavedSquareRowState();
}

class _SavedSquareRowState extends ConsumerState<SavedSquareRow> {
  // `saved.html`: the grid is `56px | 1fr | 150px | auto`.
  static const double _thumbColumn = 56;
  static const double _thumbCompact = 44;
  static const double _updatedWidth = 150;
  static const double _wideBreak = 900;

  TextEditingController? _controller;
  FocusNode? _focus;
  bool _blank = false;

  @override
  void initState() {
    super.initState();
    if (widget.editing) _startEditing();
  }

  @override
  void didUpdateWidget(SavedSquareRow old) {
    super.didUpdateWidget(old);
    if (widget.editing && !old.editing) _startEditing();
    if (!widget.editing && old.editing) _stopEditing();
  }

  @override
  void dispose() {
    _controller?.dispose();
    _focus?.dispose();
    super.dispose();
  }

  void _startEditing() {
    final name = widget.square.name;
    _controller = TextEditingController(text: name)
      ..selection = TextSelection(baseOffset: 0, extentOffset: name.length);
    _focus = FocusNode();
    _blank = false;
  }

  void _stopEditing() {
    _controller?.dispose();
    _focus?.dispose();
    _controller = null;
    _focus = null;
    _blank = false;
  }

  Future<void> _submit() async {
    final controller = _controller;
    if (controller == null || widget.saving) return;
    final text = controller.text;
    if (text.trim().isEmpty) {
      setState(() => _blank = true);
      return;
    }
    await widget.onRenameSubmit?.call(text);
  }

  @override
  Widget build(BuildContext context) {
    final square = widget.square;
    final compact = widget.compact;
    final editing = widget.editing && _controller != null;
    final l = ZodiannLocalizations.of(context);
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    final rule = DateFormatRule.of(context);

    final modeName = switch (square.mode) {
      SquareMode.numbers => l.squareModeNumbers,
      SquareMode.dates => l.squareModeDates,
      SquareMode.datetime => l.squareModeDateTime,
    };
    final anchor = savedAnchorText(square, rule: rule);
    final metaStyle = (compact ? styles.label : styles.small).copyWith(
      fontWeight: FontWeight.w400,
      color: s.text2,
    );
    final nameStyle = (compact ? styles.body : styles.panelTitle).copyWith(
      fontWeight: FontWeight.w500,
      color: s.text,
    );

    final saveButton = ZodiannButton(
      label: l.savedSaveConfirm,
      variant: ZodiannButtonVariant.primary,
      size: compact ? ZodiannButtonSize.regular : ZodiannButtonSize.small,
      icon: const ZodiannIcon(ZodiannIcons.check),
      onPressed: widget.saving ? null : _submit,
    );

    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        // The input's own 4 px bottom margin (`saved.html`) is the gap below it.
        if (editing)
          SavedSquareNameEditor(
            controller: _controller!,
            focusNode: _focus!,
            // Not the pencil's "Rename <name>": two nodes would announce the same.
            label: '${l.savedSaveNameLabel} ${square.name}',
            errorText: _blank ? l.savedSaveNameRequired : null,
            onChanged: (_) {
              if (_blank) setState(() => _blank = false);
            },
            onSubmit: _submit,
          )
        else
          Text(
            square.name,
            style: nameStyle,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        const SizedBox(height: ZodiannSpace.s1),
        Wrap(
          spacing: compact ? ZodiannSpace.s3 : ZodiannSpace.s4,
          runSpacing: compact ? ZodiannSpace.s1 : ZodiannSpace.s2,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ZodiannTag(variant: ZodiannTagVariant.neutral, label: modeName),
            Text(
              isPresetSize(square.size)
                  ? l.savedSizeMeta(square.size)
                  : l.savedSizeMetaCustom(square.size),
              style: metaStyle,
            ),
            if (anchor != null)
              Text(
                l.savedAnchorMeta(_isolated(context, anchor)),
                style: metaStyle,
              ),
          ],
        ),
        if (editing && compact) ...[
          const SizedBox(height: ZodiannSpace.s3),
          Row(
            spacing: ZodiannSpace.s2,
            children: [
              Expanded(
                child: ZodiannButton(
                  label: l.savedSaveCancel,
                  variant: ZodiannButtonVariant.quiet,
                  onPressed: widget.onRenameCancel,
                ),
              ),
              Expanded(child: saveButton),
            ],
          ),
        ],
      ],
    );

    final thumb = SavedSquareThumbnail(
      size: square.size,
      highlights: square.highlights,
      extent: compact ? _thumbCompact : SavedSquareThumbnail.defaultExtent,
    );

    final Widget row;
    if (compact) {
      row = Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: ZodiannSpace.s4,
          vertical: ZodiannSpace.s3,
        ),
        child: Row(
          crossAxisAlignment: editing
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.center,
          children: [
            thumb,
            const SizedBox(width: ZodiannSpace.s3),
            Expanded(child: text),
            if (!editing) ...[
              const SizedBox(width: ZodiannSpace.s3),
              _OverflowMenu(
                name: square.name,
                onOpen: widget.onOpen,
                onRename: widget.onRename,
                onDelete: widget.onDelete,
              ),
            ],
          ],
        ),
      );
    } else {
      row = _wideRow(context, text, thumb, saveButton, editing);
    }
    if (!editing) return row;
    return CallbackShortcuts(
      bindings: {
        // Not while the name is being written: the write would still land.
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (!widget.saving) widget.onRenameCancel?.call();
        },
      },
      child: row,
    );
  }

  Widget _wideRow(
    BuildContext context,
    Widget text,
    Widget thumb,
    Widget saveButton,
    bool editing,
  ) {
    final square = widget.square;
    final l = ZodiannLocalizations.of(context);
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    final zone = ref.watch(squareTimeZoneProvider);
    final updated = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          l.savedUpdated,
          style: styles.small.copyWith(
            fontWeight: FontWeight.w400,
            color: s.text2,
          ),
        ),
        Text(
          savedUpdatedText(
            square.updatedAt,
            zone,
            rule: DateFormatRule.of(context),
          ),
          style: styles.small.copyWith(
            fontWeight: FontWeight.w500,
            color: s.text,
          ),
        ),
      ],
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth >= _wideBreak;
        return Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: ZodiannSpace.s5,
            vertical: ZodiannSpace.s4,
          ),
          child: Row(
            children: [
              SizedBox(
                width: _thumbColumn,
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: thumb,
                ),
              ),
              const SizedBox(width: ZodiannSpace.s5),
              Expanded(flex: wide ? 1 : 3, child: text),
              const SizedBox(width: ZodiannSpace.s5),
              if (wide)
                SizedBox(width: _updatedWidth, child: updated)
              else
                Expanded(flex: 2, child: updated),
              const SizedBox(width: ZodiannSpace.s5),
              if (editing)
                saveButton
              else
                ZodiannButton(
                  label: l.savedOpen,
                  size: ZodiannButtonSize.small,
                  onPressed: widget.onOpen,
                ),
              const SizedBox(width: ZodiannSpace.s2),
              ZodiannIconButton(
                icon: const ZodiannIcon(ZodiannIcons.pencil),
                semanticLabel: l.savedRename(square.name),
                onPressed: widget.onRename,
              ),
              const SizedBox(width: ZodiannSpace.s2),
              ZodiannIconButton(
                icon: const ZodiannIcon(ZodiannIcons.trash),
                semanticLabel: l.savedDelete(square.name),
                onPressed: widget.onDelete,
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The phone's ⋮ button and its menu of Open, Rename and Delete.
class _OverflowMenu extends StatelessWidget {
  const _OverflowMenu({
    required this.name,
    required this.onOpen,
    required this.onRename,
    required this.onDelete,
  });

  final String name;
  final VoidCallback? onOpen;
  final VoidCallback? onRename;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final l = ZodiannLocalizations.of(context);
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;

    MenuItemButton item(String label, VoidCallback? onPressed) =>
        MenuItemButton(
          onPressed: onPressed,
          style: ButtonStyle(
            textStyle: WidgetStatePropertyAll(styles.body),
            foregroundColor: WidgetStateProperty.resolveWith(
              (states) =>
                  states.contains(WidgetState.disabled) ? s.text3 : s.text,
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
        item(l.savedOpen, onOpen),
        item(l.savedMenuRename, onRename),
        item(l.savedMenuDelete, onDelete),
      ],
      builder: (context, controller, _) => ZodiannIconButton(
        icon: const ZodiannIcon(ZodiannIcons.more),
        semanticLabel: l.savedMore(name),
        onPressed: () =>
            controller.isOpen ? controller.close() : controller.open(),
      ),
    );
  }
}

/// [text], a date or a date and time, as one left-to-right unit inside a
/// right-to-left sentence (U+2066 ... U+2069): without it the neutral space
/// between the date and the time takes the sentence's direction and the time
/// is shown before the date (MASTER §13, ZOD-L10-005). English is unchanged.
String _isolated(BuildContext context, String text) =>
    Directionality.of(context) == TextDirection.rtl
    ? '\u2066$text\u2069'
    : text;
