// ZOD-L10-010: the image export draws its panel in a tree of its own, outside
// the app's `MaterialApp`, so it must carry the saved date order itself: an
// exported square shows the same cell dates as the screen (L-12).
import 'dart:typed_data';

import 'package:astro_mobile/src/export/image/image_export_renderer.dart';
import 'package:astro_mobile/src/settings/date_order_store.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:feature_square/feature_square.dart';
import 'package:gann_core/gann_core.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart'
    show ExportImageTheme, ImageExportFormat;
import 'package:shared_ui/shared_ui.dart';

import '../../support/bundled_fonts.dart';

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
  setUpAll(loadPlexFonts);

  // The real render, not only its tree: the pixels of an exported square.
  group('the exported square image', () {
    Future<Uint8List> render(
      WidgetTester tester,
      DateOrder order,
      Locale locale,
    ) async {
      final container = ProviderContainer(
        overrides: [
          initialDateOrderProvider.overrideWithValue(order),
          squareTimeZoneProvider.overrideWithValue(FixedOffsetTimeZone(0)),
        ],
      );
      addTearDown(container.dispose);
      container.read(squareStateProvider.notifier)
        ..setMode(SquareMode.dates)
        ..setSize(9)
        ..setAnchor(OffsetDateTime(DateTime.utc(2022, 1, 4), 0));
      return (await tester.runAsync(
        () => renderScreenImage(
          target: ImageExportTarget.square,
          theme: ExportImageTheme.light,
          format: ImageExportFormat.png,
          container: container,
          locale: locale,
          view: tester.view,
        ),
      ))!;
    }

    testWidgets('English month-first differs from day-first (4 Jan is 1.4.22 '
        'or 4.1.22)', (tester) async {
      final mdy = await render(
        tester,
        DateOrder.monthDayYear,
        const Locale('en'),
      );
      final dmy = await render(
        tester,
        DateOrder.dayMonthYear,
        const Locale('en'),
      );
      expect(mdy, isNot(dmy));
    });

    testWidgets('the same order renders the same image', (tester) async {
      final a = await render(
        tester,
        DateOrder.monthDayYear,
        const Locale('en'),
      );
      final b = await render(
        tester,
        DateOrder.monthDayYear,
        const Locale('en'),
      );
      expect(a, b);
    });

    testWidgets('Hebrew ignores the saved order', (tester) async {
      final mdy = await render(
        tester,
        DateOrder.monthDayYear,
        const Locale('he'),
      );
      final dmy = await render(
        tester,
        DateOrder.dayMonthYear,
        const Locale('he'),
      );
      expect(mdy, dmy);
    });
  });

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
