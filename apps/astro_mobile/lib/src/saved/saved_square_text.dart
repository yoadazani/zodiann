import 'package:feature_square/feature_square.dart'
    show formatAnchorDate, formatAnchorDateTime;
import 'package:gann_core/gann_core.dart';

/// The sizes the Size control offers as presets; any other is Custom.
const List<int> _presetSizes = [9, 13, 17, 21];

/// Whether [size] is one of the Size control's presets (9, 13, 17, 21).
bool isPresetSize(int size) => _presetSizes.contains(size);

/// The anchor text of a saved square's meta line, or `null` in Numbers mode.
///
/// Shown on the anchor's own wall clock (DATA-4), as the Square screen's
/// anchor field shows it: a date in Dates mode, a date and time in Date and
/// time mode.
String? savedAnchorText(SquareConfig square, {required bool hebrew}) {
  final anchor = square.anchor;
  if (anchor == null) return null;
  return square.mode == SquareMode.datetime
      ? formatAnchorDateTime(anchor.wallClock, hebrew: hebrew)
      : formatAnchorDate(anchor.wallClock, hebrew: hebrew);
}

/// The "Updated" date of a saved square: [updatedAtUtc] in [zone], as `d.m.yy`.
String savedUpdatedText(DateTime updatedAtUtc, LocalTimeZone zone) =>
    formatCellDate(localWallClock(updatedAtUtc, zone));
