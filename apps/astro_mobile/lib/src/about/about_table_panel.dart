import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// A titled About panel holding one table (ZOD-ABT-002, ZOD-ABT-003; kit
/// `about.html` `.panel` with a `.tbl`): a panel head over a table whose cells
/// wrap and sit at the top of their row with 10 above and below (kit `.tbl td
/// { white-space: normal; padding-block: 10px; vertical-align: top }`),
/// through the shared table's [ZodiannTableCellAlign.top].
///
/// The first column is weight 500 in the text colour; the others are `text-2`
/// (the kit's `td:first-child` and `.muted`). The compact density is used on a
/// phone (the kit narrows the table's padding there; the shared compact
/// density is the nearest, 10 rather than the kit's 12).
///
/// Each cell is drawn through [BidiIsolate.latinRuns] (ZOD-L10-006, L-7): a
/// Latin run in a Hebrew cell is one left-to-right unit, at render time, so the
/// strings and their copy tests are unchanged.
class AboutTablePanel extends StatelessWidget {
  /// A panel titled [title] with one column per entry of [headers].
  ///
  /// [flex] and [phoneFlex] give each column's share of the width on a wider
  /// layout and on a phone; both hold one entry per header. Every row of
  /// [rows] holds one string per header.
  const AboutTablePanel({
    required this.title,
    required this.headers,
    required this.flex,
    required this.phoneFlex,
    required this.rows,
    super.key,
  });

  /// The panel head's title.
  final String title;

  /// The column header labels, in order.
  final List<String> headers;

  /// The column shares at tablet and desktop widths.
  final List<double> flex;

  /// The column shares on a phone.
  final List<double> phoneFlex;

  /// The table rows; each holds one cell text per column.
  final List<List<String>> rows;

  @override
  Widget build(BuildContext context) {
    final surfaces = Theme.of(context).extension<ZodiannSurfaces>()!;
    final phone = ZodiannLayout.of(context) == ZodiannLayout.phone;
    final shares = phone ? phoneFlex : flex;
    final muted = TextStyle(color: surfaces.text2);

    return ZodiannPanel(
      head: ZodiannPanelHead(title: title),
      // The table runs edge to edge; the clip keeps the last row inside the
      // panel's rounded corner.
      bodyPadding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: ZodiannTable(
        columns: [
          for (var i = 0; i < headers.length; i++)
            ZodiannTableColumn(label: headers[i], flex: shares[i]),
        ],
        density: phone
            ? ZodiannTableDensity.compact
            : ZodiannTableDensity.regular,
        cellAlign: ZodiannTableCellAlign.top,
        rows: [
          for (final cells in rows)
            ZodiannTableRow(
              cells: [
                Text(
                  BidiIsolate.latinRuns(context, cells.first),
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                for (final cell in cells.skip(1))
                  Text(BidiIsolate.latinRuns(context, cell), style: muted),
              ],
            ),
        ],
      ),
    );
  }
}
