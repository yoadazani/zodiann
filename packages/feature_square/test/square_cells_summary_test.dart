import 'package:feature_square/feature_square.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/square_harness.dart';

void main() {
  testWidgets('shows the count and dimensions, and follows the size', (
    tester,
  ) async {
    await pumpSquare(tester, const SquareCellsSummary());
    expect(find.text('289 cells, 17 × 17'), findsOneWidget);
    ProviderScope.containerOf(tester.element(find.byType(SquareCellsSummary)))
        .read(squareStateProvider.notifier)
        .setSize(61);
    await tester.pump();
    expect(find.text('3,721 cells, 61 × 61'), findsOneWidget);
  });

  testWidgets('does not rebuild for a change that is not the size', (
    tester,
  ) async {
    await pumpSquare(tester, const SquareCellsSummary());
    final container = ProviderScope.containerOf(
      tester.element(find.byType(SquareCellsSummary)),
    );
    final before = tester.widget<Text>(find.byType(Text));
    container.read(squareStateProvider.notifier).select(5);
    await tester.pump();
    expect(identical(tester.widget<Text>(find.byType(Text)), before), isTrue);
  });
}
