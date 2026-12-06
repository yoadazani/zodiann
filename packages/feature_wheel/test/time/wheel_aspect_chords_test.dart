import 'package:astro_core/astro_core.dart';
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';

Map<Body, EphemerisResult> _at(Map<Body, double> longitudes) => {
  for (final MapEntry(:key, :value) in longitudes.entries)
    key: EphemerisSuccess(EclipticPosition(longitude: value, speed: 1)),
};

final _failure = OutsideSupportedRange(
  requested: DateTime.utc(2026),
  supported: SupportedDateRange.range,
);

void main() {
  group('wheelAspectChords', () {
    test('one chord for a conjunction, carrying the true longitudes', () {
      final chords = wheelAspectChords(_at({Body.sun: 0, Body.mars: 8}));
      expect(chords, [
        AspectChord(
          aspect: Aspect(
            first: Body.sun,
            second: Body.mars,
            kind: AspectKind.conjunction,
          ),
          firstLongitude: 0,
          secondLongitude: 8,
        ),
      ]);
    });

    // (second body, longitude at the orb edge, kind); 0.5 beyond is out.
    final edges = [
      (Body.mars, 8.0, AspectKind.conjunction),
      (Body.venus, 64.0, AspectKind.sextile),
      (Body.saturn, 96.0, AspectKind.square),
      (Body.uranus, 126.0, AspectKind.trine),
      (Body.jupiter, 188.0, AspectKind.opposition),
    ];
    for (final (body, edge, kind) in edges) {
      test('${kind.name}: a chord at $edge, none at ${edge + 0.5}', () {
        final at = wheelAspectChords(_at({Body.sun: 0, body: edge}));
        expect([for (final c in at) c.aspect.kind], [kind]);
        final beyond = wheelAspectChords(_at({Body.sun: 0, body: edge + 0.5}));
        expect(beyond, isEmpty);
      });
    }

    test('the chord carries the result longitude bit for bit', () {
      final chords = wheelAspectChords(
        _at({Body.sun: 227.05, Body.moon: 228.69}),
      );
      expect(chords.single.firstLongitude, 227.05);
      expect(chords.single.secondLongitude, 228.69);
    });

    test('the node never takes part', () {
      expect(wheelAspectChords(_at({Body.sun: 0, Body.node: 0})), isEmpty);
      expect(wheelAspectChords(_at({Body.sun: 0, Body.node: 180})), isEmpty);
    });

    test('a failed body gets no chord, the rest still do', () {
      final results = {
        ..._at({Body.sun: 0, Body.moon: 120}),
        Body.mars: _failure,
      };
      expect(
        [
          for (final c in wheelAspectChords(results))
            (c.aspect.first, c.aspect.second),
        ],
        [(Body.sun, Body.moon)],
      );
    });

    test('an empty map and a lone body give no chords, unmodifiable', () {
      expect(wheelAspectChords(const {}), isEmpty);
      final lone = wheelAspectChords(_at({Body.sun: 0}));
      expect(lone, isEmpty);
      expect(
        () => lone.add(
          AspectChord(
            aspect: Aspect(
              first: Body.sun,
              second: Body.moon,
              kind: AspectKind.trine,
            ),
            firstLongitude: 0,
            secondLongitude: 120,
          ),
        ),
        throwsUnsupportedError,
      );
    });
  });

  group('AspectChord', () {
    AspectChord chord({double first = 0, double second = 8}) => AspectChord(
      aspect: Aspect(
        first: Body.sun,
        second: Body.mars,
        kind: AspectKind.conjunction,
      ),
      firstLongitude: first,
      secondLongitude: second,
    );

    test('equality covers the aspect and both longitudes', () {
      expect(chord(), chord());
      expect(chord().hashCode, chord().hashCode);
      expect(chord(), isNot(chord(first: 1)));
      expect(chord(), isNot(chord(second: 9)));
      expect(
        chord(),
        isNot(
          AspectChord(
            aspect: Aspect(
              first: Body.sun,
              second: Body.mars,
              kind: AspectKind.sextile,
            ),
            firstLongitude: 0,
            secondLongitude: 8,
          ),
        ),
      );
    });
  });
}
