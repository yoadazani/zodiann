import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_ui/shared_ui.dart' show ZodiannPanel;

import '../state/square_state.dart';
import 'square_cell_details_parts.dart';
import 'square_cell_facts.dart';

/// The details of the selected cell (ZOD-SQR-012, SQ-17): head, rows and the
/// highlight in a sentence.
///
/// It follows the screen state's selected cell and takes no room while none is
/// selected. It needs a `SquareTodayHost` above it. ZOD-SQR-020 places it.
class SquareCellDetails extends ConsumerWidget {
  /// The panel.
  const SquareCellDetails({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cell = ref.watch(squareStateProvider.select((s) => s.selectedCell));
    if (cell == null) return const SizedBox.shrink();
    final facts = SquareCellFacts.of(cell);
    return ZodiannPanel(
      bodyPadding: EdgeInsets.zero,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SquareCellHead(facts: facts),
          SquareCellRows(facts: facts),
          SquareCellLine(facts: facts),
        ],
      ),
    );
  }
}
