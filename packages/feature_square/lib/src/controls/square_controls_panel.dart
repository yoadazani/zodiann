import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart'
    show
        ZodiannLayout,
        ZodiannPanel,
        ZodiannSize,
        ZodiannSpace,
        ZodiannSurfaces;

import '../state/square_state.dart';
import '../today/square_today_summary.dart';
import 'square_anchor_field.dart';
import 'square_cells_summary.dart';
import 'square_mode_field.dart';
import 'square_show_today_button.dart';
import 'square_size_field.dart';

/// The Square screen's controls panel (MASTER §8.1, ZOD-SQR-019): Mode,
/// Anchor, Size, Cells and "Show up to today / now" in one wrapping row, then
/// a rule and the summary row. Anchor and the button are there in the date
/// modes only. On a phone every control takes a line of its own.
///
/// It needs a `SquareTodayHost` above it (ZOD-SQR-009).
class SquareControlsPanel extends ConsumerWidget {
  /// The panel.
  const SquareControlsPanel({super.key, this.onReveal});

  /// Passed to `SquareShowTodayButton.onReveal`.
  final ValueChanged<int>? onReveal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = ZodiannLayout.of(context) == ZodiannLayout.phone;
    final dated = ref.watch(
      squareStateProvider.select((s) => s.mode != SquareMode.numbers),
    );
    final surfaces = Theme.of(context).extension<ZodiannSurfaces>()!;
    final side = phone ? ZodiannSpace.s4 : ZodiannSpace.s5;

    // Keyed, so a mode without an anchor does not recreate its neighbours.
    Widget item(String name, Widget child) => SizedBox(
      key: ValueKey('square-controls-$name'),
      width: phone ? double.infinity : null,
      child: child,
    );
    // A text field beside controls that sit in touch slots.
    Widget aligned(Widget child) => Padding(
      padding: const EdgeInsets.only(bottom: ZodiannSize.fieldSlotInset),
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        widthFactor: 1,
        heightFactor: 1,
        child: child,
      ),
    );

    return ZodiannPanel(
      bodyPadding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              vertical: ZodiannSpace.s4,
              horizontal: side,
            ),
            child: SquareSizeField(
              arrange: (size, cells) => SquareShowTodayButton(
                onReveal: onReveal,
                arrange: (button, banner) => Wrap(
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: ZodiannSpace.s6,
                  runSpacing: ZodiannSpace.s4,
                  children: [
                    item('mode', const SquareModeField()),
                    if (dated) item('anchor', const SquareAnchorField()),
                    item('size', size),
                    item('cells', aligned(cells)),
                    if (button != null) item('show', button),
                    if (banner != null)
                      SizedBox(
                        key: const ValueKey('square-controls-banner'),
                        width: double.infinity,
                        child: banner,
                      ),
                  ],
                ),
              ),
            ),
          ),
          ColoredBox(
            key: const ValueKey('square-controls-rule'),
            color: surfaces.lineSoft,
            child: const SizedBox(height: ZodiannSize.hairline),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              vertical: ZodiannSize.summaryRowPaddingBlock,
              horizontal: side,
            ),
            child: const Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: ZodiannSpace.s5,
              children: [
                SquareCellsSummary(),
                MergeSemantics(child: SquareTodaySummary()),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
