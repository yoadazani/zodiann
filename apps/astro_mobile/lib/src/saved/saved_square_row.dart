import 'package:feature_square/feature_square.dart' show squareTimeZoneProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'saved_square_text.dart';
import 'saved_square_thumbnail.dart';

/// One saved square in the Saved squares list (ZOD-DAT-001; MASTER §9,
/// `screens/03-*`): thumbnail, name, mode tag, size and anchor, "Updated" and
/// the Open, rename and delete actions.
///
/// An action whose callback is `null` is shown disabled; ZOD-DAT-003 to 005
/// pass the callbacks. [compact] is the phone layout: a smaller thumbnail, no
/// "Updated", and one overflow (⋮) button in place of the three actions.
/// The row draws no divider; the list does.
class SavedSquareRow extends ConsumerWidget {
  /// A row for [square].
  const SavedSquareRow({
    super.key,
    required this.square,
    required this.compact,
    this.onOpen,
    this.onRename,
    this.onDelete,
  });

  /// The square shown.
  final SquareConfig square;

  /// The phone layout.
  final bool compact;

  /// Opens the square on the Square screen (ZOD-DAT-005).
  final VoidCallback? onOpen;

  /// Starts renaming (ZOD-DAT-003).
  final VoidCallback? onRename;

  /// Starts deleting (ZOD-DAT-004).
  final VoidCallback? onDelete;

  // `saved.html`: the grid is `56px | 1fr | 150px | auto`.
  static const double _thumbColumn = 56;
  static const double _thumbCompact = 44;
  static const double _updatedWidth = 150;
  static const double _wideBreak = 900;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ZodiannLocalizations.of(context);
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    final hebrew = Localizations.localeOf(context).languageCode == 'he';
    final zone = ref.watch(squareTimeZoneProvider);

    final modeName = switch (square.mode) {
      SquareMode.numbers => l.squareModeNumbers,
      SquareMode.dates => l.squareModeDates,
      SquareMode.datetime => l.squareModeDateTime,
    };
    final anchor = savedAnchorText(square, hebrew: hebrew);
    final metaStyle = (compact ? styles.label : styles.small).copyWith(
      fontWeight: FontWeight.w400,
      color: s.text2,
    );
    final nameStyle = (compact ? styles.body : styles.panelTitle).copyWith(
      fontWeight: FontWeight.w500,
      color: s.text,
    );

    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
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
              Text(l.savedAnchorMeta(anchor), style: metaStyle),
          ],
        ),
      ],
    );

    final thumb = SavedSquareThumbnail(
      size: square.size,
      highlights: square.highlights,
      extent: compact ? _thumbCompact : SavedSquareThumbnail.defaultExtent,
    );

    if (compact) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: ZodiannSpace.s4,
          vertical: ZodiannSpace.s3,
        ),
        child: Row(
          children: [
            thumb,
            const SizedBox(width: ZodiannSpace.s3),
            Expanded(child: text),
            const SizedBox(width: ZodiannSpace.s3),
            _OverflowMenu(
              name: square.name,
              onOpen: onOpen,
              onRename: onRename,
              onDelete: onDelete,
            ),
          ],
        ),
      );
    }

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
          savedUpdatedText(square.updatedAt, zone),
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
              ZodiannButton(
                label: l.savedOpen,
                size: ZodiannButtonSize.small,
                onPressed: onOpen,
              ),
              const SizedBox(width: ZodiannSpace.s2),
              ZodiannIconButton(
                icon: const ZodiannIcon(ZodiannIcons.pencil),
                semanticLabel: l.savedRename(square.name),
                onPressed: onRename,
              ),
              const SizedBox(width: ZodiannSpace.s2),
              ZodiannIconButton(
                icon: const ZodiannIcon(ZodiannIcons.trash),
                semanticLabel: l.savedDelete(square.name),
                onPressed: onDelete,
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
