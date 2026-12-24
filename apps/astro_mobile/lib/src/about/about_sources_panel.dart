import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// The About screen's "Computation sources" panel (ZOD-ABT-002; kit
/// `about.html`, Appendix F): a panel head over a three-column table of the
/// four position sources, their role and their accuracy.
///
/// The rows are the kit's wording, which follows the task file and shortens
/// the specification's table ("Data sources, in order of priority"); see the
/// plan's decision D2. The cells wrap and sit at the top of their row with
/// 10 above and below (kit `.tbl td { white-space: normal; padding-block:
/// 10px; vertical-align: top }`), through the shared table's
/// [ZodiannTableCellAlign.top]. The first column is weight 500 in the text
/// colour; the other two are `text-2` (the kit's `.muted`).
///
/// The Latin names in the Hebrew build are not isolated here: that is
/// ZOD-L10-006's job (ZOD-ABT-002 criterion 2).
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
    final surfaces = Theme.of(context).extension<ZodiannSurfaces>()!;
    final phone = ZodiannLayout.of(context) == ZodiannLayout.phone;
    // The kit narrows the table's padding on a phone; the shared compact
    // density is the nearest (10, not the kit's 12; accepted in the plan, D4).
    final density = phone
        ? ZodiannTableDensity.compact
        : ZodiannTableDensity.regular;
    final flex = phone ? _phoneFlex : _flex;
    final columns = [
      ZodiannTableColumn(label: l.aboutSourcesColSource, flex: flex[0]),
      ZodiannTableColumn(label: l.aboutSourcesColRole, flex: flex[1]),
      ZodiannTableColumn(label: l.aboutSourcesColAccuracy, flex: flex[2]),
    ];

    ZodiannTableRow row(String name, String role, String accuracy) {
      final muted = TextStyle(color: surfaces.text2);
      return ZodiannTableRow(
        cells: [
          // The kit's `td:first-child { font-weight: 500 }`.
          Text(name, style: const TextStyle(fontWeight: FontWeight.w500)),
          Text(role, style: muted),
          Text(accuracy, style: muted),
        ],
      );
    }

    return ZodiannPanel(
      head: ZodiannPanelHead(title: l.aboutSourcesTitle),
      // The table runs edge to edge; the clip keeps the last row inside the
      // panel's rounded corner.
      bodyPadding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ZodiannTable(
        columns: columns,
        density: density,
        cellAlign: ZodiannTableCellAlign.top,
        rows: [
          row(
            l.aboutSourceSwissName,
            l.aboutSourceSwissRole,
            l.aboutSourceSwissAccuracy,
          ),
          row(
            l.aboutSourceMoshierName,
            l.aboutSourceMoshierRole,
            l.aboutSourceMoshierAccuracy,
          ),
          row(
            l.aboutSourceEngineName,
            l.aboutSourceEngineRole,
            l.aboutSourceEngineAccuracy,
          ),
          row(
            l.aboutSourceHorizonsName,
            l.aboutSourceHorizonsRole,
            l.aboutSourceHorizonsAccuracy,
          ),
        ],
      ),
    );
  }
}
