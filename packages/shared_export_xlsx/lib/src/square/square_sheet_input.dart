/// What the `Square` sheet is built from: the mode, the size, the Excel
/// anchor and the step (ZOD-XLS-003).
library;

import 'package:gann_core/gann_core.dart';

import '../ooxml/excel_dates.dart';
import 'xlsx_export_exception.dart';

/// The input of `buildSquareSheet`. The anchor is already an Excel value: a
/// plain number in numbers mode, a date serial in dates mode, a serial with
/// the time of day as a fraction in date-and-time mode. The constructor
/// refuses what the file cannot hold (throwing [XlsxExportException]).
final class SquareSheetInput {
  /// Throws [ArgumentError] for a [size] that is not odd and in
  /// [SquareConfig.minSize]..[SquareConfig.maxSize], a non-finite [anchor], or
  /// a fractional anchor in dates mode; [XlsxExportException] for an anchor
  /// the Excel date system cannot hold or a [stepHours] outside 1 to 24 (see
  /// [XlsxExportProblem]).
  SquareSheetInput({
    required this.mode,
    required this.size,
    required this.anchor,
    this.stepHours = 4,
  }) {
    if (size < SquareConfig.minSize ||
        size > SquareConfig.maxSize ||
        size.isEven) {
      throw ArgumentError.value(
        size,
        'size',
        'must be odd and between ${SquareConfig.minSize} and '
            '${SquareConfig.maxSize}',
      );
    }
    if (anchor is double && !(anchor as double).isFinite) {
      throw ArgumentError.value(anchor, 'anchor', 'must be finite');
    }
    if (mode == SquareMode.numbers && anchor.abs() > _maxNumberAnchor) {
      throw ArgumentError.value(
        anchor,
        'anchor',
        'beyond the anchor cell\'s own validation (+-1E+15)',
      );
    }
    _checkDates();
  }

  static const _maxNumberAnchor = 1e15;

  /// The Excel anchor and step of [config] at export time (EX-8, EX-9).
  ///
  /// Numbers mode starts at 1 (the app hides the anchor there) and ignores
  /// `config.anchor`. Dates mode uses the anchor's own calendar date
  /// (`anchor.wallClock`, as `cellDate` does). Date-and-time mode uses the
  /// anchor's wall clock in [zone], the device's current zone, as the app
  /// shows it; the file has no time zone and does not model a daylight-saving
  /// jump.
  ///
  /// Throws [XlsxExportException] for a spiral that does not start left and
  /// run clockwise, and for anything [SquareSheetInput.new] refuses.
  factory SquareSheetInput.fromConfig(
    SquareConfig config, {
    required LocalTimeZone zone,
  }) {
    if (config.spiralStart != SpiralStart.left ||
        config.spiralRotation != SpiralRotation.cw) {
      throw const XlsxExportException(
        XlsxExportProblem.unsupportedOrientation,
        'only the default spiral (start left, clockwise) can be exported',
      );
    }
    final num anchor;
    switch (config.mode) {
      case SquareMode.numbers:
        anchor = 1;
      case SquareMode.dates:
        final a = config.anchor;
        if (a == null) {
          throw ArgumentError.value(
            config,
            'config',
            'a dates square needs an anchor',
          );
        }
        anchor = _serial(() => excelSerialOfDate(a.wallClock), a.wallClock);
      case SquareMode.datetime:
        final a = config.anchor;
        if (a == null) {
          throw ArgumentError.value(
            config,
            'config',
            'a date-and-time square needs an anchor',
          );
        }
        final wall = localWallClock(a.instant, zone);
        anchor = _serial(() => excelSerialOfWallClock(wall), wall);
    }
    return SquareSheetInput(
      mode: config.mode,
      size: config.size,
      anchor: anchor,
      stepHours: config.stepHours,
    );
  }

  final SquareMode mode;
  final int size;

  /// The value of the centre cell.
  final num anchor;

  /// The step in hours between two cells, date-and-time mode only.
  final int stepHours;

  /// The value of the last cell (`k = size * size - 1`) as the formulas give
  /// it.
  double get lastValue {
    final steps = size * size - 1;
    return switch (mode) {
      SquareMode.numbers => anchor + steps,
      SquareMode.dates => anchor + steps,
      SquareMode.datetime => anchor + (steps * stepHours) / 24,
    }.toDouble();
  }

  /// Only the grid is checked against serial 60, not the anchor against the
  /// anchor cell's validation floor (61): a grid that ends before 60 exports,
  /// although typing its own anchor back would be refused (owner decision D2).
  void _checkDates() {
    if (mode == SquareMode.numbers) return;
    if (mode == SquareMode.dates && anchor != anchor.floor()) {
      throw ArgumentError.value(anchor, 'anchor', 'a date has no time of day');
    }
    if (mode == SquareMode.datetime && (stepHours < 1 || stepHours > 24)) {
      throw XlsxExportException(
        XlsxExportProblem.stepHoursOutOfRange,
        'the step is $stepHours hours; the file accepts 1 to 24',
      );
    }
    if (anchor < ExcelDateLimits.firstSerial) {
      throw XlsxExportException(
        XlsxExportProblem.anchorBefore1900,
        'the anchor is before 1900-01-01',
      );
    }
    final last = lastValue;
    if (last >= ExcelDateLimits.beyondLastSerial) {
      throw XlsxExportException(
        XlsxExportProblem.rangeBeyondExcelMax,
        'the last cell would be after 9999-12-31',
      );
    }
    if (ExcelDateLimits.rejectGridCrossingPhantomDay &&
        anchor.floor() <= ExcelDateLimits.phantomSerial &&
        last >= ExcelDateLimits.phantomSerial) {
      throw XlsxExportException(
        XlsxExportProblem.crossesFebruary1900,
        'the grid would start on or pass Excel\'s non-existent 29.2.1900',
      );
    }
  }

  static num _serial(num Function() convert, DateTime when) {
    if (when.isBefore(DateTime.utc(1900))) {
      throw const XlsxExportException(
        XlsxExportProblem.anchorBefore1900,
        'the anchor is before 1900-01-01',
      );
    }
    try {
      return convert();
    } on ArgumentError {
      throw const XlsxExportException(
        XlsxExportProblem.rangeBeyondExcelMax,
        'the anchor is after 9999-12-31',
      );
    }
  }
}
