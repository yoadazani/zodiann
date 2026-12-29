/// The Excel export's texts in the app language (L-15, L-16, ZOD-XLS-016).
library;

import 'package:shared_export_xlsx/shared_export_xlsx.dart'
    show CellListText, DetailsSheetText, SquareSheetText;
import 'package:shared_ui/shared_ui.dart';

/// Everything about the export that follows the language: the visible texts of
/// the three sheets, their names and the reading direction of the Cell list and
/// the Details sheet. Formulas, defined names and the hidden Helper sheet are
/// not here: they are the same in every language (L-15, L-17). The Square
/// sheet's grid stays left to right whatever [rightToLeft] says (L-16,
/// ZOD-SQR-016); the builder applies the flag to the other two sheets only.
///
/// Plain data (strings, lists and a flag), so it can be sent to the export
/// isolate.
final class XlsxExportText {
  const XlsxExportText({
    required this.squareText,
    required this.cellListText,
    required this.detailsText,
    required this.squareSheetName,
    required this.cellListSheetName,
    required this.detailsSheetName,
    required this.rightToLeft,
  });

  final SquareSheetText squareText;
  final CellListText cellListText;
  final DetailsSheetText detailsText;
  final String squareSheetName;
  final String cellListSheetName;
  final String detailsSheetName;
  final bool rightToLeft;
}

/// The export's texts in the language of [l], read now (a later change of
/// language does not alter an export already started). Hebrew gives right to
/// left sheets, as the degree-crossings export decides.
///
/// Reused keys (ZOD-XLS-016 D4): modes, `squareAnchorLabel`, `squareSizeLabel`,
/// the Square legend (the angle rule feeds the Details sheet too), the compass
/// names `direction...`, `tagCenter`, `tagAxis`, `tagDiag`, `tagEighth`,
/// `squareDirectionBetween`, `aboutNotAdviceText` and `aboutNotAdviceTitle`,
/// and `squareDetailsRoot`, `Ring`, `Angle` and `Direction` for the Cell list
/// headers. Everything else is an `xls...` key.
XlsxExportText exportTextFor(ZodiannLocalizations l) {
  final squareName = l.xlsSheetSquare;
  return XlsxExportText(
    squareText: SquareSheetText(
      modeLabel: l.squareModeLabel,
      modeNumbers: l.squareModeNumbers,
      modeDates: l.squareModeDates,
      modeDateTime: l.squareModeDateTime,
      sizeLabel: l.squareSizeLabel,
      anchorLabel: l.squareAnchorLabel,
      stepHoursLabel: l.xlsStepHoursLabel,
      hint: l.xlsSquareHint,
      anchorPromptTitle: l.squareAnchorLabel,
      anchorPrompt: l.xlsAnchorPrompt,
      errorTitle: l.xlsErrorTitle,
      numberError: l.xlsNumberError,
      dateError: l.xlsDateError,
      dateTimeError: l.xlsDateTimeError,
      stepHoursError: l.xlsStepHoursError,
      legendAxis: l.squareLegendAxis,
      legendAxisAngles: l.squareLegendAxisAngles,
      legendDiagonal: l.squareLegendDiagonal,
      legendDiagonalAngles: l.squareLegendDiagonalAngles,
      legendEighth: l.squareLegendEighth,
      legendEighthAngles: l.squareLegendEighthAngles,
      legendCenter: l.squareLegendCenter,
      legendToday: l.squareLegendToday,
      legendAngleRule: l.squareLegendAngleRule,
    ),
    cellListText: CellListText(
      headerNumber: l.xlsHeaderNumber,
      headerSquare: l.xlsHeaderSquare,
      headerSquareRoot: l.squareDetailsRoot,
      headerDate: l.xlsHeaderDate,
      headerWeekday: l.xlsHeaderWeekday,
      headerTime: l.xlsHeaderTime,
      headerRing: l.squareDetailsRing,
      headerAngle: l.squareDetailsAngle,
      headerDirection: l.squareDetailsDirection,
      headerHighlight: l.xlsHeaderHighlight,
      headerPosition: l.xlsHeaderPosition,
      weekdays: [
        l.xlsWeekdaySunday,
        l.xlsWeekdayMonday,
        l.xlsWeekdayTuesday,
        l.xlsWeekdayWednesday,
        l.xlsWeekdayThursday,
        l.xlsWeekdayFriday,
        l.xlsWeekdaySaturday,
      ],
      directions: [
        l.directionWest,
        l.directionNorthWest,
        l.directionNorth,
        l.directionNorthEast,
        l.directionEast,
        l.directionSouthEast,
        l.directionSouth,
        l.directionSouthWest,
      ],
      directionBetween: l.squareDirectionBetween,
      directionCenter: l.tagCenter,
      highlightAxis: l.tagAxis,
      highlightDiagonal: l.tagDiag,
      highlightEighth: l.tagEighth,
    ),
    detailsText: DetailsSheetText(
      labelMode: l.squareModeLabel,
      labelSize: l.squareSizeLabel,
      labelAnchor: l.squareAnchorLabel,
      labelStep: l.xlsStepHoursLabel,
      labelTodayCell: l.xlsDetailsTodayCell,
      // The label names the Square sheet, so it follows that sheet's name.
      labelTodayPosition: l.xlsDetailsTodayPosition(squareName),
      labelSpiralDirection: l.xlsDetailsSpiralLabel,
      labelAngleRule: l.xlsDetailsAngleRuleLabel,
      labelCreated: l.xlsDetailsCreated,
      labelReadingNote: l.xlsDetailsReadingNoteLabel,
      labelLimitReExport: l.xlsDetailsLimitReExportLabel,
      labelLimitNoTimeZone: l.xlsDetailsLimitNoTimeZoneLabel,
      labelNotAdvice: l.aboutNotAdviceTitle,
      modeNumbers: l.squareModeNumbers,
      modeDates: l.squareModeDates,
      modeDateTime: l.squareModeDateTime,
      todayNotInSquare: l.xlsDetailsTodayNotInSquare,
      todayNotApplicable: l.xlsDetailsTodayNotApplicable,
      spiralDirection: l.xlsDetailsSpiral,
      angleRule: l.squareLegendAngleRule,
      readingNote: l.xlsDetailsReadingNote,
      limitReExport: l.xlsDetailsLimitReExport,
      limitNoTimeZone: l.xlsDetailsLimitNoTimeZone,
      disclaimer: l.aboutNotAdviceText,
    ),
    squareSheetName: squareName,
    cellListSheetName: l.xlsSheetCellList,
    detailsSheetName: l.xlsSheetDetails,
    rightToLeft: l.localeName.startsWith('he'),
  );
}
