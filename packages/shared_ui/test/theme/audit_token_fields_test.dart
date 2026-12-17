// ZOD-NFR-009: the fields the audit added (not MASTER tokens, so absent from
// `tokens`): copyWith, lerp, and the light neutral tag ink following text-2.
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

import 'samples.dart';

void main() {
  const c = Color(0xFF123456);

  test('copyWith(onDangerSolid:) changes only that field', () {
    final a = sampleSurfaces(1);
    final b = a.copyWith(onDangerSolid: c);
    expect(b.onDangerSolid, c);
    expect(a.copyWith().onDangerSolid, a.onDangerSolid);
    expect(b.danger, a.danger);
  });

  test('lerp reaches onDangerSolid at both ends', () {
    final a = sampleSurfaces(1);
    final b = sampleSurfaces(2);
    expect(a.lerp(b, 0).onDangerSolid, a.onDangerSolid);
    expect(a.lerp(b, 1).onDangerSolid, b.onDangerSolid);
  });

  test('copyWith and lerp carry the tag inks', () {
    final a = sampleSquare(1);
    final b = sampleSquare(2);
    final copy = a.copyWith(centerTagInk: c, todayTagInk: c);
    expect((copy.centerTagInk, copy.todayTagInk), (c, c));
    expect(a.copyWith().centerTagInk, a.centerTagInk);
    expect(a.lerp(b, 0).todayTagInk, a.todayTagInk);
    expect(a.lerp(b, 1).centerTagInk, b.centerTagInk);
  });

  test('the light tag inks follow text-2; the dark ones are the hues', () {
    final lq = porcelainTokens.square;
    expect(lq.centerTagInk, porcelainTokens.surfaces.text2);
    expect(lq.todayTagInk, porcelainTokens.surfaces.text2);
    final dq = graphiteTokens.square;
    expect(dq.centerTagInk, dq.center);
    expect(dq.todayTagInk, dq.today);
  });
}
