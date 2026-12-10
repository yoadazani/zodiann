/// Values derived from the Square screen's state. Pure functions of plain
/// values: this file imports nothing, so it can never read a provider
/// (ARCH-3, enforced by `test/architecture/square_single_provider_test.dart`).
library;

/// How many cells a square of side [size] holds.
int squareCellCount(int size) => size * size;

/// Whether [selectedCell] (a cell number, 1-based) is nothing or a cell that
/// exists in a square of side [size] (SQ-1: "still in the square").
bool squareSelectionIsValid({required int size, required int? selectedCell}) =>
    selectedCell == null ||
    (selectedCell >= 1 && selectedCell <= squareCellCount(size));
