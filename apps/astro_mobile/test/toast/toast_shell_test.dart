// ZOD-UI-011 Task 4: toasts above every screen of the app shell. The layer is
// owned by the app (`toastControllerProvider`, `ToastLayer`), reachable from
// any code that holds the container, and never changes a screen's layout.
import 'package:astro_mobile/src/app.dart';
import 'package:astro_mobile/src/navigation/app_route.dart';
import 'package:astro_mobile/src/navigation/app_router.dart';
import 'package:astro_mobile/src/storage/storage_failure.dart';
import 'package:astro_mobile/src/toast/toast.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart';

const _probeKey = ValueKey('probe');

class _Probe extends StatelessWidget {
  const _Probe({required this.route});

  final AppRoute route;

  @override
  Widget build(BuildContext context) => GestureDetector(
    key: _probeKey,
    behavior: HitTestBehavior.opaque,
    onTap: () {},
    child: const SizedBox.expand(),
  );
}

Future<void> _pump(
  WidgetTester tester, {
  StorageFailureReporter? reporter,
  List<StorageException> early = const [],
}) async {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = const Size(400, 800)
    ..padding = const FakeViewPadding(top: 24);
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearAllTestValues);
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
        if (reporter != null) ...[
          storageFailureReporterProvider.overrideWithValue(reporter),
          earlyStorageFailuresProvider.overrideWithValue(early),
        ],
      ],
      child: const ZodiannApp(),
    ),
  );
  await tester.pumpAndSettle();
}

ProviderContainer _container(WidgetTester tester) =>
    ProviderScope.containerOf(tester.element(find.byType(ZodiannApp)));

ZodiannToastController _toasts(WidgetTester tester) =>
    _container(tester).read(toastControllerProvider);

Rect get _screen => const Rect.fromLTWH(0, 0, 400, 800);

Rect _probeRect(WidgetTester tester) => tester.getRect(find.byKey(_probeKey));

Rect _toastRect(WidgetTester tester, String text) => tester.getRect(
  find.ancestor(of: find.text(text), matching: find.byType(ZodiannToast)),
);

ZodiannToastSpec _saved(String m, {VoidCallback? onDismissed}) =>
    ZodiannToastSpec.saved(
      message: m,
      shareLabel: 'Share',
      onShare: () {},
      dismissLabel: 'Dismiss',
      onDismissed: onDismissed,
    );

ZodiannToastSpec _preparing(String m, [double p = 0.3]) =>
    ZodiannToastSpec.preparing(message: m, progress: p);

ZodiannToastSpec _computing(String m, [double p = 0.2]) =>
    ZodiannToastSpec.computing(
      message: m,
      progress: p,
      stopLabel: 'Stop',
      onStop: () {},
    );

