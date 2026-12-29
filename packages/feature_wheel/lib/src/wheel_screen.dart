import 'package:astro_core/astro_core.dart' show Body, EphemerisResult;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart'
    show
        ZodiannBreakpoint,
        ZodiannBreakpoints,
        ZodiannLayout,
        ZodiannLocalizations,
        ZodiannPanel,
        ZodiannPanelHead,
        ZodiannSpace,
        ZodiannSurfaces;

import 'crossings/wheel_crossings_panel.dart';
import 'notices/wheel_notice.dart';
import 'notices/wheel_notice_banner.dart';
import 'readout/wheel_readout_panel.dart';
import 'state/wheel_state.dart';
import 'table/wheel_positions_table.dart';
import 'time/wheel_clock.dart' show wheelTimeZoneProvider;
import 'time/wheel_positions.dart';
import 'time/wheel_step_control.dart';
import 'time/wheel_time_field.dart';
import 'time/wheel_transport_row.dart';
import 'wheel_drag_mode_bar.dart';
import 'wheel_drawing.dart';

/// The zodiac wheel screen (ZOD-WHL-025, MASTER §7.1, §7.3): the wheel panel
/// with its readout, the Time panel, the Positions table and the Degree
/// crossings panel, arranged for the view's width.
///
/// The page is one vertical, non-lazy scroll view: the crossings panel scrolls
/// it to the wheel (ZOD-WHL-022), which a lazy list would have unmounted. The
/// top `MediaQuery` padding the app shell gives its body is the top bar's
/// height, and the page starts below it.
///
/// It computes the body positions once per moment and hands the one map to the
/// drawing, the readout and the positions table. It watches only the moment,
/// the position source and the delta T forecast check, so a pointer move rebuilds the drawing, not the
/// page. Every part that holds state has a [GlobalKey], created once, so a
/// resize across a breakpoint moves it instead of rebuilding it.
class WheelScreen extends ConsumerStatefulWidget {
  /// The wheel screen.
  const WheelScreen({super.key});

  @override
  ConsumerState<WheelScreen> createState() => _WheelScreenState();
}

class _WheelScreenState extends ConsumerState<WheelScreen> {
  final WheelPositionsCache _cache = WheelPositionsCache();

  // The wheel panel's key is the one the crossings panel scrolls to.
  final GlobalKey _wheelKey = GlobalKey(debugLabel: 'wheel panel');
  final GlobalKey _drawingKey = GlobalKey(debugLabel: 'wheel drawing');
  final GlobalKey _fieldKey = GlobalKey(debugLabel: 'time field');
  final GlobalKey _stepKey = GlobalKey(debugLabel: 'step control');
  final GlobalKey _transportKey = GlobalKey(debugLabel: 'transport row');
  final GlobalKey _tableKey = GlobalKey(debugLabel: 'positions table');
  final GlobalKey _crossingsKey = GlobalKey(debugLabel: 'crossings panel');

  /// The 44 px step control adds 2 px above and below its 40 px track
  /// (ZOD-WHL-015); the Time panel's gap below it leaves them out.
  static const double _stepSlotMargin = 2;

  /// The drawing is at most this wide, centred in its stage (kit
  /// `.wheel-stage .wheel`).
  static const double _stageMaxWidth = wheelStageMaxWidth;

  /// The tablet's readout column (MASTER §7.1).
  static const double _readoutColumnWidth = 250;

  /// The desktop's end column, holding Time and Positions (MASTER §7.1).
  static const double _endColumnWidth = 470;

