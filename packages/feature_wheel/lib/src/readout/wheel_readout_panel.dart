import 'package:astro_core/astro_core.dart' show Body;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'aspect_legend.dart';
import 'under_pointer_readout.dart';

/// The "Under the pointer" readout with the aspect legend (ZOD-WHL-008,
/// MASTER §7.3, wheel.html `.readout`): the legend beside the readout on
/// desktop, level with its bottom edge, and below it on tablet and phone.
///
/// The placement follows the screen's breakpoint, not this widget's width. The
/// panel's padding, its rule and the tablet's 250 px column belong to the
/// screen layout (ZOD-WHL-025). Pass it no intrinsic-sizing parent: the
/// readout and the phone legend measure their width.
class WheelReadoutPanel extends StatelessWidget {
  /// A readout over the bodies at [longitudes], with the legend.
  const WheelReadoutPanel({super.key, required this.longitudes});

  /// The ecliptic longitude of each body to consider, in degrees.
  final Map<Body, double> longitudes;

  @override
  Widget build(BuildContext context) {
    final readout = UnderPointerReadout(longitudes: longitudes);
    const legend = AspectLegend();
    return switch (ZodiannBreakpoint.forWidth(
      MediaQuery.sizeOf(context).width,
    )) {
      ZodiannBreakpoint.desktop => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: ZodiannSpace.s5,
        children: [
          Expanded(child: readout),
          legend,
        ],
      ),
      ZodiannBreakpoint.tablet => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: ZodiannSpace.s5,
        children: [readout, legend],
      ),
      ZodiannBreakpoint.phone => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: ZodiannSpace.s4,
        children: [readout, legend],
      ),
    };
  }
}
