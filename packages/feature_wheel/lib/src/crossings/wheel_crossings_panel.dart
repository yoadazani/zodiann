import 'package:astro_core/astro_core.dart'
    show
        CrossingEphemerisFailure,
        CrossingQueryFailed,
        CrossingQueryRejected,
        CrossingQueryRejectionReason,
        CrossingQuerySuccess,
        CrossingUnexplainedJump,
        CrossingUnshownReversal,
        OutOfCoveredRange,
        OutsideSupportedRange;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../state/wheel_state.dart';
import '../time/wheel_clock.dart';
import '../time/wheel_time_format.dart';
import 'crossing_filter.dart';
import 'crossing_search.dart';
import 'crossing_search_provider.dart';
import 'wheel_crossing_filters.dart';
import 'wheel_crossing_results.dart';

/// The degree-crossings panel (ZOD-WHL-021, WH-16 to WH-18, WH-20): the title
/// and the total, the filters, and the rows that match them. Needs a bounded
/// width.
///
/// The rows are computed by [wheelCrossingSearchProvider], again only when the
/// filter changes, and are kept here: they are derived and never stored. A
/// rejection or a failure is said in words, never shown as an empty table. The
/// Export button is ZOD-XLS-013's.
class WheelCrossingsPanel extends ConsumerStatefulWidget {
  /// The panel.
  const WheelCrossingsPanel({super.key});

  @override
  ConsumerState<WheelCrossingsPanel> createState() =>
      _WheelCrossingsPanelState();
}

class _WheelCrossingsPanelState extends ConsumerState<WheelCrossingsPanel> {
  late final CrossingSearch _search;

  @override
  void initState() {
    super.initState();
    _search = CrossingSearch(ref.read(wheelCrossingSearchProvider))
      ..addListener(() => setState(() {}));
    // Only the filter: playback changes the rest of the state continually.
    ref.listenManual(
      wheelStateProvider.select((s) => s.crossingFilter),
      (_, filter) => _search.request(
        crossingQueryFor(filter, ref.read(wheelTimeZoneProvider)),
      ),
      fireImmediately: true,
    );
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  String _outsideSupported(ZodiannLocalizations l10n) {
    final hebrew = Localizations.localeOf(context).languageCode == 'he';
    final bounds = crossingDateBounds(ref.read(wheelTimeZoneProvider));
    return l10n.rangeOutsideSupported(
      formatWallDate(bounds.first, hebrew: hebrew),
      formatWallDate(bounds.last, hebrew: hebrew),
    );
  }

  /// Why the core would not search the filter's dates. Its reason is not
  /// enough: a day the zone skipped reads as an end before its start.
  String _rejection(ZodiannLocalizations l10n) {
    final filter = ref.read(wheelStateProvider).crossingFilter;
    final problem = checkCrossingDates(
      filter.from,
      filter.to,
      ref.read(wheelTimeZoneProvider),
    );
    return problem == CrossingQueryRejectionReason.outsideSupportedRange
        ? _outsideSupported(l10n)
        : l10n.crossingsDatesNotSearchable;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = ZodiannLocalizations.of(context);
    String? counter;
    Widget? rows;
    var message = '';
    switch (_search.state) {
      case CrossingSearchComputing():
        message = l10n.crossingsComputing;
      case CrossingSearchError():
        message = l10n.crossingsFailed;
      case CrossingSearchDone(:final result):
        switch (result) {
          case CrossingQuerySuccess(rows: final found, :final total):
            counter = l10n.crossingsCount(total);
            if (found.isEmpty) {
              message = l10n.crossingsNone;
            } else {
              rows = WheelCrossingResults(rows: found, onSelected: (_) {});
            }
          case CrossingQueryRejected():
            message = _rejection(l10n);
          case CrossingQueryFailed(:final failure):
            message = switch (failure) {
              CrossingEphemerisFailure(failure: OutsideSupportedRange()) =>
                _outsideSupported(l10n),
              CrossingEphemerisFailure(failure: OutOfCoveredRange()) =>
                l10n.rangeDataUnavailable,
              CrossingUnshownReversal() ||
              CrossingUnexplainedJump() => l10n.crossingsFailed,
            };
        }
    }
    return ZodiannPanel(
      bodyPadding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      head: ZodiannPanelHead(title: l10n.crossingsTitle, meta: counter),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [const WheelCrossingFilters(), rows ?? _Message(message)],
      ),
    );
  }
}

/// One line in place of the rows, announced when it changes.
class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.all(ZodiannSpace.s5),
      child: Semantics(
        liveRegion: true,
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: theme.extension<ZodiannTextStyles>()!.small.copyWith(
            color: theme.extension<ZodiannSurfaces>()!.text2,
          ),
        ),
      ),
    );
  }
}
