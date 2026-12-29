import 'package:astro_core/astro_core.dart' show Body, EphemerisResult;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart'
    show
        ZodiannBreakpoints,
        ZodiannIcon,
        ZodiannIcons,
        ZodiannLocalizations,
        ZodiannEntityNames,
        ZodiannSize,
        ZodiannSurfaces,
        ZodiannTextStyles;

import 'canvas/aspect_chords_layer.dart';
import 'canvas/body_markers_layer.dart';
import 'canvas/body_spread.dart';
import 'canvas/degree_scale_layer.dart';
import 'canvas/inner_disc_layer.dart';
import 'canvas/pointer_layer.dart';
import 'canvas/sign_ring_layer.dart';
import 'canvas/wheel_canvas.dart';
import 'canvas/wheel_layer.dart';
import 'geometry/wheel_proportions.dart';
import 'state/wheel_state.dart';
import 'time/wheel_positions.dart';
import 'wheel_drag_surface.dart';

/// The widest the wheel stage is drawn (kit `.wheel-stage .wheel`), shared by
/// the screen and the image export (ZOD-XLS-015).
const double wheelStageMaxWidth = 680;

/// The wheel drawing (ZOD-WHL-001): the wheel canvas on the
/// screen's one provider.
///
/// A view wider than 1100 draws the desktop proportion table with the 11°
/// display spread; 1100 and narrower draws the compact table (MASTER §7.2)
/// with 16° (ZOD-WHL-024), as the design kit does. It adds no `ProviderScope`:
/// it uses the app's root scope (ARCH-3). WHL-025 builds the screen layout
/// around it.
///
/// It computes the body positions for the state's moment through
/// `wheelEphemerisProvider` (ZOD-WHL-014), keeps them while neither the port
/// nor the moment changes (a pointer drag never asks the port again), and
/// draws them as the body markers. A body whose position failed has no marker,
/// so a line under the wheel names it.
class WheelDrawing extends ConsumerStatefulWidget {
  /// The wheel drawing.
  const WheelDrawing({super.key, this.results, this.interactive = true});

  /// The body positions to draw, when the screen has already computed them
  /// for the state's moment (ZOD-WHL-025): the screen computes them once for
  /// the drawing, the positions table and the readout. Null makes the drawing
  /// resolve its own through `wheelEphemerisProvider`.
  final Map<Body, EphemerisResult>? results;

  /// Whether the wheel takes the finger, the keys and the focus (ZOD-WHL-010,
  /// ZOD-WHL-012). False draws the canvas alone, with no focus node, gesture
  /// recognizer, focus ring or semantics: the image export (ZOD-XLS-015) draws
  /// the wheel as it is shown, with nothing to touch.
  final bool interactive;

  @override
  ConsumerState<WheelDrawing> createState() => _WheelDrawingState();
}

class _WheelDrawingState extends ConsumerState<WheelDrawing> {
  // The three fixed layers are const: they have no `==`, so a non-const
  // instance would force a repaint on every rebuild.
  static const List<WheelLayer> _fixed = [
    SignRingLayer(),
    DegreeScaleLayer(),
    InnerDiscLayer(),
  ];

  final WheelPositionsCache _cache = WheelPositionsCache();
  Map<Body, EphemerisResult>? _results;
  double? _separation;
  List<WheelLayer> _layers = _fixed;
  List<Body> _failed = const [];

  void _refresh(Map<Body, EphemerisResult> results, double separation) {
    if (identical(results, _results) && separation == _separation) return;
    _results = results;
    _separation = separation;
    _failed = wheelFailedBodies(results);
    _layers = [
      ..._fixed,
      // After the inner disc, before the bodies: the dots paint over the chord ends.
      AspectChordsLayer(wheelAspectChords(results)),
      BodyMarkersLayer(wheelMarkers(results, separation: separation)),
      const PointerLayer(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(wheelStateProvider);
    final port = ref.watch(wheelEphemerisProvider);
    // One width decision picks both, so they cannot disagree.
    final compact =
        MediaQuery.sizeOf(context).width <= ZodiannBreakpoints.desktop;
    final proportions = compact
        ? WheelProportions.compact
        : WheelProportions.desktop;
    _refresh(
      widget.results ?? _cache.resolve(port, state.moment),
      compact ? BodySpread.compactSeparation : BodySpread.desktopSeparation,
    );
    final canvas = WheelCanvas(
      proportions: proportions,
      state: state,
      layers: _layers,
    );
    final wheel = widget.interactive
        ? WheelDragSurface(proportions: proportions, child: canvas)
        : canvas;
    if (_failed.isEmpty) return wheel;
    final notice = _PositionsUnavailable(bodies: _failed);
    return LayoutBuilder(
      builder: (context, constraints) => Column(
        mainAxisSize: constraints.hasBoundedHeight
            ? MainAxisSize.max
            : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (constraints.hasBoundedHeight) Expanded(child: wheel) else wheel,
          notice,
        ],
      ),
    );
  }
}

/// The line that names the bodies with no position (ZOD-WHL-014, D10): the
/// field error row's look (alert icon, 12 px `danger` text), announced to a
/// screen reader. A design gap: no reference shows it.
class _PositionsUnavailable extends StatelessWidget {
  const _PositionsUnavailable({required this.bodies});

  final List<Body> bodies;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final surfaces = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    final l10n = ZodiannLocalizations.of(context);
    final text = l10n.wheelPositionsUnavailable(
      bodies.map(l10n.bodyName).join(', '),
    );
    return Padding(
      padding: const EdgeInsets.only(top: ZodiannSize.fieldGap),
      child: Semantics(
        container: true,
        liveRegion: true,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ExcludeSemantics(
              child: ZodiannIcon(
                ZodiannIcons.alert,
                size: ZodiannSize.iconSmall,
                color: surfaces.danger,
              ),
            ),
            const SizedBox(width: ZodiannSize.fieldGap),
            Expanded(
              child: Text(
                text,
                style: styles.label.copyWith(
                  color: surfaces.danger,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
