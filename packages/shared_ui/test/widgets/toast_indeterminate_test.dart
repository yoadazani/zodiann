// ZOD-XLS-010: the indeterminate progress bar (ZOD-UI-011 D6 amended). An
// export cannot report a fraction, so its "preparing" toast shows a segment
// that slides along the track instead of a width.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/button_harness.dart';
import '../support/load_bundled_fonts.dart';

const _barKey = ValueKey('zodiann-toast-indeterminate-bar');

Future<void> _pump(
  WidgetTester tester, {
  bool disableAnimations = false,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(600, 900);
  addTearDown(tester.view.reset);
  await pumpInApp(
    tester,
    MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: const SizedBox(
        width: 360,
        child: ZodiannToast(
          kind: ZodiannToastKind.progress,
          message: 'Preparing file.xlsx',
        ),
      ),
    ),
  );
}

/// The sliding segment: the widget the bar animates.
Finder _segment() => find.descendant(
  of: find.byKey(_barKey),
  matching: find.byType(FractionallySizedBox),
);

void main() {
  setUpAll(loadBundledFonts);

  testWidgets('an indeterminate progress toast draws the indeterminate bar', (
    tester,
  ) async {
    await _pump(tester);
    expect(find.byKey(_barKey), findsOneWidget);
    expect(find.text('Preparing file.xlsx'), findsOneWidget);
    // Remove the repeating ticker before the test ends.
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a determinate toast has no indeterminate bar', (tester) async {
    await pumpInApp(
      tester,
      const SizedBox(
        width: 360,
        child: ZodiannToast(
          kind: ZodiannToastKind.progress,
          message: 'Computing',
          progress: 0.5,
        ),
      ),
    );
    expect(find.byKey(_barKey), findsNothing);
  });

  testWidgets('the indeterminate bar is static under disableAnimations', (
    tester,
  ) async {
    await _pump(tester, disableAnimations: true);
    final before = tester.getTopLeft(_segment());
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.getTopLeft(_segment()), before);
    await tester.pumpAndSettle();
  });

  testWidgets('the indeterminate bar moves otherwise', (tester) async {
    await _pump(tester);
    final before = tester.getTopLeft(_segment());
    await tester.pump(const Duration(milliseconds: 400));
    expect(tester.getTopLeft(_segment()), isNot(before));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the bar stays inside its track while it moves', (tester) async {
    await _pump(tester);
    final track = tester.getRect(find.byKey(_barKey));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 100));
      final seg = tester.getRect(_segment());
      expect(seg.left, greaterThanOrEqualTo(track.left - 0.01));
      expect(seg.right, lessThanOrEqualTo(track.right + 0.01));
    }
    await tester.pumpWidget(const SizedBox());
  });

  test('preparingIndeterminate is a progress toast without a fraction', () {
    const spec = ZodiannToastSpec.preparingIndeterminate(message: 'Preparing');
    expect(spec.kind, ZodiannToastKind.progress);
    expect(spec.progress, isNull);
    expect(spec.actionLabel, isNull);
    expect(spec.onAction, isNull);
    expect(spec.dismissLabel, isNull);
  });

  test('an indeterminate preparing toast updates to saved on one handle', () {
    final controller = ZodiannToastController();
    addTearDown(controller.dispose);
    final handle = controller.show(
      const ZodiannToastSpec.preparingIndeterminate(message: 'Preparing'),
    );
    expect(controller.entries.single.spec.progress, isNull);
    final updated = handle.update(
      ZodiannToastSpec.saved(
        message: 'Saved',
        shareLabel: 'Share',
        onShare: () {},
        dismissLabel: 'Dismiss',
      ),
    );
    expect(updated, isTrue);
    expect(controller.entries.single.spec.kind, ZodiannToastKind.saved);
    expect(controller.entries, hasLength(1));
  });
}
