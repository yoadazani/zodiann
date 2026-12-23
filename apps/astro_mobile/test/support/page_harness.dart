// ZOD-SET-001: shared helpers for the page layout tests (Settings, Saved
// squares; moved from test/settings by ZOD-ABT-001 so About does not import
// another feature's test helper).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// The minimum touch target (MASTER §14) and the minimum space between two
/// touch targets.
const double minTarget = ZodiannSize.minTouchTarget;
const double minTargetGap = 8;

/// Pumps [child] full-width in a themed app of the given logical [width], in
/// [locale], at [textScale].
Future<void> pumpAt(
  WidgetTester tester,
  Widget child, {
  required double width,
  double height = 900,
  Locale locale = const Locale('en'),
  double textScale = 1,
  bool light = false,
  bool scroll = true,
  List<Override> overrides = const [],
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, height);
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: overrides,
      child: MaterialApp(
        theme: ZodiannTheme.porcelain,
        darkTheme: ZodiannTheme.graphite,
        themeMode: light ? ThemeMode.light : ThemeMode.dark,
        locale: locale,
        localizationsDelegates: const [
          ZodiannLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: ZodiannLocalizations.supportedLocales,
        builder: (context, app) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: app!,
        ),
        home: Scaffold(
          body: scroll ? SingleChildScrollView(child: child) : child,
        ),
      ),
    ),
  );
  await tester.pump();
}

/// A control with a fixed natural [width] that records no behaviour: the
/// stand-in the layout tests measure. It is a real touch target (at least
/// 44 × 44), as every Zodiann control is.
class FixedControl extends StatelessWidget {
  const FixedControl({super.key, required this.width, this.height = 44});

  final double width;
  final double height;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: width,
    height: height,
    child: const DecoratedBox(decoration: BoxDecoration()),
  );
}
