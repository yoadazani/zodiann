// ZOD-ASP-001: one detected aspect.
import 'package:astro_core/astro_core.dart';
import 'package:test/test.dart';

Aspect _aspect({
  Body first = Body.sun,
  Body second = Body.mars,
  AspectKind kind = AspectKind.square,
}) => Aspect(first: first, second: second, kind: kind);

void main() {
  test('equal fields give equal values', () {
    expect(_aspect(), _aspect());
    expect(_aspect().hashCode, _aspect().hashCode);
  });

  test('any one field makes it a different value', () {
    expect(_aspect(first: Body.moon), isNot(_aspect()));
    expect(_aspect(second: Body.venus), isNot(_aspect()));
    expect(_aspect(kind: AspectKind.trine), isNot(_aspect()));
  });

  test('refuses the node, one body twice and the wrong order', () {
    expect(() => _aspect(second: Body.node), throwsArgumentError);
    expect(() => _aspect(second: Body.sun), throwsArgumentError);
    expect(
      () => _aspect(first: Body.moon, second: Body.sun),
      throwsArgumentError,
    );
  });
}
