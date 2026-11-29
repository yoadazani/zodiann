// ZOD-CRS-001: the result types of the segment split.
import 'package:astro_core/astro_core.dart';
import 'package:test/test.dart';

const _microsecond = Duration(microseconds: 1);

DateTime _hour(int hour) => DateTime.utc(2000, 1, 1, hour);

LongitudeSample _sample(int hour, {double speed = 1}) =>
    LongitudeSample(timeUtc: _hour(hour), longitude: 10, speed: speed);

FullRevolutionBoundary _revolution(int hour) =>
    FullRevolutionBoundary(timeUtc: _hour(hour), longitude: 10);

StationaryBoundary _station(int hour) => StationaryBoundary(
  timeUtc: _hour(hour),
  longitude: 10,
  turnsRetrograde: true,
);

/// A segment from [from] to [to], closed by [boundary] when given.
MotionSegment _segment(int from, int to, [SegmentBoundary? boundary]) =>
    MotionSegment(
      retrograde: false,
      samples: [_sample(from), _sample(to)],
      closingBoundary: boundary,
    );

void main() {
  test('a sample and a boundary reject a local instant', () {
    final local = DateTime(2000);

    expect(
      () => LongitudeSample(timeUtc: local, longitude: 10, speed: 1),
      throwsArgumentError,
    );
    expect(
      () => StationaryBoundary(
        timeUtc: local,
        longitude: 10,
        turnsRetrograde: true,
      ),
      throwsArgumentError,
    );
    expect(
      () => FullRevolutionBoundary(timeUtc: local, longitude: 10),
      throwsArgumentError,
    );
  });

  test('zero and -0.0 speed are direct, a negative speed is retrograde', () {
    expect(_sample(0, speed: 0.0).isRetrograde, isFalse);
    expect(_sample(0, speed: -0.0).isRetrograde, isFalse);
    expect(_sample(0, speed: -1e-12).isRetrograde, isTrue);
  });

  test('a segment rejects no samples and a boundary away from its last '
      'sample', () {
    expect(
      () => MotionSegment(retrograde: false, samples: const []),
      throwsArgumentError,
    );
    expect(() => _segment(0, 2, _station(1)), throwsArgumentError);
  });

  test('a segment closed by a boundary does not own its end', () {
    final segment = _segment(0, 2, _revolution(2));

    expect(segment.owns(_hour(0)), isTrue);
    expect(segment.owns(_hour(2).subtract(_microsecond)), isTrue);
    expect(segment.owns(_hour(2)), isFalse);
    expect(segment.owns(_hour(0).subtract(_microsecond)), isFalse);
    expect(() => segment.owns(DateTime(2000)), throwsArgumentError);
  });

  test('the last segment owns its end', () {
    final segment = _segment(0, 2);

    expect(segment.owns(_hour(2)), isTrue);
    expect(segment.owns(_hour(2).add(_microsecond)), isFalse);
  });

  test('a result needs exactly the last segment open', () {
    SegmentSplitSuccess success(List<MotionSegment> segments) =>
        SegmentSplitSuccess(body: Body.mars, segments: segments);

    expect(() => success(const []), throwsArgumentError);
    expect(() => success([_segment(0, 2, _station(2))]), throwsArgumentError);
    expect(
      () => success([_segment(0, 2), _segment(2, 4)]),
      throwsArgumentError,
    );
  });

  test('stationary points leave revolution boundaries out', () {
    final station = _station(4);
    final success = SegmentSplitSuccess(
      body: Body.mars,
      segments: [
        _segment(0, 2, _revolution(2)),
        _segment(2, 4, station),
        _segment(4, 6),
      ],
    );

    expect(success.boundaries, hasLength(2));
    expect(success.stationaryPoints, [same(station)]);
  });

  test('the lists are copies that cannot be changed', () {
    final samples = [_sample(0), _sample(2)];
    final segment = MotionSegment(retrograde: false, samples: samples);
    final segments = [segment];
    final success = SegmentSplitSuccess(body: Body.mars, segments: segments);

    samples.add(_sample(4));
    segments.add(_segment(4, 6));

    expect(segment.samples, hasLength(2));
    expect(success.segments, hasLength(1));
    expect(() => segment.samples.add(_sample(4)), throwsUnsupportedError);
    expect(() => success.segments.add(segment), throwsUnsupportedError);
  });
}
