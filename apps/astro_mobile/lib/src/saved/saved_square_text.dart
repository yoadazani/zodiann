import 'package:gann_core/gann_core.dart';
import 'package:shared_ui/shared_ui.dart' show DateFormatRule;

/// The sizes the Size control offers as presets; any other is Custom.
const List<int> _presetSizes = [9, 13, 17, 21];

/// Whether [size] is one of the Size control's presets (9, 13, 17, 21).
bool isPresetSize(int size) => _presetSizes.contains(size);

/// The anchor text of a saved square's meta line, or `null` in Numbers mode.
///
/// Shown on the anchor's own wall clock (DATA-4), as the Square screen's
/// anchor field shows it, in [rule]'s format: a date in Dates mode, a date and
/// time in Date and time mode.
String? savedAnchorText(SquareConfig square, {required DateFormatRule rule}) {
  final anchor = square.anchor;
  if (anchor == null) return null;
  return square.mode == SquareMode.datetime
      ? rule.formatDateTime(anchor.wallClock)
      : rule.formatDate(anchor.wallClock);
}

/// The "Updated" date of a saved square: [updatedAtUtc] in [zone], as the
/// cell date of [rule] (`d.m.yy`, or `m.d.yy` in English month-first).
String savedUpdatedText(
  DateTime updatedAtUtc,
  LocalTimeZone zone, {
  required DateFormatRule rule,
}) => rule.formatCellDate(localWallClock(updatedAtUtc, zone));
