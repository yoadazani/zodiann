import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// Mounts [child] under one root `ProviderScope` in the graphite theme, in a
/// view of [size], in [locale].
Future<void> pumpSquare(
  WidgetTester tester,
  Widget child, {
  Size size = const Size(1200, 800),
  Locale locale = const Locale('en'),
  List<ProviderObserver> observers = const [],
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      observers: observers,
      child: MaterialApp(
        theme: ZodiannTheme.porcelain,
        darkTheme: ZodiannTheme.graphite,
        themeMode: ThemeMode.dark,
        locale: locale,
        localizationsDelegates: const [
          ZodiannLocalizations.delegate,
          ...GlobalMaterialLocalizations.delegates,
        ],
        supportedLocales: ZodiannLocalizations.supportedLocales,
        builder: (context, inner) => Theme(
          data: withZodiannScript(
            Theme.of(context),
            ZodiannScript.forLocale(Localizations.localeOf(context)),
          ),
          child: inner!,
        ),
        home: Material(
          child: Align(alignment: AlignmentDirectional.topStart, child: child),
        ),
      ),
    ),
  );
}
