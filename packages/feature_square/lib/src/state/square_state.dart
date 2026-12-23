import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart'
    show OffsetDateTime, SquareConfig, SquareMode;

import 'square_anchor.dart';
import 'square_clock.dart';
import 'square_defaults.dart';
import 'square_derived.dart';
import 'square_show_today.dart';
import 'square_state_from_config.dart';

bool _validSize(int size) =>
    size >= SquareConfig.minSize && size <= SquareConfig.maxSize && size.isOdd;

/// The Square of Nine screen's state (ZOD-SQR-001, ZOD-SQR-002).
///
/// The mode, the side length, the anchor and the tapped cell's number. It is
/// the screen's one state provider's value (ARCH-3): later tasks add the step
/// hours and the rest here. Everything derived from it is a pure function of
/// it (`square_derived.dart`).
///
/// The selection is a cell *number*, not a grid position, so it keeps its
/// meaning when the size changes. Until a cell is tapped it follows today
/// (`squareShownCell`), so the screen always has a selected cell.
@immutable
final class SquareState {
  /// A state at [anchor]; the mode, size and step default to
  /// [defaultSquareMode], [defaultSquareSize] and [defaultSquareStepHours]
  /// with no cell tapped. A fresh screen's state takes them from
  /// `squareDefaultsProvider` instead.
  SquareState({
    required this.anchor,
    this.mode = defaultSquareMode,
    this.size = defaultSquareSize,
    this.stepHours = defaultSquareStepHours,
    this.customSize = false,
    this.pickedCell,
  }) : assert(_validSize(size), 'size must be odd, between 3 and 61'),
       assert(stepHours >= 1, 'stepHours must be at least 1'),
       assert(
         squareSelectionIsValid(size: size, selectedCell: pickedCell),
         'the picked cell must be in the square',
       );

  /// Numbers, dates, or date and time (SQ-1).
  final SquareMode mode;

  /// The side length: odd, 3 to 61.
  final int size;

  /// The hours one cell spans in date and time mode (SQ-4): a whole number,
  /// at least 1. Seeded from the saved default; a saved square carries its own.
  final int stepHours;

  /// Whether the user chose Custom in the size control (ZOD-SQR-003). The
  /// control also shows Custom for any side that is not a preset, so a loaded
  /// square needs no flag (`squareSizeIsCustom`); only the side is saved.
  final bool customSize;

  /// The moment in the centre cell (SQ-5), with its time-zone offset (DATA-4).
  /// Always present, so a mode switch (including through numbers mode) keeps
  /// it.
  final OffsetDateTime anchor;

  /// The tapped cell's number, or null while the selection follows today. At
  /// most `size * size`.
  final int? pickedCell;

  /// This state with the given fields replaced; [clearPick] makes the
  /// selection follow today again (a null [pickedCell] means "keep").
  SquareState copyWith({
    SquareMode? mode,
    int? size,
    int? stepHours,
    int? pickedCell,
    OffsetDateTime? anchor,
    bool? customSize,
    bool clearPick = false,
  }) => SquareState(
    anchor: anchor ?? this.anchor,
    mode: mode ?? this.mode,
    size: size ?? this.size,
    stepHours: stepHours ?? this.stepHours,
    customSize: customSize ?? this.customSize,
    pickedCell: clearPick ? null : (pickedCell ?? this.pickedCell),
  );

  @override
  bool operator ==(Object other) =>
      other is SquareState &&
      other.mode == mode &&
      other.anchor == anchor &&
      other.size == size &&
      other.stepHours == stepHours &&
      other.customSize == customSize &&
      other.pickedCell == pickedCell;

  @override
  int get hashCode =>
      Object.hash(mode, size, stepHours, customSize, anchor, pickedCell);

  @override
  String toString() =>
      'SquareState(mode: ${mode.name}, size: $size, stepHours: $stepHours, '
      'customSize: $customSize, '
      'anchor: $anchor, '
      'pickedCell: $pickedCell)';
}

/// Where the app hands the square the state to restore on relaunch
/// (ZOD-DAT-007): a function, asked on every build of the screen's state, that
/// returns the restored state or null for a fresh one. The app binds it to a
/// one-shot source, so a rebuild after "Delete all data" or an import starts
/// fresh.
///
/// A read-only injection seam holding no screen state (ARCH-3); feature code
/// never touches storage.
final Provider<SquareRestoreSource> squareRestoreProvider =
    Provider<SquareRestoreSource>(
      (ref) =>
          () => null,
    );

/// What [squareRestoreProvider] holds: the state to restore, or null.
typedef SquareRestoreSource = SquareState? Function();

/// Changes the Square screen's state (ZOD-SQR-001).
class SquareController extends Notifier<SquareState> {
  @override
  SquareState build() {
    final restored = ref.read(squareRestoreProvider)();
    if (restored != null) return restored;
    // Read, never watched: the defaults seed a new state, and a change to
    // them must not rebuild (and so reset) one that exists (ZOD-SET-004).
    final defaults = ref.read(squareDefaultsProvider);
    return SquareState(
      anchor: todayAnchor(
        ref.read(squareClockProvider)(),
        ref.read(squareTimeZoneProvider),
      ),
      mode: defaults.mode,
      size: defaults.size,
      stepHours: defaults.stepHours,
    );
  }

