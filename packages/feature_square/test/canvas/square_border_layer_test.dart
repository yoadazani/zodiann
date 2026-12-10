import 'package:feature_square/src/canvas/square_border_layer.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

void main() {
  group('squareCellBorder', () {
    for (final (name, theme) in [
      ('graphite', ZodiannTheme.graphite),
      ('porcelain', ZodiannTheme.porcelain),
    ]) {
      final c = theme.extension<SquareColors>()!;
      for (final (state, selected, today, center, bands) in [
        ('plain', false, false, false, <Object?>[]),
        ('center', false, false, true, [c.center]),
        ('today', false, true, false, [c.today]),
        ('today center', false, true, true, [c.today, null, c.today]),
        ('selected', true, false, false, [c.selOuter, c.selInner]),
        ('selected today', true, true, false, [c.selOuter, c.today]),
        ('selected center', true, false, true, [c.selOuter, c.center]),
        (
          'selected today center',
          true,
          true,
          true,
          [c.selOuter, c.today, null, c.today],
        ),
      ]) {
        test('$name: $state', () {
          expect(
            squareCellBorder(
              selected: selected,
              today: today,
              center: center,
              colors: c,
            ),
            bands,
          );
        });
      }
    }
  });
}
