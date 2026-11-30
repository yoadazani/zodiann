// ZOD-ASP-001: the spec's "Aspects" table.
import 'package:astro_core/astro_core.dart';
import 'package:test/test.dart';

void main() {
  test('the angles and default orbs are the table, in its order', () {
    expect(
      [
        for (final kind in AspectKind.values)
          (kind, kind.angle, kind.defaultOrb),
      ],
      [
        (AspectKind.conjunction, 0.0, 8.0),
        (AspectKind.sextile, 60.0, 4.0),
        (AspectKind.square, 90.0, 6.0),
        (AspectKind.trine, 120.0, 6.0),
        (AspectKind.opposition, 180.0, 8.0),
      ],
    );
  });
}
