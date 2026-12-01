// T-ASP-1 (ZOD-TST-009): aspect detection exactly at the defined orb and
// outside it, for every row of the specification's "Aspects" table.
//
// Independence: only the code under test is imported. The table is copied by
// hand from the specification, the separation is computed here, and no
// production constant or angle helper takes part in an expectation. Each pair
// is checked to be exactly on its edge, or beyond it, before the verdict is
// judged.
//
// Every row is tested at `angle − orb` and at `angle + orb`; "outside" is a
// step away from the angle. A separation is never below 0 or above 180, so
// conjunction −8° and opposition 188° are built as longitudes, and give
// separations of 8° and 172°.
//
// Run from `packages/astro_core`.
import 'dart:typed_data';

import 'package:astro_core/astro_core.dart'
    show AspectKind, Body, EclipticPosition, aspectBetween, findAspects;
import 'package:test/test.dart';

/// The specification's "Aspects" table, copied by hand. A new row needs a line
/// here.
const _specRows = <AspectKind, ({double angle, double orb})>{
  AspectKind.conjunction: (angle: 0, orb: 8),
  AspectKind.sextile: (angle: 60, orb: 4),
  AspectKind.square: (angle: 90, orb: 6),
  AspectKind.trine: (angle: 120, orb: 6),
  AspectKind.opposition: (angle: 180, orb: 8),
};

/// The longitudes each edge is measured from, around 0°.
const _anchors = <double>[0, 2, 358];

/// A step past an edge that survives the subtraction from a longitude near 360.
const _nudge = 1 / (1 << 30);

/// The double [n] steps from the positive [x], by its bits.
double _step(double x, int n) {
  final data = ByteData(8)..setFloat64(0, x);
  data.setInt64(0, data.getInt64(0) + n);
  return data.getFloat64(0);
}

/// The separation of two longitudes in `[0, 360)`. No shift is added first: a
/// shift would round.
double _apart(double a, double b) {
  final d = (a - b).abs();
  return d <= 180 ? d : 360 - d;
}

({double angle, double orb}) _row(AspectKind kind) =>
    _specRows[kind] ??
    fail(
      'No T-ASP-1 case for ${kind.name}: add its row from the '
      'specification\'s "Aspects" table.',
    );

/// The aspect found between the two longitudes, which [findAspects] (a pair of
/// bodies) and [aspectBetween] must agree on.
AspectKind? _detected(double a, double b) {
  final pair = findAspects({
    Body.sun: EclipticPosition(longitude: a, speed: 0),
    Body.moon: EclipticPosition(longitude: b, speed: 0),
  });
  final kind = pair.isEmpty ? null : pair.single.kind;
  expect(aspectBetween(a, b), kind, reason: '$a $b');
  return kind;
}

void main() {
  group('T-ASP-1', skip: true, () {
    test('every row of the aspects table has a case, in its order', () {
      expect(
        AspectKind.values.where((kind) => !_specRows.containsKey(kind)),
        isEmpty,
        reason: 'add the row from the specification',
      );
      expect(_specRows.keys, orderedEquals(AspectKind.values));
    });

    for (final kind in AspectKind.values) {
      for (final (side, edge) in [(-1, 'angle − orb'), (1, 'angle + orb')]) {
        test('${kind.name}: detected exactly at $edge', () {
          final (:angle, :orb) = _row(kind);
          for (final anchor in _anchors) {
            final other = (anchor + angle + side * orb) % 360;
            for (final (a, b) in [(anchor, other), (other, anchor)]) {
              expect((_apart(a, b) - angle).abs(), orb, reason: 'built $a $b');
              expect(_detected(a, b), kind, reason: '$a $b');
            }
          }
        });

        test('${kind.name}: not detected just outside $edge', () {
          final (:angle, :orb) = _row(kind);
          for (final anchor in _anchors) {
            final on = (anchor + angle + side * orb) % 360;
            final out = anchor == 0 ? _step(on, side) : on + side * _nudge;
            for (final (a, b) in [(anchor, out), (out, anchor)]) {
              expect(
                (_apart(a, b) - angle).abs(),
                greaterThan(orb),
                reason: 'built $a $b',
              );
              expect(_detected(a, b), isNull, reason: '$a $b');
            }
          }
        });
      }
    }
  });
}
