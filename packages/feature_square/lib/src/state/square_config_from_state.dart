import 'package:gann_core/gann_core.dart' show SquareConfig, SquareMode;

import 'square_state.dart';

/// The saved form of the Square screen's [state] (ZOD-DAT-002; DATA-2): its
/// mode, anchor (with its offset, DATA-4), size and step, named [name].
///
/// The screen has no highlight or spiral state yet, so those take the
/// `SquareConfig` defaults (the default highlight rules; spiral left, clockwise).
/// A tapped cell and the Custom flag belong to the screen only and are not
/// saved. Numbers mode has no anchor, though the state keeps one for the
/// next date mode.
///
/// [nowUtc] is both `createdAt` and `updatedAt` and must be UTC. Throws
/// [ArgumentError] when `SquareConfig` rejects a value (an empty [id] or
/// [name], a non-UTC time).
SquareConfig squareConfigFromState(
  SquareState state, {
  required String id,
  required String name,
  required DateTime nowUtc,
}) => SquareConfig(
  id: id,
  name: name,
  mode: state.mode,
  anchor: state.mode == SquareMode.numbers ? null : state.anchor,
  stepHours: state.stepHours,
  size: state.size,
  createdAt: nowUtc,
  updatedAt: nowUtc,
);
