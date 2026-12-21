import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;

/// The mode a fresh Square screen opens in when nothing is saved (the
/// reference screenshot's).
const SquareMode defaultSquareMode = SquareMode.dates;

/// The side a fresh Square screen opens with when nothing is saved.
const int defaultSquareSize = 17;

/// The hours one cell spans in date and time mode when nothing says otherwise
/// (SQ-4, EX-12).
const int defaultSquareStepHours = 4;

/// The smallest step a default may have, in whole hours.
const int minSquareStepHours = 1;

/// The largest step a default may have, in whole hours.
const int maxSquareStepHours = 24;

/// The mode, side and step a newly created Square screen state starts with
/// (ZOD-SET-004): the Settings screen's "Square defaults".
///
/// The side is one of the four presets, never Custom. The step is a whole
/// number of hours from [minSquareStepHours] to [maxSquareStepHours]. A square
/// that is saved carries its own step; these values seed only a new one.
@immutable
final class SquareDefaults {
  /// A valid triple; asserts otherwise.
  const SquareDefaults({
    required this.mode,
    required this.size,
    required this.stepHours,
  }) : assert(
         size == 9 || size == 13 || size == 17 || size == 21,
         'size must be one of the presets 9, 13, 17, 21',
       ),
       assert(
         stepHours >= minSquareStepHours && stepHours <= maxSquareStepHours,
         'stepHours must be from 1 to 24',
       );

  /// Numbers, dates, or date and time.
  final SquareMode mode;

  /// The side length, a preset.
  final int size;

  /// The hours per cell in date and time mode.
  final int stepHours;

  @override
  bool operator ==(Object other) =>
      other is SquareDefaults &&
      other.mode == mode &&
      other.size == size &&
      other.stepHours == stepHours;

  @override
  int get hashCode => Object.hash(mode, size, stepHours);

  @override
  String toString() =>
      'SquareDefaults(mode: ${mode.name}, size: $size, stepHours: $stepHours)';
}

/// What a fresh square opens with when nothing is saved: Dates, 17 x 17,
/// 4 hours.
const SquareDefaults squareFactoryDefaults = SquareDefaults(
  mode: defaultSquareMode,
  size: defaultSquareSize,
  stepHours: defaultSquareStepHours,
);

/// The defaults a new `SquareState` is seeded from (ZOD-SET-004).
///
/// A read-only input, not screen state (ARCH-3): the app binds the saved
/// values; the controller reads it once when it creates the state, so a
/// change here never alters a state that already exists.
final Provider<SquareDefaults> squareDefaultsProvider =
    Provider<SquareDefaults>((ref) => squareFactoryDefaults);
