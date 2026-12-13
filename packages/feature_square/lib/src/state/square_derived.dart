/// Values derived from the Square screen's state. Pure functions of plain
/// values: this file imports nothing, so it can never read a provider
/// (ARCH-3, enforced by `test/architecture/square_single_provider_test.dart`).
library;

/// How many cells a square of side [size] holds.
int squareCellCount(int size) => size * size;

/// The cell the screen shows as selected: the tapped one ([picked]), else
/// today's when the square holds it, else the centre. There is always one.
int squareShownCell({
  required int? picked,
  required int? today,
  required int size,
}) => picked ?? (today != null && today <= squareCellCount(size) ? today : 1);

/// Whether [selectedCell] (a cell number, 1-based) is nothing or a cell that
/// exists in a square of side [size] (SQ-1: "still in the square").
bool squareSelectionIsValid({required int size, required int? selectedCell}) =>
    selectedCell == null ||
    (selectedCell >= 1 && selectedCell <= squareCellCount(size));

/// The preset sides of the size control (SQ-10); anything else is custom.
const List<int> squareSizePresets = [9, 13, 17, 21];

/// The fewest cells a custom size may name: a 3 × 3 square (SQ-10).
const int minCustomCells = 9;

/// The most cells a custom size may name: a 61 × 61 square (SQ-10).
const int maxCustomCells = 3721;

/// The smallest odd side whose square holds [cells] cells (SQ-10 rounds a
/// custom count up to a full square with an odd side).
///
/// Throws [ArgumentError] unless [cells] is from [minCustomCells] to
/// [maxCustomCells]; callers check the range first.
int squareSideForCells(int cells) {
  if (cells < minCustomCells || cells > maxCustomCells) {
    throw ArgumentError.value(
      cells,
      'cells',
      'must be from $minCustomCells to $maxCustomCells',
    );
  }
  var side = 3;
  while (side * side < cells) {
    side += 2;
  }
  return side;
}

/// The result of reading the Cells field's text.
sealed class SquareCellsParse {
  const SquareCellsParse();
}

/// The text is a valid custom count.
final class SquareCellsParsed extends SquareCellsParse {
  /// A count from [minCustomCells] to [maxCustomCells].
  const SquareCellsParsed(this.cells);

  /// The count the text names (before rounding up to a square).
  final int cells;
}

/// The text is not a whole number in range (NFR-R2).
final class SquareCellsInvalid extends SquareCellsParse {
  /// An invalid entry.
  const SquareCellsInvalid();
}

final RegExp _digits = RegExp(r'^[0-9]+$');

/// Reads [text] as a custom cell count: ASCII digits only (after trimming
/// spaces), from [minCustomCells] to [maxCustomCells]. Signs, decimals,
/// grouping, letters, empty text and digit strings too long for an `int` are
/// invalid.
SquareCellsParse parseSquareCells(String text) {
  final trimmed = text.trim();
  if (!_digits.hasMatch(trimmed)) return const SquareCellsInvalid();
  final cells = int.tryParse(trimmed);
  if (cells == null || cells < minCustomCells || cells > maxCustomCells) {
    return const SquareCellsInvalid();
  }
  return SquareCellsParsed(cells);
}

/// Whether the size control shows Custom: the user chose it, or the side is
/// not a preset (a loaded square).
bool squareSizeIsCustom({required int size, required bool customSize}) =>
    customSize || !squareSizePresets.contains(size);

/// The hours one cell spans in date-and-time mode (SQ-1, SQ-4). Fixed: no
/// state holds it yet, and a later task that makes the step a state field
/// replaces this constant.
const int squareStepHours = 4;
