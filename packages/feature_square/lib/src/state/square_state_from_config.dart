import 'package:gann_core/gann_core.dart' show SquareConfig, SquareMode;

import 'square_state.dart';

/// The Square screen's state for a saved [config] (ZOD-DAT-005; DATA-4): its
/// mode, anchor with its saved offset, size and step. The inverse of
/// `squareConfigFromState`.
///
/// The anchor is the saved instant and offset, never recomputed from the
/// device zone, so a square opens with the same anchor after travel or a
/// daylight-saving change. Numbers mode saves no anchor, so [current]'s is
/// kept for the next date mode. A tapped cell is cleared (the selection
/// follows today) and the Custom flag is off: the size control shows Custom
/// for any side that is not a preset (`squareSizeIsCustom`).
///
/// **Not restored:** the spiral direction and rotation and the highlight
/// rules, because the screen has no state for them yet. Opening is exact
/// today only because every saved config carries the defaults. When they
/// become configurable (the highlight tasks, EXT-008, backup import DATA-3)
/// they must be persisted and restored here, and the round-trip tests
/// extended.
SquareState squareStateFromConfig(
  SquareConfig config, {
  required SquareState current,
}) => SquareState(
  anchor: config.mode == SquareMode.numbers ? current.anchor : config.anchor!,
  mode: config.mode,
  size: config.size,
  stepHours: config.stepHours,
);
