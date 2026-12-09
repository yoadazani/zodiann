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
import 'readout/wheel_readout_panel.dart';
import 'state/wheel_state.dart';
import 'table/wheel_positions_table.dart';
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
/// drawing, the readout and the positions table. It watches only the moment
/// and the position source, so a pointer move rebuilds the drawing, not the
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

  @override
  Widget build(BuildContext context) {
    final moment = ref.watch(wheelStateProvider.select((s) => s.moment));
    final port = ref.watch(wheelEphemerisProvider);
    final results = _cache.resolve(port, moment);

    final media = MediaQuery.of(context);
    final layout = ZodiannLayout.of(context);
    final phone =
        ZodiannBreakpoint.forWidth(media.size.width) == ZodiannBreakpoint.phone;

    final gap = SizedBox(height: layout.panelGap);
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _wheelPanel(context, results),
        gap,
        _timePanel(context, layout),
        gap,
        _positionsPanel(context, results),
        gap,
        WheelCrossingsPanel(key: _crossingsKey, wheelKey: _wheelKey),
      ],
    );

    return SingleChildScrollView(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: ZodiannBreakpoints.contentMaxWidth,
          ),
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(
              layout.gutter,
              media.padding.top + (phone ? ZodiannSpace.s3 : ZodiannSpace.s6),
              layout.gutter,
              ZodiannSpace.s6,
            ),
            child: content,
          ),
        ),
      ),
    );
  }

  /// The wheel panel: the drag-mode bar (its own head), the drawing in its
  /// stage, and the readout under a `line-soft` rule. The bar draws its own
  /// head and rule, so the panel adds no padding of its own.
  Widget _wheelPanel(BuildContext context, Map<Body, EphemerisResult> results) {
    final surfaces = Theme.of(context).extension<ZodiannSurfaces>()!;
    final stage = Padding(
      padding: const EdgeInsets.only(
        top: ZodiannSpace.s3,
        bottom: ZodiannSpace.s2,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _stageMaxWidth),
          child: WheelDrawing(key: _drawingKey, results: results),
        ),
      ),
    );
    final readout = DecoratedBox(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: surfaces.lineSoft)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(ZodiannSpace.s4),
        child: WheelReadoutPanel(longitudes: wheelLongitudes(results)),
      ),
    );
    return ZodiannPanel(
      key: _wheelKey,
      bodyPadding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [const WheelDragModeBar(), stage, readout],
      ),
    );
  }

  /// The drawing is at most this wide, centred in its stage (kit
  /// `.wheel-stage .wheel`).
  static const double _stageMaxWidth = 680;

  /// The Time panel: the date field with Now, the step control and the
  /// transport row, one under the other.
  Widget _timePanel(BuildContext context, ZodiannLayout layout) {
    final l = ZodiannLocalizations.of(context);
    const gap = ZodiannSpace.s4;
    return ZodiannPanel(
      head: ZodiannPanelHead(title: l.wheelTimeTitle),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WheelTimeField(key: _fieldKey),
          SizedBox(height: gap),
          WheelStepControl(key: _stepKey),
          SizedBox(height: gap - _stepSlotMargin),
          WheelTransportRow(key: _transportKey),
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
