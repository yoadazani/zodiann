// ZOD-L10-010: the image export draws its panel in a tree of its own, outside
// the app's `MaterialApp`, so it must carry the saved date order itself: an
// exported square shows the same cell dates as the screen (L-12).
import 'package:astro_mobile/src/export/image/image_export_renderer.dart';
import 'package:astro_mobile/src/settings/date_order_store.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart'
    show ExportImageTheme;
import 'package:shared_ui/shared_ui.dart';

class _Probe extends StatelessWidget {
  const _Probe(this.seen);
  final void Function(DateFormatRule) seen;

  @override
  Widget build(BuildContext context) {
    seen(DateFormatRule.of(context));
    return const SizedBox();
  }
}

void main() {
  for (final (order, locale, monthFirst) in [
    (DateOrder.monthDayYear, const Locale('en'), true),
    (DateOrder.dayMonthYear, const Locale('en'), false),
    (DateOrder.monthDayYear, const Locale('he'), false),
  ]) {
    testWidgets('the export tree reads $order in $locale', (tester) async {
      final container = ProviderContainer(
        overrides: [initialDateOrderProvider.overrideWithValue(order)],
      );
      addTearDown(container.dispose);
      DateFormatRule? rule;
      await tester.pumpWidget(
        imageExportTree(
          container: container,
          locale: locale,
          theme: ExportImageTheme.light,
          size: const Size(100, 100),
          pixelRatio: 1,
          panel: _Probe((r) => rule = r),
        ),
      );
      expect(rule!.monthFirst, monthFirst);
    });
  }
}