void main() {
  testWidgets('no toast: the screen fills the body as before', (tester) async {
    await _pump(tester);
    expect(find.byType(ZodiannToast), findsNothing);
    expect(_probeRect(tester), _screen);
  });

  testWidgets('a toast shown through the provider appears on every route and '
      'survives navigation', (tester) async {
    await _pump(tester);
    final handle = _toasts(tester).show(_preparing('Preparing file'));
    await tester.pump();
    final router = _container(tester).read(appRouterProvider);
    for (final route in AppRoute.values) {
      router.go(route.path);
      await tester.pumpAndSettle();
      expect(find.text('Preparing file'), findsOneWidget, reason: route.name);
      handle.update(_preparing('Preparing file', 0.5));
      await tester.pump();
      expect(find.byType(ZodiannToast), findsOneWidget);
    }
  });

  testWidgets('a toast does not change the screen\'s rect, nor the storage '
      'banner\'s position when both show', (tester) async {
    final reporter = StorageFailureReporter();
    addTearDown(reporter.dispose);
    await _pump(
      tester,
      reporter: reporter,
      early: [StorageException(StorageFailureKind.unavailable, 'test')],
    );
    final screen = _probeRect(tester);
    final banner = tester.getRect(find.byType(ZodiannBanner));
    final toasts = _toasts(tester);
    toasts.show(_saved('Saved file'));
    toasts.show(_computing('Computing'));
    await tester.pump();
    expect(_probeRect(tester), screen);
    expect(tester.getRect(find.byType(ZodiannBanner)), banner);
    expect(banner.top, lessThan(_toastRect(tester, 'Computing').top));
    expect(_toastRect(tester, 'Computing').bottom, lessThan(800));
  });

  testWidgets('with a dialog open the toast sits under its scrim: a tap '
      'there closes the dialog and does not dismiss the toast', (tester) async {
    await _pump(tester);
    var dismissed = 0;
    _toasts(tester).show(_saved('Saved file', onDismissed: () => dismissed++));
    await tester.pump();
    final at = _toastRect(tester, 'Saved file').center;
    showZodiannDialog<void>(
      tester.element(find.byKey(_probeKey)),
      builder: (_) => ZodiannDialog(
        title: 'Title',
        message: 'Body',
        actions: const [SizedBox(width: 10, height: 10)],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Title'), findsOneWidget);
    await tester.tapAt(at);
    await tester.pumpAndSettle();
    expect(find.text('Title'), findsNothing);
    expect(dismissed, 0);
    expect(find.text('Saved file'), findsOneWidget);
  });

  testWidgets('a theme and a language change keep the toasts and their '
      'text', (tester) async {
    await _pump(tester);
    _toasts(tester).show(_saved('Saved file'));
    await tester.pump();
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(find.text('Saved file'), findsOneWidget);
    tester.platformDispatcher.localesTestValue = const [Locale('he')];
    await tester.pumpAndSettle();
    expect(find.text('Saved file'), findsOneWidget);
  });

  testWidgets(
    'with the keyboard open the toast moves to the top, 16 below the top bar '
    'the top safe area, and returns when the keyboard closes',
    (tester) async {
      await _pump(tester);
      _toasts(tester).show(_saved('Saved file'));
      await tester.pump();
      final bottom = _toastRect(tester, 'Saved file');
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pumpAndSettle();
      final bar = tester.getRect(find.byType(ZodiannTopBar));
      expect(_toastRect(tester, 'Saved file').top, bar.bottom + 16);
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      expect(_toastRect(tester, 'Saved file'), bottom);
    },
  );

  testWidgets('a handle used from code outside any widget updates the '
      'screen', (tester) async {
    await _pump(tester);
    final container = _container(tester);
    final handle = container
        .read(toastControllerProvider)
        .show(_computing('Computing 10%', 0.1));
    await tester.pump();
    expect(find.text('Computing 10%'), findsOneWidget);
    handle.update(_computing('Computing 90%', 0.9));
    await tester.pump();
    expect(find.text('Computing 90%'), findsOneWidget);
    expect(find.text('Computing 10%'), findsNothing);
  });

  testWidgets('two operations stay together across navigation and finishing '
      'one leaves the other', (tester) async {
    await _pump(tester);
    final toasts = _toasts(tester);
    final export = toasts.show(_preparing('Preparing file'));
    toasts.show(_computing('Computing crossings'));
    await tester.pump();
    _container(tester).read(appRouterProvider).go(AppRoute.square.path);
    await tester.pumpAndSettle();
    expect(find.byType(ZodiannToast), findsNWidgets(2));
    export.update(_saved('Saved file'));
    await tester.pump();
    expect(find.text('Saved file'), findsOneWidget);
    expect(find.text('Computing crossings'), findsOneWidget);
  });

  testWidgets('the controller is disposed with the container: its handles '
      'go inactive', (tester) async {
    await _pump(tester);
    final handle = _toasts(tester).show(_preparing('Preparing file'));
    await tester.pump();
    expect(handle.isActive, isTrue);
    await tester.pumpWidget(const SizedBox());
    expect(handle.isActive, isFalse);
  });
}
