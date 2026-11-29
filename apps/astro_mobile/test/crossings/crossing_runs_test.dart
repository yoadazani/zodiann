// ZOD-TST-007: which runs the device test makes, and the check that a run
// compared what it claims.
import 'package:astro_core/astro_core.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../integration_test/support/crossing_comparison.dart';
import '../../integration_test/support/crossing_runs.dart';

Comparison _result(int compared, int retrograde) =>
    (compared: compared, retrograde: retrograde, difference: null);

void main() {
  test('the passes are the design\'s', () {
    expect(ScanPass.whole.from, SupportedDateRange.start);
    expect(ScanPass.whole.to, SupportedDateRange.end);
    expect(ScanPass.whole.step, const Duration(minutes: 10));
    expect(ScanPass.fine.from, DateTime.utc(2022, 7));
    expect(ScanPass.fine.to, DateTime.utc(2024));
    expect(ScanPass.fine.step, const Duration(minutes: 1));
  });

  test('nothing selected means every body in both passes', () {
    final runs = selectRuns();

    expect(runs, hasLength(22));
    expect(runs.sublist(0, 11), [
      for (final body in Body.values) (pass: ScanPass.fine, body: body),
    ]);
    expect(runs.sublist(11), [
      for (final body in Body.values) (pass: ScanPass.whole, body: body),
    ]);
  });

  test('one body and one pass select one run', () {
    expect(selectRuns(body: 'moon', pass: 'whole'), [
      (pass: ScanPass.whole, body: Body.moon),
    ]);
    expect(selectRuns(body: 'moon'), hasLength(2));
    expect(selectRuns(pass: 'fine'), hasLength(11));
  });

  test('an unknown name is an error', () {
    expect(() => selectRuns(body: 'luna'), throwsArgumentError);
    expect(() => selectRuns(pass: 'full'), throwsArgumentError);
  });

  group('coverage', () {
    for (final (body, compared, retrograde) in [
      (Body.sun, 5, 0),
      (Body.moon, 5, 0),
      (Body.node, 5, 5),
      (Body.mars, 5, 2),
    ]) {
      test('${body.name} ($compared, $retrograde) is a real result', () {
        expect(coverageProblem(body, _result(compared, retrograde)), isNull);
      });
    }

    for (final (body, compared, retrograde) in [
      (Body.sun, 0, 0),
      (Body.sun, 5, 1),
      (Body.moon, 5, 1),
      (Body.node, 5, 4),
      (Body.mercury, 5, 0),
      (Body.mercury, 5, 5),
      (Body.mars, 5, 0),
      (Body.mars, 5, 5),
      (Body.pluto, 5, 0),
    ]) {
      test('${body.name} ($compared, $retrograde) is a problem', () {
        expect(
          coverageProblem(body, _result(compared, retrograde)),
          contains(body.name),
        );
      });
    }
  });
}
