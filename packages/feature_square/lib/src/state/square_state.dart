import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show SquareConfig, SquareMode;

import 'square_derived.dart';

/// The mode a fresh Square screen opens in (the reference screenshot's).
/// ZOD-SET-004 later seeds a fresh screen from the saved defaults.
const SquareMode defaultSquareMode = SquareMode.dates;

/// The side a fresh Square screen opens with.
const int defaultSquareSize = 17;

bool _validSize(int size) =>
    size >= SquareConfig.minSize && size <= SquareConfig.maxSize && size.isOdd;

/// The Square of Nine screen's state (ZOD-SQR-001).
///
/// The mode, the side length and the selected cell's number. It is the
/// screen's one state provider's value (ARCH-3): later tasks add the anchor
/// and the rest here. Everything derived from it is a pure function of it
/// (`square_derived.dart`).
///
/// The selection is a cell *number*, not a grid position, so it keeps its
/// meaning when the size changes.
@immutable
final class SquareState {
  /// A state; defaults to [defaultSquareMode] and [defaultSquareSize] with
  /// nothing selected.
  SquareState({
    this.mode = defaultSquareMode,
    this.size = defaultSquareSize,
    this.selectedCell,
  }) : assert(_validSize(size), 'size must be odd, between 3 and 61'),
       assert(
         squareSelectionIsValid(size: size, selectedCell: selectedCell),
         'the selected cell must be in the square',
       );

  /// Numbers, dates, or date and time (SQ-1).
  final SquareMode mode;

  /// The side length: odd, 3 to 61.
  final int size;

  /// The selected cell's number, or null. At most `size * size`.
  final int? selectedCell;

  /// This state with the given fields replaced; [clearSelection] drops the
  /// selection (a null [selectedCell] means "keep").
  SquareState copyWith({
    SquareMode? mode,
    int? size,
    int? selectedCell,
    bool clearSelection = false,
  }) => SquareState(
    mode: mode ?? this.mode,
    size: size ?? this.size,
    selectedCell: clearSelection ? null : (selectedCell ?? this.selectedCell),
  );

  @override
  bool operator ==(Object other) =>
      other is SquareState &&
      other.mode == mode &&
      other.size == size &&
      other.selectedCell == selectedCell;

  @override
  int get hashCode => Object.hash(mode, size, selectedCell);

  @override
  String toString() =>
      'SquareState(mode: ${mode.name}, size: $size, selectedCell: $selectedCell)';
}

/// Changes the Square screen's state (ZOD-SQR-001).
class SquareController extends Notifier<SquareState> {
  @override
  SquareState build() => SquareState();

  /// Switches the mode. The size and the selected cell are kept (SQ-1): the
  /// selection is only ever dropped by a resize.
  void setMode(SquareMode mode) {
    if (mode == state.mode) return;
    state = state.copyWith(mode: mode);
  }

  /// Sets the side length. A selected cell beyond the new square is cleared,
  /// and growing the square again does not bring it back.
  ///
  /// Throws [ArgumentError] unless [size] is odd and from 3 to 61.
  void setSize(int size) {
    if (!_validSize(size)) {
      throw ArgumentError.value(size, 'size', 'must be odd, between 3 and 61');
    }
    if (size == state.size) return;
    final keep = squareSelectionIsValid(
      size: size,
      selectedCell: state.selectedCell,
    );
    state = state.copyWith(size: size, clearSelection: !keep);
  }

  /// Selects cell [cell], or clears the selection when null.
  ///
  /// Throws [ArgumentError] for a cell outside the current square.
  void select(int? cell) {
    if (!squareSelectionIsValid(size: state.size, selectedCell: cell)) {
      throw ArgumentError.value(cell, 'cell', 'is not in the square');
    }
    state = state.copyWith(selectedCell: cell, clearSelection: cell == null);
  }
}

/// The Square screen's one state provider (ARCH-3).
final NotifierProvider<SquareController, SquareState> squareStateProvider =
    NotifierProvider<SquareController, SquareState>(SquareController.new);
