import 'package:astro_mobile/src/about/about_table_panel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// The About screen's "Method settings" panel (ZOD-ABT-003; kit `about.html`
/// `meth`; specification "Computation settings that must be fixed and
/// documented"): a panel head over a two-column table of the seven fixed
/// computation parameters and their values.
///
/// The rows are the kit's wording, which shortens the specification's table
/// and drops its Note column (plan D2). The Date range row keeps the
/// specification's phrasing and shows no year (D22, plan D3). The values are
/// fixed text for now: the lunar node reads "Mean" until ZOD-SET-006 adds the
/// node-type and source settings (plan D1).
///
/// The "UTC" and "ΔT" in the Hebrew build are isolated at render time by
/// [AboutTablePanel] (ZOD-L10-006). The table's look is [AboutTablePanel]'s.
class AboutMethodPanel extends StatelessWidget {
  /// The panel.
  const AboutMethodPanel({super.key});

  // The screenshot's Parameter column is about 148 of 594 and Value about 445:
  // 1 : 3 (the Parameter text "Reference frame" wraps).
  static const List<double> _flex = [1, 3];

  // The phone mockup gives the Parameter column the same quarter (its names wrap
  // to two lines); the share is settled against that render
  // (plan D5) and a test pins it.
  static const List<double> _phoneFlex = [1, 3];

  @override
  Widget build(BuildContext context) {
    final l = ZodiannLocalizations.of(context);
    return AboutTablePanel(
      title: l.aboutMethodTitle,
      headers: [l.aboutMethodColParameter, l.aboutMethodColValue],
      flex: _flex,
      phoneFlex: _phoneFlex,
      rows: [
        [l.aboutMethodViewpointName, l.aboutMethodViewpointValue],
        [l.aboutMethodPositionTypeName, l.aboutMethodPositionTypeValue],
        [l.aboutMethodReferenceFrameName, l.aboutMethodReferenceFrameValue],
        [l.aboutMethodLunarNodeName, l.aboutMethodLunarNodeValue],
        [l.aboutMethodTimeName, l.aboutMethodTimeValue],
        [l.aboutMethodDateRangeName, l.aboutMethodDateRangeValue],
        [l.aboutMethodRetrogradeName, l.aboutMethodRetrogradeValue],
      ],
    );
  }
}
