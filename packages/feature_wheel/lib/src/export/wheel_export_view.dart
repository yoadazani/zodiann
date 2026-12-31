import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart';

import '../readout/wheel_readout_panel.dart';
import '../state/wheel_state.dart';
import '../time/wheel_positions.dart';
import '../wheel_drawing.dart';

/// The logical width of the wheel image (ZOD-XLS-015, D7). It is below the
/// desktop breakpoint, so the wheel is always drawn with the compact
/// proportion table.
const double wheelExportWidth = 1080;

/// The wheel panel as the image export draws it (ZOD-XLS-015): the drawing and
/// the readout under it, on the theme's `surface`, at [wheelExportWidth].
///
/// It is the screen's own drawing and readout, from the same providers and the
/// same positions, with nothing to touch: no drag-mode bar, no notice banner,
/// no focus, gesture or scroll. Whatever theme it is built under is the one it
/// draws in, so the caller picks the theme of the image.
class WheelExportView extends ConsumerWidget {
  /// The export view of the wheel screen's current state.
  const WheelExportView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moment = ref.watch(wheelStateProvider.select((s) => s.moment));
    final results = computeWheelPositions(
      ref.watch(wheelEphemerisProvider),
      moment,
    );
    final surfaces = Theme.of(context).extension<ZodiannSurfaces>()!;
    // The width is fixed, so the drawing and the readout choose their layout
    // from it and not from the window the app happens to be in.
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: media.copyWith(size: Size(wheelExportWidth, media.size.height)),
      child: SizedBox(
        width: wheelExportWidth,
        child: ColoredBox(
          key: const Key('wheel-export-surface'),
          color: surfaces.surface,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(
                  ZodiannSpace.s6,
                  ZodiannSpace.s5,
                  ZodiannSpace.s6,
                  ZodiannSpace.s3,
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: wheelStageMaxWidth,
                    ),
                    child: WheelDrawing(results: results, interactive: false),
                  ),
                ),
              ),
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(top: BorderSide(color: surfaces.lineSoft)),
                ),
                child: Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(
                    ZodiannSpace.s6,
                    ZodiannSpace.s5,
                    ZodiannSpace.s6,
                    ZodiannSpace.s6,
                  ),
                  child: WheelReadoutPanel(
                    longitudes: wheelLongitudes(results),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
