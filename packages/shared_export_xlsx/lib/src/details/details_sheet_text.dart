/// The visible texts of the `Details` sheet. The defaults are the app's
/// English strings; ZOD-XLS-016 passes translations. Formulas are never
/// translated: the text a formula returns sits in a label cell.
library;

import 'package:gann_core/gann_core.dart';

import '../square/square_sheet_text.dart';
import 'details_layout.dart';

final class DetailsSheetText {
  const DetailsSheetText({
    this.labelMode = 'Mode',
    this.labelSize = 'Size',
    this.labelAnchor = 'Anchor',
    this.labelStep = 'Step (hours)',
    this.labelTodayCell = "Today's cell",
    this.labelTodayPosition = "Today's position in the Square sheet",
    this.labelSpiralDirection = 'Spiral direction',
    this.labelAngleRule = 'How the angle is measured',
    this.labelCreated = 'Created',
    this.labelReadingNote = 'Reading note',
    this.labelLimitReExport = 'Changing size or mode',
    this.labelLimitNoTimeZone = 'No time zone',
    this.labelNotAdvice = 'Not advice',
    this.modeNumbers = 'Numbers',
    this.modeDates = 'Dates',
    this.modeDateTime = 'Date and time',
    this.todayNotInSquare = 'Not in this square',
    this.todayNotApplicable = 'Numbers mode has no today',
    this.spiralDirection = 'Starts west of the center and runs clockwise.',
    this.angleRule = defaultAngleRule,
    this.readingNote =
        'Fill colors, rings and angles belong to a cell\'s position, not to '
        'its value. Changing the Anchor changes the values, the dates and '
        'today\'s mark, not the geometry.',
    this.limitReExport =
        'The size and the mode can\'t be changed inside this file. Export '
        'again from the app to change them.',
    this.limitNoTimeZone =
        'This file has no time zone. On days when the clock jumps for '
        'daylight saving, a cell may show a different hour than the app.',
    this.disclaimer =
        'Zodiann computes positions and geometry. It does not interpret '
        'them, and nothing in the app or its exports is a recommendation to '
        'buy or sell.',
  });

  final String labelMode;
  final String labelSize;
  final String labelAnchor;
  final String labelStep;
  final String labelTodayCell;
  final String labelTodayPosition;
  final String labelSpiralDirection;
  final String labelAngleRule;
  final String labelCreated;
  final String labelReadingNote;
  final String labelLimitReExport;
  final String labelLimitNoTimeZone;
  final String labelNotAdvice;
  final String modeNumbers;
  final String modeDates;
  final String modeDateTime;

  /// What the today cells show when today is outside the square.
  final String todayNotInSquare;

  /// What they show in numbers mode.
  final String todayNotApplicable;
  final String spiralDirection;
  final String angleRule;
  final String readingNote;

  /// The file's first limit (ZOD-XLS-017): size and mode are fixed in the file.
  final String limitReExport;

  /// The file's second limit: no time zone, so a daylight-saving jump is not
  /// modeled. Written in date-and-time mode only.
  final String limitNoTimeZone;

  /// The R-5 sentence, the same as the About screen's "Not advice" text.
  final String disclaimer;

  String label(DetailsField field) => switch (field) {
    DetailsField.mode => labelMode,
    DetailsField.size => labelSize,
    DetailsField.anchor => labelAnchor,
    DetailsField.step => labelStep,
    DetailsField.todayCell => labelTodayCell,
    DetailsField.todayPosition => labelTodayPosition,
    DetailsField.spiralDirection => labelSpiralDirection,
    DetailsField.angleRule => labelAngleRule,
    DetailsField.created => labelCreated,
    DetailsField.readingNote => labelReadingNote,
    DetailsField.limitReExport => labelLimitReExport,
    DetailsField.limitNoTimeZone => labelLimitNoTimeZone,
    DetailsField.notAdvice => labelNotAdvice,
  };

  String modeName(SquareMode mode) => switch (mode) {
    SquareMode.numbers => modeNumbers,
    SquareMode.dates => modeDates,
    SquareMode.datetime => modeDateTime,
  };

  String sizeValue(int size) => '$size × $size';
}
