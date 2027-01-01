import 'package:astro_mobile/src/about/about_table_panel.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// The About screen's "Computation sources" panel (ZOD-ABT-002; kit
/// `about.html`, Appendix F): a panel head over a three-column table of the
/// four position sources, their role and their accuracy.
///
/// The rows are the kit's wording, which follows the task file and shortens
/// the specification's table ("Data sources, in order of priority"); see the
/// plan's decision D2. The table's look is [AboutTablePanel]'s.
///
/// The Latin names in the Hebrew build are isolated at render time by
/// [AboutTablePanel] (ZOD-L10-006, ZOD-ABT-002 criterion 2); the strings are
/// unchanged.
class AboutSourcesPanel extends StatelessWidget {
  /// The panel.
  const AboutSourcesPanel({super.key});

  // The screenshot's columns are Source 197 : Role 244 : Accuracy 152 of 594
  // at desktop (the Role column is the widest). They are not a token; 4 : 5 : 3
  // is the nearest share, and a test pins it.
  static const List<double> _flex = [4, 5, 3];

  // On a phone the kit's auto layout gives the Source column more of the
  // width (about 36 : 34 : 29 in the mockup), so a source name wraps to two
  // lines, not three.
  static const List<double> _phoneFlex = [4, 4, 3];

  @override
  Widget build(BuildContext context) {
    final l = ZodiannLocalizations.of(context);
    return AboutTablePanel(
      title: l.aboutSourcesTitle,
      headers: [
        l.aboutSourcesColSource,
        l.aboutSourcesColRole,
        l.aboutSourcesColAccuracy,
      ],
      flex: _flex,
      phoneFlex: _phoneFlex,
      rows: [
        [
          l.aboutSourceSwissName,
          l.aboutSourceSwissRole,
          l.aboutSourceSwissAccuracy,
        ],
        [
          l.aboutSourceMoshierName,
          l.aboutSourceMoshierRole,
          l.aboutSourceMoshierAccuracy,
        ],
        [
          l.aboutSourceEngineName,
          l.aboutSourceEngineRole,
          l.aboutSourceEngineAccuracy,
        ],
        [
          l.aboutSourceHorizonsName,
          l.aboutSourceHorizonsRole,
          l.aboutSourceHorizonsAccuracy,
        ],
      ],
    );
  }
}
