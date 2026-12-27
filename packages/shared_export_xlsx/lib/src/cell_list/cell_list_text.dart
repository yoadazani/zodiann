/// The visible texts of the `Cell list` sheet. The defaults are the app's
/// English strings; ZOD-XLS-016 passes translations. Formulas are never
/// translated: the texts a formula returns sit in label cells (D10).
library;

import 'cell_list_layout.dart';

final class CellListText {
  // Not a const constructor: a wrong-length list must fail at construction,
  // in release builds too, and Dart cannot check a length in a const.
  // Throws [ArgumentError] unless [weekdays] has 7 and [directions] 8 names.
  CellListText({
    this.headerNumber = 'Number',
    this.headerSquare = 'Square',
    this.headerSquareRoot = 'Square root',
    this.headerDate = 'Date',
    this.headerWeekday = 'Day',
    this.headerTime = 'Time',
    this.headerRing = 'Ring',
    this.headerAngle = 'Angle',
    this.headerDirection = 'Direction',
    this.headerHighlight = 'Highlight',
    this.headerPosition = 'Position',
    this.weekdays = const [
      'Sunday',
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
    ],
    this.directions = const [
      'west',
      'north-west',
      'north',
      'north-east',
      'east',
      'south-east',
      'south',
      'south-west',
    ],
    this.directionBetween = 'Between the axes and the diagonals',
    this.directionCenter = 'Center',
    this.highlightAxis = 'Axis',
    this.highlightDiagonal = 'Diagonal',
    this.highlightEighth = 'Eighth',
  }) {
    if (weekdays.length != 7) {
      throw ArgumentError.value(
        weekdays,
        'weekdays',
        'seven names, Sunday first',
      );
    }
    if (directions.length != 8) {
      throw ArgumentError.value(
        directions,
        'directions',
        'eight names, west first',
      );
    }
  }

  final String headerNumber;
  final String headerSquare;
  final String headerSquareRoot;
  final String headerDate;
  final String headerWeekday;
  final String headerTime;
  final String headerRing;
  final String headerAngle;
  final String headerDirection;
  final String headerHighlight;
  final String headerPosition;

  /// Seven names, Sunday first.
  final List<String> weekdays;

  /// Eight names in `CompassDirection` order: west, north-west, north,
  /// north-east, east, south-east, south, south-west.
  final List<String> directions;
  final String directionBetween;
  final String directionCenter;
  final String highlightAxis;
  final String highlightDiagonal;
  final String highlightEighth;

  /// The header of [column].
  String header(CellListColumn column) => switch (column) {
    CellListColumn.number => headerNumber,
    CellListColumn.square => headerSquare,
    CellListColumn.squareRoot => headerSquareRoot,
    CellListColumn.date => headerDate,
    CellListColumn.weekday => headerWeekday,
    CellListColumn.time => headerTime,
    CellListColumn.ring => headerRing,
    CellListColumn.angle => headerAngle,
    CellListColumn.direction => headerDirection,
    CellListColumn.highlight => headerHighlight,
    CellListColumn.position => headerPosition,
  };

  /// The text of the label row [label] ([index] picks the weekday or the
  /// compass name).
  String labelText(CellListLabel label, [int index = 0]) => switch (label) {
    CellListLabel.weekday => weekdays[index],
    CellListLabel.direction => directions[index],
    CellListLabel.between => directionBetween,
    CellListLabel.center => directionCenter,
    CellListLabel.axis => highlightAxis,
    CellListLabel.diagonal => highlightDiagonal,
    CellListLabel.eighth => highlightEighth,
  };
}
