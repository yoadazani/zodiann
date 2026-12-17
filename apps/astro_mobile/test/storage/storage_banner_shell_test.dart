// ZOD-NFR-014: the red banner under the top bar (NFR-R1; MASTER.md section 10).
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:astro_mobile/src/storage/storage_failure.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';

const _probeKey = ValueKey('probe');

/// A screen with state, to prove the banner appearing does not rebuild it.
class _Probe extends StatefulWidget {
  const _Probe({required this.route});

  final AppRoute route;

  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  int taps = 0;

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: _probeKey,
    behavior: HitTestBehavior.opaque,
    onTap: () => setState(() => taps++),
    child: const SizedBox.expand(),
  );
}

StorageException _failure(StorageFailureKind kind) =>
    StorageException(kind, 'test');

Future<StorageFailureReporter> _pump(
  WidgetTester tester, {
  List<StorageException> early = const [],
  List<Locale>? locales,
  Brightness? brightness,
  Size size = const Size(400, 800),
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = size
    ..padding = const FakeViewPadding(top: 24);
  addTearDown(tester.view.reset);
  if (locales != null) tester.platformDispatcher.localesTestValue = locales;
  if (brightness != null) {
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
  }
  addTearDown(tester.platformDispatcher.clearAllTestValues);
  final reporter = StorageFailureReporter();
  addTearDown(reporter.dispose);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appRouterProvider.overrideWith((ref) {
          final router = buildAppRouter(
            screenBuilder: (route) => _Probe(route: route),
          );
          ref.onDispose(router.dispose);
          return router;
        }),
        storageFailureReporterProvider.overrideWithValue(reporter),
        earlyStorageFailuresProvider.overrideWithValue(early),
      ],
      child: const ZodiannApp(),
    ),
  );
  await tester.pumpAndSettle();
  return reporter;
}

Finder get _banner => find.byType(ZodiannBanner);

ZodiannLocalizations _l10n(WidgetTester tester) =>
    ZodiannLocalizations.of(tester.element(find.byType(_Probe)));

void main() {
  testWidgets('no failure: no banner, and the screen fills the body', (
    tester,
  ) async {
    await _pump(tester);
    expect(_banner, findsNothing);
    expect(
      tester.getRect(find.byKey(_probeKey)),
      const Rect.fromLTWH(0, 0, 400, 800),
    );
  });

  testWidgets('unavailable shows the unavailable message as a danger banner', (
    tester,
  ) async {
    await _pump(tester, early: [_failure(StorageFailureKind.unavailable)]);
    expect(_banner, findsOneWidget);
    final banner = tester.widget<ZodiannBanner>(_banner);
    expect(banner.variant, ZodiannBannerVariant.danger);
    expect(banner.message, _l10n(tester).storageUnavailableBanner);
    expect(find.text(_l10n(tester).storageUnavailableBanner), findsOneWidget);
  });

  testWidgets('full shows the full message', (tester) async {
    await _pump(tester, early: [_failure(StorageFailureKind.full)]);
    expect(
      tester.widget<ZodiannBanner>(_banner).message,
      _l10n(tester).storageFullBanner,
    );
  });

  testWidgets('unsupportedVersion shows the unavailable message', (
    tester,
  ) async {
    await _pump(
      tester,
      early: [_failure(StorageFailureKind.unsupportedVersion)],
    );
    expect(
      tester.widget<ZodiannBanner>(_banner).message,
      _l10n(tester).storageUnavailableBanner,
    );
  });

  testWidgets('a corrupt-only report shows no banner', (tester) async {
    final reporter = await _pump(
      tester,
      early: [_failure(StorageFailureKind.corrupt)],
    );
    reporter.report(_failure(StorageFailureKind.corrupt));
    await tester.pumpAndSettle();
    expect(_banner, findsNothing);
  });

  testWidgets('the Hebrew message shows on a Hebrew device', (tester) async {
    await _pump(
      tester,
      early: [_failure(StorageFailureKind.full)],
      locales: const [Locale('he')],
    );
    final message = tester.widget<ZodiannBanner>(_banner).message;
    expect(message, startsWith('אין מקום פנוי'));
    expect(Directionality.of(tester.element(_banner)), TextDirection.rtl);
  });

  testWidgets('the banner sits under the bar and the screen under the banner', (
    tester,
  ) async {
    await _pump(tester, early: [_failure(StorageFailureKind.unavailable)]);
    final barBottom = tester.getRect(find.byType(ZodiannTopBar)).bottom;
    final banner = tester.getRect(_banner);
    final screen = tester.getRect(find.byKey(_probeKey));
    expect(barBottom, greaterThanOrEqualTo(24 + ZodiannTopBar.heightFor(400)));
    expect(banner.top, greaterThanOrEqualTo(barBottom));
    expect(screen.top, greaterThanOrEqualTo(banner.bottom));
    expect(screen.bottom, 800);
  });

  testWidgets('the screen stays tappable under the banner', (tester) async {
    await _pump(tester, early: [_failure(StorageFailureKind.unavailable)]);
    await tester.tap(find.byKey(_probeKey));
    expect(tester.state<_ProbeState>(find.byType(_Probe)).taps, 1);
  });

  testWidgets('a failure reported after the first frame shows the banner, '
      'keeps the screen state, and survives navigation', (tester) async {
    final reporter = await _pump(tester);
    await tester.tap(find.byKey(_probeKey));
    final before = tester.state<_ProbeState>(find.byType(_Probe));
    expect(before.taps, 1);

    reporter.report(_failure(StorageFailureKind.unavailable));
    await tester.pumpAndSettle();

    expect(_banner, findsOneWidget);
    final after = tester.state<_ProbeState>(find.byType(_Probe));
    expect(identical(after, before), isTrue, reason: 'screen state survives');
    expect(after.taps, 1);

    final element = tester.element(find.byType(_Probe));
    GoRouter.of(element).go(AppRoute.square.path);
    await tester.pumpAndSettle();
    expect(_banner, findsOneWidget);
  });

  for (final brightness in Brightness.values) {
    testWidgets('builds in the ${brightness.name} theme', (tester) async {
      await _pump(
        tester,
        early: [_failure(StorageFailureKind.full)],
        brightness: brightness,
      );
      expect(tester.takeException(), isNull);
      expect(_banner, findsOneWidget);
    });
  }

  testWidgets(
    'a short landscape screen at a large text scale does not overflow',
    (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await _pump(
        tester,
        early: [_failure(StorageFailureKind.full)],
        size: const Size(640, 320),
      );
      expect(tester.takeException(), isNull);
      expect(_banner, findsOneWidget);
      expect(tester.getRect(find.byKey(_probeKey)).height, greaterThan(0));
    },
  );
}
