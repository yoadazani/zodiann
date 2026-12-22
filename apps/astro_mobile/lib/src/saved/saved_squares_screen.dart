import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../navigation/app_route.dart';
import 'saved_square_row.dart';
import 'saved_square_thumbnail.dart';
import 'saved_squares_provider.dart';

/// The Saved squares screen (ZOD-DAT-001; MASTER §9, `screens/03-*`): the
/// head with the counter and "Save current square", one hairline panel with a
/// row per saved square, and the "All data stays on this device" note.
///
/// The Save button and every row action are disabled until their tasks pass
/// callbacks (ZOD-DAT-002 to 005). The screen draws a heading under the top
/// bar's title, as the design does.
///
/// It also owns which row is being renamed (ZOD-DAT-003): at most one, and a
/// row that leaves the list ends its edit.
class SavedSquaresScreen extends ConsumerStatefulWidget {
  /// The screen. [onSave] is the Save button's action (ZOD-DAT-002); `null`
  /// shows the button disabled.
  const SavedSquaresScreen({
    super.key,
    this.onSave,
    this.onOpen,
    this.onRename,
    this.onDelete,
    this.renaming = false,
  });

  /// Saves the current square.
  final VoidCallback? onSave;

  /// Opens a saved square on the Square screen (ZOD-DAT-005); `null` shows
  /// every Open action disabled.
  final void Function(SquareConfig square)? onOpen;

  /// Saves [square] under a new name (ZOD-DAT-003) and returns whether the
  /// edit should close. `null` shows every rename action disabled.
  final Future<bool> Function(SquareConfig square, String name)? onRename;

  /// Deletes [square] (ZOD-DAT-004). The screen calls it only after the user
  /// confirms in the dialog it shows; `null` shows every delete action
  /// disabled.
  final Future<void> Function(SquareConfig square)? onDelete;

  /// Whether a rename is being written (disables the editing row's Save).
  final bool renaming;

  @override
  ConsumerState<SavedSquaresScreen> createState() => _SavedSquaresScreenState();
}

class _SavedSquaresScreenState extends ConsumerState<SavedSquaresScreen> {
  // `saved.html`: `.content { max-width: 1080px }`.
  static const double _maxWidth = 1080;
  // `.empty p { max-width: 40ch }`, in logical pixels at the body size.
  static const double _emptyBodyWidth = 320;
  static const double _emptyThumb = 64;

  String? _editingId;

  // A delete is being confirmed or written: every delete action is disabled,
  // so a second tap cannot stack a second dialog.
  bool _confirming = false;

  /// The most characters of a name the delete dialog's title shows. Names have
  /// no length limit, and a long unbroken one would make the dialog taller
  /// than the window, with Cancel and Delete out of reach (ZOD-DAT-004, owner
  /// decision). The row still shows the full name.
  static const int _titleNameMax = 28;

  /// [name] for the dialog title: cut to [_titleNameMax] characters with an
  /// ellipsis when longer, and wrapped in first-strong isolates (U+2068 and
  /// U+2069) so a name of either direction cannot reorder the quotes around
  /// it in the title (a Hebrew title with a Latin name, or the reverse).
  static String _titleName(String name) {
    final runes = name.runes.toList();
    final shown = runes.length <= _titleNameMax
        ? name
        : '${String.fromCharCodes(runes.take(_titleNameMax))}…';
    return '\u2068$shown\u2069';
  }

