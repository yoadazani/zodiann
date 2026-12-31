// ZOD-L10-004 (L-5): no production file uses a physical-direction layout
// property. The two LTR-always drawings that must (ZOD-WHL-001, ZOD-SQR-016)
// are in `physicalDirectionAllowList` with the form, count and reason; an
// entry that no longer matches fails too.
import 'dart:io';

import 'package:test/test.dart';

import 'physical_direction.dart';
import 'physical_direction_sources.dart';
import 'production_sources.dart';

void main() {
  final sources = productionSources(Directory('.'));
  final uses = {
    for (final e in sources.entries) e.key: physicalDirectionUses(e.value),
  };

  test('no production file uses a physical-direction layout property', () {
    final offenders = <String, List<String>>{};
    for (final e in uses.entries) {
      final allowed = physicalDirectionAllowList[e.key];
      final extra = [
        for (final u in e.value)
          if (allowed == null || u.form != allowed.form) u.toString(),
      ];
      if (extra.isNotEmpty) offenders[e.key] = extra;
    }
    expect(
      offenders,
      isEmpty,
      reason:
          'Use the logical form (EdgeInsetsDirectional, AlignmentDirectional, '
          'PositionedDirectional, TextAlign.start/end), or allow-list the file '
          'with a reason.',
    );
  });

  test('every allow-list entry matches the file exactly', () {
    for (final e in physicalDirectionAllowList.entries) {
      expect(sources, contains(e.key), reason: '${e.key} does not exist');
      final found = formCounts(uses[e.key]!);
      expect(found, {
        e.value.form: e.value.count,
      }, reason: '${e.key}: the entry is stale or miscounted');
    }
  });
}
