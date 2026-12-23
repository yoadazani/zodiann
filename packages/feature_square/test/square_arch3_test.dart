import 'package:feature_square/feature_square.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/square_harness.dart';

final class _Counting extends ProviderObserver {
  final added = <Object>[];

  @override
  void didAddProvider(ProviderObserverContext context, Object? value) {
    added.add(context.provider);
  }
}

void main() {
  testWidgets(
    'ARCH-3: the field reads one screen-state provider and adds no scope',
    (tester) async {
      final observer = _Counting();
      await pumpSquare(tester, const SquareModeField(), observers: [observer]);
      expect(observer.added.toSet(), {
        squareStateProvider,
        squareDefaultsProvider,
        squareRestoreProvider,
        squareClockProvider,
        squareTimeZoneProvider,
      });
      expect(find.byType(ProviderScope), findsOneWidget);
    },
  );
}
