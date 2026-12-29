// ZOD-XLS-015: the dialog that asks which theme the exported image is drawn in.
import 'package:astro_mobile/src/export/image/export_theme_dialog.dart';
import 'package:astro_mobile/src/localization/app_localizations_delegates.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_export_xlsx/shared_export_xlsx.dart'
    show ExportImageTheme;
import 'package:shared_ui/shared_ui.dart';

/// Opens the dialog in an app showing [mode] and returns what it will give.
Future<Future<ExportImageTheme?>> _open(
  WidgetTester tester, {
  ThemeMode mode = ThemeMode.dark,
  Locale locale = const Locale('en'),
}) async {
  tester.view
    ..physicalSize = const Size(900, 800)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late BuildContext context;
  await tester.pumpWidget(
    MaterialApp(
      theme: ZodiannTheme.porcelain,
      darkTheme: ZodiannTheme.graphite,
      themeMode: mode,
      locale: locale,
      localizationsDelegates: appLocalizationsDelegates,
      supportedLocales: ZodiannLocalizations.supportedLocales,
      home: Builder(
        builder: (c) {
          context = c;
          return const SizedBox();
        },
      ),
    ),
  );
  final result = showExportThemeDialog(context);
  await tester.pumpAndSettle();
  return result;
}

Finder _segment(String label) => find.descendant(
  of: find.byType(ZodiannSegmentedControl<ExportImageTheme>),
  matching: find.text(label),
);

ExportImageTheme _selected(WidgetTester tester) => tester
    .widget<ZodiannSegmentedControl<ExportImageTheme>>(
      find.byType(ZodiannSegmentedControl<ExportImageTheme>),
    )
    .value;

void main() {
  testWidgets('opens on Dark in a dark app and on Light in a light app', (
    tester,
  ) async {
    final dark = await _open(tester, mode: ThemeMode.dark);
    expect(_selected(tester), ExportImageTheme.dark);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await dark;
    await tester.pumpWidget(const SizedBox());

    final light = await _open(tester, mode: ThemeMode.light);
    expect(_selected(tester), ExportImageTheme.light);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await light;
  });

  testWidgets('choosing the other segment and tapping Export returns it', (
    tester,
  ) async {
    final result = await _open(tester, mode: ThemeMode.dark);
    await tester.tap(_segment('Light'));
    await tester.pumpAndSettle();
    expect(_selected(tester), ExportImageTheme.light);
    await tester.tap(find.widgetWithText(ZodiannButton, 'Export'));
    await tester.pumpAndSettle();
    expect(await result, ExportImageTheme.light);
  });

  testWidgets('Export without a change returns the opening theme', (
    tester,
  ) async {
    final result = await _open(tester, mode: ThemeMode.light);
    await tester.tap(find.widgetWithText(ZodiannButton, 'Export'));
    await tester.pumpAndSettle();
    expect(await result, ExportImageTheme.light);
  });

  testWidgets('Cancel and Escape return null', (tester) async {
    var result = await _open(tester);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await result, isNull);

    result = await _open(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(await result, isNull);
  });

  testWidgets('the choice is reachable by keyboard and labelled', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final result = await _open(tester);
    expect(find.bySemanticsLabel('Export theme'), findsWidgets);
    // Tab reaches the selected segment; an arrow key moves the focus to its
    // neighbour and Space chooses it.
    for (var i = 0; i < 6; i++) {
      if (FocusManager.instance.primaryFocus?.debugLabel == 'segment Dark') {
        break;
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
    }
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'segment Dark');
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.debugLabel, 'segment Light');
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(_selected(tester), ExportImageTheme.light);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    await result;
    handle.dispose();
  });

  testWidgets('Hebrew: reads right to left with the Hebrew texts', (
    tester,
  ) async {
    final result = await _open(tester, locale: const Locale('he'));
    expect(find.text('ערכת נושא לייצוא'), findsWidgets);
    expect(_segment('בהירה'), findsOneWidget);
    expect(_segment('כהה'), findsOneWidget);
    expect(
      Directionality.of(tester.element(find.byType(ZodiannDialog))),
      TextDirection.rtl,
    );
    await tester.tap(find.text('ביטול'));
    await tester.pumpAndSettle();
    await result;
  });
}
