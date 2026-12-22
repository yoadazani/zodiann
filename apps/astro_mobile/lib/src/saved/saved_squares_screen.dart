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
class SavedSquaresScreen extends ConsumerWidget {
  /// The screen. [onSave] is the Save button's action (ZOD-DAT-002); `null`
  /// shows the button disabled.
  const SavedSquaresScreen({super.key, this.onSave, this.onOpen});

  /// Saves the current square.
  final VoidCallback? onSave;

  /// Opens a saved square on the Square screen (ZOD-DAT-005); `null` shows
  /// every Open action disabled.
  final void Function(SquareConfig square)? onOpen;

  // `saved.html`: `.content { max-width: 1080px }`.
  static const double _maxWidth = 1080;
  // `.empty p { max-width: 40ch }`, in logical pixels at the body size.
  static const double _emptyBodyWidth = 320;
  static const double _emptyThumb = 64;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
    final squares = saved.value ?? const <SquareConfig>[];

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
        // A failed read shows no count: "0 of 100" would read as "nothing saved".
        if (!saved.hasError) ...[
          const SizedBox(height: ZodiannSpace.s1),
          Text(
            l.savedCount(squares.length, savedSquaresCap),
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
              SavedSquareRow(
                square: squares[i],
                compact: phone,
                onOpen: onOpen == null ? null : () => onOpen!(squares[i]),
              ),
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