  /// Asks before deleting [square]; only an explicit confirm calls
  /// `onDelete` (Escape, a scrim tap, the back button and Cancel give `null`
  /// or `false`).
  Future<void> _confirmDelete(SquareConfig square) async {
    // Read before the first await: the screen may leave the tree while the
    // dialog is open, and a delete the user confirmed still runs.
    final onDelete = widget.onDelete;
    if (onDelete == null || _confirming) return;
    setState(() => _confirming = true);
    try {
      final confirmed = await showZodiannDialog<bool>(
        context,
        builder: (dialogContext) {
          final l = ZodiannLocalizations.of(dialogContext);
          return ZodiannDialog(
            title: l.savedDeleteDialogTitle(_titleName(square.name)),
            message: l.savedDeleteDialogMessage,
            actions: [
              ZodiannButton(
                label: l.savedDeleteCancel,
                autofocus: true,
                onPressed: () => Navigator.of(dialogContext).pop(false),
              ),
              ZodiannButton(
                label: l.savedDeleteConfirm,
                variant: ZodiannButtonVariant.dangerSolid,
                onPressed: () => Navigator.of(dialogContext).pop(true),
              ),
            ],
          );
        },
      );
      if (confirmed == true) await onDelete(square);
    } on Object catch (error, stack) {
      // A failed action must not leave the trash disabled or escape into the
      // zone; it is reported like any framework error.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'Zodiann saved squares',
          context: ErrorDescription('while deleting a saved square'),
        ),
      );
    } finally {
      if (mounted) setState(() => _confirming = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final onSave = widget.onSave;
    final l = ZodiannLocalizations.of(context);
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    final padding = MediaQuery.paddingOf(context);
    final layout = ZodiannLayout.of(context);
    final phone =
        ZodiannBreakpoint.forWidth(MediaQuery.sizeOf(context).width) ==
        ZodiannBreakpoint.phone;
    final saved = ref.watch(savedSquaresProvider);
    final count = ref.watch(savedSquaresCountProvider);
    final squares = saved.value ?? const <SquareConfig>[];
    // A row that is no longer listed ends its edit (not in `build`: no
    // `setState` here).
    final editingId = _editingId;
    // (Only once a list has loaded: an error must not drop a draft.)
    if (editingId != null &&
        saved.hasValue &&
        !squares.any((q) => q.id == editingId)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _editingId == editingId) {
          setState(() => _editingId = null);
        }
      });
    }

    final saveButton = ZodiannButton(
      label: l.savedSave,
      variant: ZodiannButtonVariant.primary,
      icon: const ZodiannIcon(ZodiannIcons.save),
      onPressed: onSave,
    );
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l.screenSavedTitle,
          style: styles.sectionTitle.copyWith(color: s.text),
        ),
        // The true stored count (it includes a damaged row the list skips).
        // Nothing while it is unknown or its read failed: "0 of 100" would read
        // as "nothing saved".
        if (!saved.hasError && !count.hasError && count.hasValue) ...[
          const SizedBox(height: ZodiannSpace.s1),
          Text(
            l.savedCount(count.requireValue, savedSquaresCap),
            style: styles.body.copyWith(color: s.text2),
          ),
        ],
      ],
    );
    final head = phone
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              heading,
              const SizedBox(height: ZodiannSpace.s3),
              saveButton,
            ],
          )
        : Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: heading),
              const SizedBox(width: ZodiannSpace.s4),
              saveButton,
            ],
          );

    final Widget body;
    if (saved.hasError) {
      body = _message(
        context,
        thumbnail: false,
        title: l.savedLoadError,
        action: ZodiannButton(
          label: l.savedLoadRetry,
          onPressed: () => ref.invalidate(savedSquaresProvider),
        ),
      );
    } else if (saved.hasValue && squares.isEmpty) {
      body = _message(
        context,
        thumbnail: true,
        title: l.savedEmptyTitle,
        text: l.savedEmptyBody,
        action: ZodiannButton(
          label: l.savedEmptyAction,
          icon: const ZodiannIcon(ZodiannIcons.grid),
          onPressed: () => context.go(AppRoute.square.path),
        ),
      );
    } else if (squares.isEmpty) {
      body = const SizedBox.shrink();
    } else {
      body = ZodiannPanel(
        clipBehavior: Clip.antiAlias,
        bodyPadding: EdgeInsets.zero,
        child: Column(
          children: [
            for (var i = 0; i < squares.length; i++) ...[
              if (i > 0)
                Container(height: ZodiannSize.hairline, color: s.lineSoft),
              _row(squares[i], phone),
            ],
          ],
        ),
      );
    }

    return SizedBox.expand(
      child: SingleChildScrollView(
        child: Padding(
          key: const ValueKey('saved-page'),
          padding: EdgeInsets.fromLTRB(
            padding.left,
            0,
            padding.right,
            padding.bottom,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxWidth),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  layout.gutter,
                  padding.top + (phone ? ZodiannSpace.s3 : ZodiannSpace.s6),
                  layout.gutter,
                  ZodiannSpace.s6,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(
                        top: ZodiannSpace.s4,
                        bottom: ZodiannSpace.s5,
                      ),
                      child: head,
                    ),
                    body,
                    const SizedBox(height: ZodiannSpace.s4),
                    Row(
                      children: [
                        ZodiannIcon(
                          ZodiannIcons.shield,
                          size: ZodiannSize.iconSmall,
                          color: s.text2,
                        ),
                        const SizedBox(width: ZodiannSpace.s3),
                        Flexible(
                          child: Text(
                            l.drawerOffline,
                            style: styles.label.copyWith(
                              fontWeight: FontWeight.w400,
                              color: s.text2,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// One row, keyed by the square so its edit state follows it when a refresh
  /// reorders the list.
  Widget _row(SquareConfig square, bool phone) {
    final onOpen = widget.onOpen;
    final onRename = widget.onRename;
    final editing = _editingId == square.id;
    // Cancelling is refused while the name is being written (the write would
    // still land), and a finished save closes only its own edit.
    void cancel() {
      if (!widget.renaming) setState(() => _editingId = null);
    }

    return SavedSquareRow(
      key: ValueKey(square.id),
      square: square,
      compact: phone,
      onOpen: onOpen == null ? null : () => onOpen(square),
      editing: editing,
      saving: widget.renaming,
      // The pencil starts the edit, or cancels it on the row being edited.
      onRename: onRename == null
          ? null
          : editing
          ? cancel
          : () => setState(() => _editingId = square.id),
      onDelete: widget.onDelete == null || _confirming
          ? null
          : () => _confirmDelete(square),
      onRenameCancel: cancel,
      onRenameSubmit: (name) async {
        final ok = await onRename!(square, name);
        if (ok && mounted && _editingId == square.id) {
          setState(() => _editingId = null);
        }
        return ok;
      },
    );
  }

  /// A centred panel: the empty state (with the thumbnail) or the read error.
  Widget _message(
    BuildContext context, {
    required bool thumbnail,
    required String title,
    String? text,
    required Widget action,
  }) {
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    return ZodiannPanel(
      bodyPadding: const EdgeInsets.symmetric(
        vertical: ZodiannSpace.s10,
        horizontal: ZodiannSpace.s6,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (thumbnail) ...[
            SavedSquareThumbnail(
              size: 5,
              highlights: defaultHighlightRules,
              extent: _emptyThumb,
            ),
            const SizedBox(height: ZodiannSpace.s3),
          ],
          Text(
            title,
            textAlign: TextAlign.center,
            style: styles.body.copyWith(
              fontWeight: FontWeight.w600,
              color: s.text,
            ),
          ),
          if (text != null) ...[
            const SizedBox(height: ZodiannSpace.s3),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _emptyBodyWidth),
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: styles.body.copyWith(color: s.text2),
              ),
            ),
          ],
          const SizedBox(height: ZodiannSpace.s3),
          action,
        ],
      ),
    );
  }
}
