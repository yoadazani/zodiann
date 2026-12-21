// Test only (ZOD-DAT-010): a minimal saved square, copied from the one in
// `packages/shared_storage/test/drift_square_store_test.dart` (private there).
import 'package:gann_core/gann_core.dart';

/// A valid square with id [id].
SquareConfig savedSquare(String id) => SquareConfig(
  id: id,
  name: 'Square',
  mode: SquareMode.dates,
  anchor: OffsetDateTime(DateTime.utc(2026, 3, 29, 1, 30), 120),
  stepHours: 4,
  size: 9,
  spiralStart: SpiralStart.up,
  spiralRotation: SpiralRotation.ccw,
  createdAt: DateTime.utc(2026, 1, 1),
  updatedAt: DateTime.utc(2026, 1, 2),
);
