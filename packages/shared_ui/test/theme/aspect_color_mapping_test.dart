// ZOD-ASP-001: conjunction amber, sextile and trine turquoise, square and
// opposition red (MASTER §2.3).
import 'package:astro_core/astro_core.dart';
import 'package:flutter_test/flutter_test.dart';

import 'samples.dart';

void main() {
  test('each aspect takes its design colour', () {
    final colors = sampleAspects(1);

    expect({colors.conj, colors.soft, colors.hard}, hasLength(3));
    expect(
      [for (final kind in AspectKind.values) colors.colorFor(kind)],
      [colors.conj, colors.soft, colors.hard, colors.soft, colors.hard],
    );
  });
}
