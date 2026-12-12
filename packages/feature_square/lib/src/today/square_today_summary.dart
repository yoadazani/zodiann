import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart'
    show
        ZodiannLocalizations,
        ZodiannSurfaces,
        ZodiannTag,
        ZodiannTagVariant,
        ZodiannTextStyles;

import 'square_today_host.dart';

/// Between the tag and the number (kit: a space and a 6 px margin).
const double _tagGap = 10;

/// The summary row's "Today" tag and today's cell number (ZOD-SQR-009, SQ-7).
///
/// It shows whenever there is a today, even one beyond the current square, and
/// takes no room otherwise. It needs a [SquareTodayHost] above it and rebuilds
/// only when the number changes. `SquareControlsPanel` places it.
class SquareTodaySummary extends StatelessWidget {
  /// The tag and number.
  const SquareTodaySummary({super.key});

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<int?>(
    valueListenable: SquareTodayHost.of(context),
    builder: (context, cell, _) {
      if (cell == null) return const SizedBox.shrink();
      final theme = Theme.of(context);
      final l10n = ZodiannLocalizations.of(context);
      return Wrap(
        spacing: _tagGap,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ZodiannTag(variant: ZodiannTagVariant.today, label: l10n.tagToday),
          // Its own node, so a merged reading says the tag first.
          Semantics(
            container: true,
            child: Text(
              l10n.squareTodayCellNumber(cell),
              style: theme.extension<ZodiannTextStyles>()!.small.copyWith(
                color: theme.extension<ZodiannSurfaces>()!.text2,
              ),
            ),
          ),
        ],
      );
    },
  );
}
