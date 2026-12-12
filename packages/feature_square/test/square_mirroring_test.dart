import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gann_core/gann_core.dart' show FixedOffsetTimeZone;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'support/square_harness.dart';

const _en = Locale('en');
const _he = Locale('he');

final _zone = FixedOffsetTimeZone(120);

/// Mounts [child] from a fresh tree, with the reference screenshot's anchor
/// (15.4.2026), today (9.11.2026, cell 209) and selected cell (139).
Future<void> _pump(WidgetTester tester, Widget child, Locale locale) async {
  await tester.pumpWidget(const SizedBox());
  await pumpSquare(
    tester,
    SquareTodayHost(child: child),
    locale: locale,
    overrides: squareOverrides(
      FakeClock(DateTime.utc(2026, 11, 9, 12)),
      zone: _zone,
    ),
  );
  ProviderScope.containerOf(tester.element(find.byType(SquareTodayHost)))
      .read(squareStateProvider.notifier)
    ..setAnchor(anchorAtLocalMidnight(2026, 4, 15, _zone))
    ..select(139);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('L-4: the anchor shortcut is after its field', (tester) async {
    for (final locale in [_en, _he]) {
      await _pump(tester, const SquareAnchorField(), locale);
      final field = tester.getCenter(find.byType(ZodiannTextField)).dx;
      final button = tester.getCenter(find.byType(ZodiannButton)).dx;
      expect(button > field, locale == _en, reason: '$locale');
    }
  });

  testWidgets('L-4: "Show up to today" starts at the reading edge', (
    tester,
  ) async {
    const box = ValueKey('box');
    for (final locale in [_en, _he]) {
      await _pump(
        tester,
        SizedBox(
          key: box,
          width: 600,
          child: SquareShowTodayButton(onReveal: (_) {}),
        ),
        locale,
      );
      final outer = tester.getRect(find.byKey(box));
      final button = tester.getRect(find.byType(ZodiannButton));
      expect(button.width, lessThan(outer.width), reason: '$locale');
      if (locale == _en) {
        expect(button.left, outer.left);
      } else {
        expect(button.right, outer.right);
      }
    }
  });

  testWidgets('L-4: the Today tag comes before the cell number', (
    tester,
  ) async {
    for (final (locale, text) in [(_en, 'Cell 209'), (_he, 'תא 209')]) {
      await _pump(tester, const SquareTodaySummary(), locale);
      final tag = tester.getCenter(find.byType(ZodiannTag)).dx;
      final number = tester.getCenter(find.text(text)).dx;
      expect(tag < number, locale == _en, reason: '$locale');
    }
  });

  testWidgets('L-4: the details tags are at the reading edge', (tester) async {
    for (final locale in [_en, _he]) {
      await _pump(
        tester,
        const SingleChildScrollView(child: SquareCellDetails()),
        locale,
      );
      final head = tester.getCenter(find.byType(SquareCellHead)).dx;
      final tag = tester
          .getCenter(
            find
                .descendant(
                  of: find.byType(SquareCellHead),
                  matching: find.byType(ZodiannTag),
                )
                .first,
          )
          .dx;
      expect(tag < head, locale == _en, reason: '$locale');
    }
  });
}
