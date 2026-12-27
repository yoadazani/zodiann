/// The visible texts of the `Square` sheet. The defaults are the app's
/// English strings; ZOD-XLS-016 passes translations. Defined names and
/// formulas are never translated.
library;

/// How the angle is measured, in the Square legend and on the Details sheet
/// (one text, so the two cannot drift).
const defaultAngleRule =
    'Angle = 45° × i ÷ k, where k is the ring and i counts steps '
    'clockwise from the axis of cell 2, west of the center.';

/// Texts written into cells, input messages and error messages. Excel limits
/// a validation title to 32 characters and a message to 255.
final class SquareSheetText {
  const SquareSheetText({
    this.modeLabel = 'Mode',
    this.modeNumbers = 'Numbers',
    this.modeDates = 'Dates',
    this.modeDateTime = 'Date and time',
    this.sizeLabel = 'Size',
    this.anchorLabel = 'Anchor',
    this.stepHoursLabel = 'Step (hours)',
    this.hint = 'Change the amber center cell to move the square.',
    this.anchorPromptTitle = 'Anchor',
    this.anchorPrompt = 'Change here',
    this.errorTitle = 'Not allowed',
    this.numberError = 'Enter a number.',
    this.dateError = 'Enter a valid date.',
    this.dateTimeError = 'Enter a valid date and time.',
    this.stepHoursError = 'Enter a whole number of hours from 1 to 24.',
    this.legendAxis = 'Axes',
    this.legendAxisAngles = '0°, 90°, 180°, 270°',
    this.legendDiagonal = 'Diagonals',
    this.legendDiagonalAngles = '45°, 135°, 225°, 315°',
    this.legendEighth = 'Eighths',
    this.legendEighthAngles = 'other multiples of 22.5°',
    this.legendCenter = 'Center',
    this.legendToday = 'Today',
    this.legendAngleRule = defaultAngleRule,
  });

  final String modeLabel;
  final String modeNumbers;
  final String modeDates;
  final String modeDateTime;
  final String sizeLabel;
  final String anchorLabel;
  final String stepHoursLabel;
  final String hint;
  final String anchorPromptTitle;
  final String anchorPrompt;
  final String errorTitle;
  final String numberError;
  final String dateError;
  final String dateTimeError;
  final String stepHoursError;
  final String legendAxis;
  final String legendAxisAngles;
  final String legendDiagonal;
  final String legendDiagonalAngles;
  final String legendEighth;
  final String legendEighthAngles;
  final String legendCenter;
  final String legendToday;
  final String legendAngleRule;
}