  @override
  Widget build(BuildContext context) {
    final moment = ref.watch(wheelStateProvider.select((s) => s.moment));
    final port = ref.watch(wheelEphemerisProvider);
    final results = _cache.resolve(port, moment);
    // The banner judges the results, so a failed position is never silent
    // (ZOD-NFR-017, D5, D6).
    final notice = wheelNoticeFor(
      results,
      deltaTForecast: ref.watch(wheelDeltaTForecastProvider)(moment),
    );

    // Only the size and the padding, so nothing else in `MediaQuery` rebuilds
    // the page.
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final layout = ZodiannLayout.of(context);
    final breakpoint = ZodiannBreakpoint.forWidth(size.width);
    final phone = breakpoint == ZodiannBreakpoint.phone;

    final gap = SizedBox(height: layout.panelGap);
    final wheel = _wheelPanel(context, results, breakpoint: breakpoint);
    final time = _timePanel(context, breakpoint: breakpoint);
    final positions = _positionsPanel(context, results);
    final crossings = WheelCrossingsPanel(
      key: _crossingsKey,
      wheelKey: _wheelKey,
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (notice != null) ...[
          WheelNoticeBanner(
            key: const ValueKey('wheel-notice'),
            notice: notice,
            zone: ref.watch(wheelTimeZoneProvider),
          ),
          gap,
        ],
        ...switch (breakpoint) {
          ZodiannBreakpoint.phone => [
            wheel,
            gap,
            time,
            gap,
            positions,
            gap,
            crossings,
          ],
          ZodiannBreakpoint.tablet => [
            wheel,
            gap,
            time,
            gap,
            // Positions and the crossings list sit two up.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: positions),
                SizedBox(width: layout.panelGap),
                Expanded(child: crossings),
              ],
            ),
          ],
          ZodiannBreakpoint.desktop => [
            // The wheel panel at the start side, Time and Positions stacked in
            // the 470 px end column; both take their own heights (the kit's
            // grid aligns them at the start).
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: wheel),
                SizedBox(width: layout.panelGap),
                SizedBox(
                  key: const ValueKey('wheel-end-column'),
                  width: _endColumnWidth,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [time, gap, positions],
                  ),
                ),
              ],
            ),
            gap,
            crossings,
          ],
        },
      ],
    );

    // The system's side and bottom insets (a cut-out, the navigation bar) are
    // kept clear outside the content box; the top inset is the top bar's
    // height, kept inside it so the page starts below the bar.
    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          padding.left,
          0,
          padding.right,
          padding.bottom,
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: ZodiannBreakpoints.contentMaxWidth,
            ),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                layout.gutter,
                padding.top + (phone ? ZodiannSpace.s3 : ZodiannSpace.s6),
                layout.gutter,
                ZodiannSpace.s6,
              ),
              child: content,
            ),
          ),
        ),
      ),
    );
  }

  /// The wheel panel: the drag-mode bar (its own head), then the drawing and
  /// the readout. The bar draws its own head and rule, so the panel adds no
  /// padding of its own.
  Widget _wheelPanel(
    BuildContext context,
    Map<Body, EphemerisResult> results, {
    required ZodiannBreakpoint breakpoint,
  }) {
    final surfaces = Theme.of(context).extension<ZodiannSurfaces>()!;
    final drawing = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: _stageMaxWidth),
        child: WheelDrawing(key: _drawingKey, results: results),
      ),
    );
    final readout = WheelReadoutPanel(longitudes: wheelLongitudes(results));
    final Widget body;
    if (breakpoint != ZodiannBreakpoint.tablet) {
      // Phone and desktop: the drawing, then the readout under a rule. The
      // kit's paddings differ: the phone's stage has none at its sides.
      final phone = breakpoint == ZodiannBreakpoint.phone;
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: phone
                ? const EdgeInsets.only(
                    top: ZodiannSpace.s3,
                    bottom: ZodiannSpace.s2,
                  )
                : const EdgeInsets.fromLTRB(
                    ZodiannSpace.s6,
                    ZodiannSpace.s5,
                    ZodiannSpace.s6,
                    ZodiannSpace.s3,
                  ),
            child: drawing,
          ),
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: surfaces.lineSoft)),
            ),
            child: Padding(
              padding: phone
                  ? const EdgeInsets.all(ZodiannSpace.s4)
                  : const EdgeInsets.fromLTRB(
                      ZodiannSpace.s6,
                      ZodiannSpace.s5,
                      ZodiannSpace.s6,
                      ZodiannSpace.s6,
                    ),
              child: readout,
            ),
          ),
        ],
      );
    } else {
      // Tablet: the readout in a 250 px column at the end side, set off by a
      // rule at its start edge. The rule is a positioned line over the row,
      // not a stretched child, because the page's height is unbounded.
      body = Stack(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(ZodiannSpace.s5),
                  child: drawing,
                ),
              ),
              SizedBox(
                key: const ValueKey('wheel-readout-column'),
                width: _readoutColumnWidth,
                child: Padding(
                  padding: const EdgeInsets.all(ZodiannSpace.s6),
                  child: readout,
                ),
              ),
            ],
          ),
          PositionedDirectional(
            top: 0,
            bottom: 0,
            end: _readoutColumnWidth - 1,
            width: 1,
            child: ColoredBox(color: surfaces.lineSoft),
          ),
        ],
      );
    }
    return ZodiannPanel(
      key: _wheelKey,
      bodyPadding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [const WheelDragModeBar(), body],
      ),
    );
  }

  /// The Time panel: the date field with Now, the step control and the
  /// transport row.
  Widget _timePanel(
    BuildContext context, {
    required ZodiannBreakpoint breakpoint,
  }) {
    // Only the tablet puts the step control beside the field.
    final stacked = breakpoint != ZodiannBreakpoint.tablet;
    final l = ZodiannLocalizations.of(context);
    const gap = ZodiannSpace.s4;
    final field = WheelTimeField(key: _fieldKey);
    final step = WheelStepControl(key: _stepKey);
    final transport = WheelTransportRow(key: _transportKey);
    return ZodiannPanel(
      head: ZodiannPanelHead(title: l.wheelTimeTitle),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (stacked) ...[
            field,
            const SizedBox(height: gap),
            step,
          ] else
            // Tablet: the field and the step control share a row (kit
            // `.time-body`, 1.2fr and 1fr, aligned at the bottom).
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(flex: 12, child: field),
                const SizedBox(width: gap),
                Expanded(flex: 10, child: step),
              ],
            ),
          const SizedBox(height: gap - _stepSlotMargin),
          transport,
        ],
      ),
    );
  }

  Widget _positionsPanel(
    BuildContext context,
    Map<Body, EphemerisResult> results,
  ) {
    final l = ZodiannLocalizations.of(context);
    return ZodiannPanel(
      head: ZodiannPanelHead(
        title: l.wheelPositionsTitle,
        meta: l.wheelPositionsCount(results.length),
      ),
      bodyPadding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: WheelPositionsTable(key: _tableKey, results: results),
    );
  }
}