  /// Switches the mode. The size and a tapped cell are kept (SQ-1); an
  /// untapped selection follows today in the new mode.
  void setMode(SquareMode mode) {
    if (mode == state.mode) return;
    state = state.copyWith(mode: mode);
  }

  /// Sets the side length. A tapped cell beyond the new square is dropped, so
  /// the selection follows today, and growing the square does not bring it
  /// back.
  ///
  /// Throws [ArgumentError] unless [size] is odd and from 3 to 61.
  void setSize(int size) {
    if (!_validSize(size)) {
      throw ArgumentError.value(size, 'size', 'must be odd, between 3 and 61');
    }
    if (size == state.size) return;
    final keep = squareSelectionIsValid(
      size: size,
      selectedCell: state.pickedCell,
    );
    state = state.copyWith(size: size, clearPick: !keep);
  }

  /// Chooses one of the preset sides (9, 13, 17, 21) and ends the Custom choice.
  ///
  /// Throws [ArgumentError] for any other side.
  void selectPresetSize(int side) {
    if (!squareSizePresets.contains(side)) {
      throw ArgumentError.value(side, 'side', 'must be one of the presets');
    }
    // The flag is written first: setSize returns early for an unchanged side.
    state = state.copyWith(customSize: false);
    setSize(side);
  }

  /// Chooses Custom, keeping the current side.
  void selectCustomSize() {
    if (state.customSize) return;
    state = state.copyWith(customSize: true);
  }

  /// Chooses Custom with [cells] cells, rounded up to the next odd-sided full
  /// square (SQ-10).
  ///
  /// Throws [ArgumentError] unless [cells] is from 9 to 3,721; nothing
  /// changes then.
  void setCustomCells(int cells) {
    final side = squareSideForCells(cells);
    state = state.copyWith(customSize: true);
    setSize(side);
  }

  /// Sets the anchor (SQ-5). Allowed in every mode: numbers mode keeps it for
  /// when a date mode returns.
  void setAnchor(OffsetDateTime anchor) {
    if (anchor == state.anchor) return;
    state = state.copyWith(anchor: anchor);
  }

  /// "Anchor to today" (dates mode: today at 00:00) or "Anchor to now"
  /// (date and time mode: now, to the minute), in the device zone. Does nothing
  /// in numbers mode, which has no anchor field.
  void anchorToCurrent() {
    final now = ref.read(squareClockProvider)();
    final zone = ref.read(squareTimeZoneProvider);
    switch (state.mode) {
      case SquareMode.dates:
        setAnchor(todayAnchor(now, zone));
      case SquareMode.datetime:
        setAnchor(nowAnchor(now, zone));
      case SquareMode.numbers:
        return;
    }
  }

  /// "Show up to today" / "Show up to now" (SQ-6): sizes the square to the
  /// smallest valid side that holds the cell of today (dates) or of the
  /// current block (date and time), chooses Custom, and lets the selection
  /// follow today, which is that cell, even when the current square is larger.
  /// Returns what it did.
  ///
  /// Today beyond the largest square sets 61 x 61 and Custom and leaves the
  /// selection. An anchor after today, and numbers mode, change nothing. The
  /// instant and zone come from `squareClockProvider` and
  /// `squareTimeZoneProvider`.
  SquareShowTodayResult showUpToToday() {
    final plan = squareShowTodayPlan(
      mode: state.mode,
      anchor: state.anchor,
      nowUtc: ref.read(squareClockProvider)(),
      zone: ref.read(squareTimeZoneProvider),
      stepHours: state.stepHours,
    );
    final SquareState next;
    switch (plan) {
      case SquareShowTodayFits(:final side):
        next = state.copyWith(size: side, customSize: true, clearPick: true);
      case SquareShowTodayTooFar():
        next = state.copyWith(size: SquareConfig.maxSize, customSize: true);
      case SquareShowTodayAnchorAfter() || SquareShowTodayNotApplicable():
        return SquareShowTodayResult(plan);
    }
    if (next != state) state = next;
    return SquareShowTodayResult(plan);
  }

  /// Replaces the whole state with the saved square [config] (ZOD-DAT-005),
  /// in one change; loading what is already shown changes nothing. See
  /// `squareStateFromConfig` for what is restored.
  void load(SquareConfig config) {
    final next = squareStateFromConfig(config, current: state);
    if (next != state) state = next;
  }

  /// Selects cell [cell], which stays selected while the square holds it.
  ///
  /// Throws [ArgumentError] for a cell outside the current square.
  void select(int cell) {
    if (!squareSelectionIsValid(size: state.size, selectedCell: cell)) {
      throw ArgumentError.value(cell, 'cell', 'is not in the square');
    }
    state = state.copyWith(pickedCell: cell);
  }
}

/// The Square screen's one state provider (ARCH-3).
final NotifierProvider<SquareController, SquareState> squareStateProvider =
    NotifierProvider<SquareController, SquareState>(SquareController.new);

/// What `SquareController.showUpToToday` did.
@immutable
final class SquareShowTodayResult {
  /// The result of applying [plan].
  const SquareShowTodayResult(this.plan);

  /// Resized and selected ([SquareShowTodayFits]), capped at the largest
  /// square ([SquareShowTodayTooFar]), or changed nothing (the anchor is
  /// after today, or numbers mode).
  final SquareShowTodayPlan plan;
}
