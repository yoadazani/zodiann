// ZOD-NFR-001: the progress toast of a long crossing search: shown only after
// a delay, throttled, always ended, and turned into the canceled toast by Stop.
import 'package:feature_wheel/feature_wheel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_ui/shared_ui.dart';

const _delay = Duration(milliseconds: 600);
const _throttle = Duration(milliseconds: 100);

void main() {
  late ZodiannToastController toasts;
  late CrossingProgressReporter reporter;
  late int stops;

  setUp(() {
    toasts = ZodiannToastController();
    stops = 0;
    reporter = CrossingProgressReporter(
      toasts: toasts,
      message: (percent) => 'Computing $percent%',
      stopLabel: 'Stop',
      canceledMessage: 'Canceled',
      dismissLabel: 'Dismiss',
      onStop: () => stops++,
    );
  });

  tearDown(() => toasts.dispose());

  // The framework checks for pending timers before a group tearDown runs, so
  // each test ends the reporter itself, as a caller ends it in a `finally`.
  void reporterTest(
    String name,
    Future<void> Function(WidgetTester tester) body,
  ) {
    testWidgets(name, (tester) async {
      try {
        await body(tester);
      } finally {
        reporter.ended();
      }
    });
  }

  ZodiannToastSpec only() {
    expect(toasts.entries, hasLength(1));
    return toasts.entries.single.spec;
  }

  reporterTest('no toast before the delay, one after', (tester) async {
    reporter.started();

    await tester.pump(_delay - const Duration(milliseconds: 1));
    expect(toasts.entries, isEmpty);

    await tester.pump(const Duration(milliseconds: 1));
    final spec = only();
    expect(spec.kind, ZodiannToastKind.progress);
    expect(spec.message, 'Computing 0%');
    expect(spec.actionLabel, 'Stop');
  });

  reporterTest('ended before the delay shows none', (tester) async {
    reporter.started();
    await tester.pump(const Duration(milliseconds: 300));

    reporter.ended();
    await tester.pump(_delay);

    expect(toasts.entries, isEmpty);
  });

  reporterTest('progress is throttled and shows the rounded percent', (
    tester,
  ) async {
    reporter.started();
    await tester.pump(_delay);

    reporter.progressed(0.426);
    expect(only().message, 'Computing 43%');
    expect(only().progress, 0.426);

    reporter.progressed(0.5);
    reporter.progressed(0.6);
    expect(only().message, 'Computing 43%', reason: 'inside the throttle');

    await tester.pump(_throttle);
    expect(only().message, 'Computing 60%', reason: 'the latest, once');
  });

  reporterTest('progress before the toast shows is used when it shows', (
    tester,
  ) async {
    reporter.started();
    reporter.progressed(0.3);
    expect(toasts.entries, isEmpty);

    await tester.pump(_delay);

    expect(only().message, 'Computing 30%');
  });

  reporterTest('ended dismisses the toast', (tester) async {
    reporter.started();
    await tester.pump(_delay);

    reporter.ended();

    expect(toasts.entries, isEmpty);
  });

  reporterTest('ended after the frame dismisses it once the frame is done', (
    tester,
  ) async {
    reporter.started();
    await tester.pump(_delay);

    reporter.ended(afterFrame: true);
    expect(toasts.entries, hasLength(1));

    await tester.pump();

    expect(toasts.entries, isEmpty);
  });

  reporterTest('a tap on Stop calls onStop', (tester) async {
    reporter.started();
    await tester.pump(_delay);

    toasts.fireAction(toasts.entries.single.id);

    expect(stops, 1);
  });

  reporterTest('canceled leaves one canceled toast that nothing changes', (
    tester,
  ) async {
    reporter.started();
    await tester.pump(_delay);
    reporter.progressed(0.5);
    reporter.progressed(0.7); // pending inside the throttle window

    reporter.canceled();
    await tester.pump(_throttle * 2);
    reporter
      ..progressed(0.9)
      ..ended()
      ..started();
    await tester.pump(_throttle * 2);

    final spec = only();
    expect(spec.kind, ZodiannToastKind.canceled);
    expect(spec.message, 'Canceled');
    expect(spec.dismissLabel, 'Dismiss');
    expect(toasts.dismissByUser(toasts.entries.single.id), isTrue);
    expect(toasts.entries, isEmpty);
  });

  reporterTest('canceled before the toast shows only stops the delay', (
    tester,
  ) async {
    reporter.started();

    reporter.canceled();
    await tester.pump(_delay);

    expect(toasts.entries, isEmpty);
  });

  reporterTest('started while a toast shows keeps one toast at 0%', (
    tester,
  ) async {
    reporter.started();
    await tester.pump(_delay);
    reporter.progressed(0.8);

    reporter.started();

    expect(only().message, 'Computing 0%');
    await tester.pump(_delay * 2);
    expect(toasts.entries, hasLength(1));
  });

  reporterTest('started while the timer is armed re-arms it', (tester) async {
    reporter.started();
    await tester.pump(const Duration(milliseconds: 400));

    reporter.started();
    await tester.pump(const Duration(milliseconds: 400));
    expect(toasts.entries, isEmpty);

    await tester.pump(const Duration(milliseconds: 200));
    expect(toasts.entries, hasLength(1));
  });

  reporterTest('a second run after ended works', (tester) async {
    reporter.started();
    await tester.pump(_delay);
    reporter.ended();

    reporter.started();
    await tester.pump(_delay);

    expect(only().kind, ZodiannToastKind.progress);
  });

  reporterTest('an error between started and ended leaves no toast', (
    tester,
  ) async {
    try {
      reporter.started();
      await tester.pump(_delay);
      reporter.progressed(0.4);
      throw StateError('boom');
    } on StateError {
      // The caller still ends the run.
    } finally {
      reporter.ended();
    }

    expect(toasts.entries, isEmpty);
  });
}
