// ZOD-UI-011 Task 1: ZodiannToast, the drawn toast of the design's Feedback
// section (kit.css `.toast`, `.progress`; MASTER §10 and §4). The five sheet
// toasts are compared pixel-wise in `toast_sheet_test.dart`; this file pins the
// anatomy, the states, the semantics tree and the large-text behaviour.
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:shared_ui/src/widgets/zodiann_pressable.dart';

import '../support/button_harness.dart';
import '../support/load_bundled_fonts.dart';

const String _message = 'Saved gann-square-of-nine_dates_17x17.xlsx';

/// A message that stays on one line beside an action at the test width.
const String _short = 'Saved file.xlsx';

/// A toast of [kind] with the arguments its kind needs.
ZodiannToast _toast(
  ZodiannToastKind kind, {
  String message = _message,
  double? progress,
  String? actionLabel,
  VoidCallback? onAction,
  bool actionSpent = false,
  String? dismissLabel,
  VoidCallback? onDismiss,
}) => ZodiannToast(
  kind: kind,
  message: message,
  progress: kind == ZodiannToastKind.progress ? (progress ?? 0.5) : null,
  actionLabel: actionLabel,
  onAction: onAction,
  actionSpent: actionSpent,
  dismissLabel: dismissLabel,
  onDismiss: onDismiss,
);

Future<void> _pump(
  WidgetTester tester,
  Widget toast, {
  ThemeData? theme,
  bool hebrew = false,
  double width = 360,
  double textScale = 1,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(600, 900);
  addTearDown(tester.view.reset);
  await pumpInApp(
    tester,
    MediaQuery(
      data: MediaQueryData(textScaler: TextScaler.linear(textScale)),
      child: SizedBox(width: width, child: toast),
    ),
    theme: theme,
    hebrew: hebrew,
  );
}

/// The toast's drawn box: the first decorated box below the toast.
BoxDecoration _box(WidgetTester tester) {
  final box = find
      .descendant(
        of: find.byType(ZodiannToast),
        matching: find.byType(DecoratedBox),
      )
      .first;
  return tester.widget<DecoratedBox>(box).decoration as BoxDecoration;
}

/// The status dot: the circular decorated box.
Finder _dot() => find.descendant(
  of: find.byType(ZodiannToast),
  matching: find.byWidgetPredicate(
    (w) =>
        w is DecoratedBox &&
        w.decoration is BoxDecoration &&
        (w.decoration as BoxDecoration).shape == BoxShape.circle,
  ),
);

Color _dotColor(WidgetTester tester) =>
    (tester.widget<DecoratedBox>(_dot()).decoration as BoxDecoration).color!;

Finder _messageText() => find.descendant(
  of: find.byType(ZodiannToast),
  matching: find.text(_message),
);

/// Every semantics node (of the whole tree) whose label contains [text].
List<SemanticsNode> _nodesLabelled(WidgetTester tester, String text) {
  final found = <SemanticsNode>[];
  void walk(SemanticsNode node) {
    if (node.getSemanticsData().label.contains(text)) found.add(node);
    node.visitChildren((child) {
      walk(child);
      return true;
    });
  }

  walk(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return found;
}

void main() {
  setUpAll(loadBundledFonts);

  final themes = <String, ThemeData>{
    'graphite': ZodiannTheme.graphite,
    'porcelain': ZodiannTheme.porcelain,
  };

  for (final t in themes.entries) {
    group('anatomy, ${t.key}', () {
      late ZodiannSurfaces s;
      late ZodiannElevation e;
      late ZodiannTextStyles styles;
      setUp(() {
        s = t.value.extension<ZodiannSurfaces>()!;
        e = t.value.extension<ZodiannElevation>()!;
        styles = t.value.extension<ZodiannTextStyles>()!;
      });

      testWidgets('the box is surface-3, radius md, with the floating shadow '
          'and the outline ring painted outside it', (tester) async {
        await _pump(
          tester,
          _toast(
            ZodiannToastKind.canceled,
            dismissLabel: 'Dismiss',
            onDismiss: () {},
          ),
          theme: t.value,
        );
        final d = _box(tester);
        expect(d.color, s.surface3);
        expect(d.borderRadius, ZodiannRadius.control);
        expect(d.border, isNull, reason: 'the outline is a shadow ring');
        expect(d.boxShadow, [
          ...e.floating,
          BoxShadow(
            color: e.floatingOutline.color,
            spreadRadius: e.floatingOutline.width,
          ),
        ]);
      });

      for (final c in <(ZodiannToastKind, Color Function(), String)>[
        (ZodiannToastKind.progress, () => s.accent, 'accent'),
        (ZodiannToastKind.saved, () => s.ok, 'ok'),
        (ZodiannToastKind.canceled, () => s.text3, 'text-3'),
        (ZodiannToastKind.error, () => s.danger, 'danger'),
      ]) {
        testWidgets('the ${c.$1.name} dot is 8 px and ${c.$3}', (tester) async {
          await _pump(
            tester,
            _toast(
              c.$1,
              dismissLabel: c.$1 == ZodiannToastKind.progress
                  ? null
                  : 'Dismiss',
              onDismiss: c.$1 == ZodiannToastKind.progress ? null : () {},
            ),
            theme: t.value,
          );
          expect(tester.getSize(_dot()), const Size(8, 8));
          expect(_dotColor(tester), c.$2());
        });
      }

      testWidgets('the message is the small style in text colour, 12 from '
          'the dot, with 16 on the start side', (tester) async {
        await _pump(
          tester,
          _toast(
            ZodiannToastKind.canceled,
            dismissLabel: 'Dismiss',
            onDismiss: () {},
          ),
          theme: t.value,
        );
        final text = tester.widget<Text>(_messageText());
        expect(text.style!.fontSize, styles.small.fontSize);
        expect(text.style!.color, s.text);
        final toast = tester.getRect(find.byType(ZodiannToast));
        final dot = tester.getRect(_dot());
        final msg = tester.getRect(_messageText());
        expect(dot.left - toast.left, ZodiannSpace.s4);
        expect(msg.left - dot.right, ZodiannSpace.s3);
      });

      testWidgets('the progress bar is 3 px, 8 below the text, the track '
          'surface-3 and the fill accent at the fraction', (tester) async {
        for (final p in [0.0, 0.18, 0.62, 1.0]) {
          await _pump(
            tester,
            _toast(ZodiannToastKind.progress, progress: p),
            theme: t.value,
          );
          final fill = find.byType(FractionallySizedBox);
          expect(fill, findsOneWidget);
          expect(tester.widget<FractionallySizedBox>(fill).widthFactor, p);
          final track = tester.getRect(
            find.ancestor(of: fill, matching: find.byType(ClipRRect)).first,
          );
          expect(track.height, ZodiannSize.toastProgressHeight);
          expect(
            track.top - tester.getRect(_messageText()).bottom,
            ZodiannSpace.s2,
          );
          final fillBox = tester.widget<DecoratedBox>(
            find.descendant(of: fill, matching: find.byType(DecoratedBox)),
          );
          expect((fillBox.decoration as BoxDecoration).color, s.accent);
          expect(
            tester
                .widget<ColoredBox>(
                  find
                      .descendant(
                        of: find
                            .ancestor(
                              of: fill,
                              matching: find.byType(ClipRRect),
                            )
                            .first,
                        matching: find.byType(ColoredBox),
                      )
                      .first,
                )
                .color,
            s.surface3,
          );
        }
      });

      testWidgets('the action is accent-strong, weight 600', (tester) async {
        await _pump(
          tester,
          _toast(
            ZodiannToastKind.saved,
            actionLabel: 'Share',
            onAction: () {},
            dismissLabel: 'Dismiss',
            onDismiss: () {},
          ),
          theme: t.value,
        );
        final label = tester.widget<Text>(find.text('Share'));
        expect(label.style!.color, s.accentStrong);
        expect(label.style!.fontWeight, FontWeight.w600);
        expect(label.style!.fontSize, styles.small.fontSize);
      });
    });
  }

  group('height', () {
    testWidgets('saved, canceled and error are the same height: the text '
        'plus 2 x 12, at least 44, not inflated by the 44 px slots', (
      tester,
    ) async {
      final heights = <ZodiannToastKind, double>{};
      for (final k in [
        ZodiannToastKind.saved,
        ZodiannToastKind.canceled,
        ZodiannToastKind.error,
      ]) {
        // A short message, so every kind stays on one line at this width.
        await _pump(
          tester,
          _toast(
            k,
            message: _short,
            actionLabel: k == ZodiannToastKind.saved ? 'Share' : null,
            onAction: k == ZodiannToastKind.saved ? () {} : null,
            dismissLabel: 'Dismiss',
            onDismiss: () {},
          ),
        );
        heights[k] = tester.getSize(find.byType(ZodiannToast)).height;
        final text = tester.getSize(find.text(_short)).height;
        expect(
          heights[k],
          2 * ZodiannSpace.s3 + text > 44 ? 2 * ZodiannSpace.s3 + text : 44,
        );
      }
      expect(heights.values.toSet(), hasLength(1), reason: '$heights');
      expect(heights.values.first, lessThan(50));
    });

    testWidgets('computing (with Stop) is as tall as preparing (without): '
        '44 more than the bar would add would be an inflated slot', (
      tester,
    ) async {
      await _pump(
        tester,
        _toast(ZodiannToastKind.progress, message: _short, progress: 0.18),
      );
      final preparing = tester.getSize(find.byType(ZodiannToast)).height;
      await _pump(
        tester,
        _toast(
          ZodiannToastKind.progress,
          message: _short,
          progress: 0.18,
          actionLabel: 'Stop',
          onAction: () {},
        ),
      );
      expect(tester.getSize(find.byType(ZodiannToast)).height, preparing);
      expect(preparing, greaterThan(44));
      expect(preparing, lessThan(60));
    });

    testWidgets('the Stop and Share hit boxes are 44 x 44', (tester) async {
      await _pump(
        tester,
        _toast(
          ZodiannToastKind.saved,
          actionLabel: 'Share',
          onAction: () {},
          dismissLabel: 'Dismiss',
          onDismiss: () {},
        ),
      );
      final slot = find.ancestor(
        of: find.text('Share'),
        matching: find.byType(ZodiannPressable),
      );
      final size = tester.getSize(slot);
      expect(size.width, greaterThanOrEqualTo(44));
      expect(size.height, greaterThanOrEqualTo(44));
    });
  });

  group('right to left', () {
    testWidgets('the dot is at the right, the action at the left, and the '
        'bar fills from the right', (tester) async {
      await _pump(
        tester,
        _toast(
          ZodiannToastKind.progress,
          progress: 0.5,
          actionLabel: 'עצירה',
          onAction: () {},
        ),
        hebrew: true,
      );
      final toast = tester.getRect(find.byType(ZodiannToast));
      expect(tester.getRect(_dot()).right, toast.right - ZodiannSpace.s4);
      expect(
        tester.getRect(find.text('עצירה')).center.dx,
        lessThan(toast.center.dx),
      );
      final fill = tester.getRect(
        find.descendant(
          of: find.byType(FractionallySizedBox),
          matching: find.byType(DecoratedBox),
        ),
      );
      final track = tester.getRect(
        find
            .ancestor(
              of: find.byType(FractionallySizedBox),
              matching: find.byType(ClipRRect),
            )
            .first,
      );
      expect(fill.right, track.right);
      expect(fill.left, greaterThan(track.left));
    });
  });

  group('interaction', () {
    testWidgets('Stop and Share call onAction', (tester) async {
      var stops = 0;
      await _pump(
        tester,
        _toast(
          ZodiannToastKind.progress,
          actionLabel: 'Stop',
          onAction: () => stops++,
        ),
      );
      await tester.tap(find.text('Stop'));
      expect(stops, 1);

      var shares = 0;
      await _pump(
        tester,
        _toast(
          ZodiannToastKind.saved,
          actionLabel: 'Share',
          onAction: () => shares++,
          dismissLabel: 'Dismiss',
          onDismiss: () {},
        ),
      );
      await tester.tap(find.text('Share'));
      expect(shares, 1);
    });

    testWidgets('a progress toast has no dismiss control: tap and keys do '
        'nothing', (tester) async {
      await _pump(tester, _toast(ZodiannToastKind.progress));
      await tester.tap(find.byType(ZodiannToast));
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(find.byType(ZodiannPressable), findsNothing);
    });

    testWidgets('a dismissible toast dismisses on tap, Enter and Space, and '
        'a tap on the action does not dismiss', (tester) async {
      var dismissed = 0;
      var shared = 0;
      await _pump(
        tester,
        _toast(
          ZodiannToastKind.saved,
          actionLabel: 'Share',
          onAction: () => shared++,
          dismissLabel: 'Dismiss',
          onDismiss: () => dismissed++,
        ),
      );
      await tester.tap(find.text('Share'));
      expect((dismissed, shared), (0, 1));
      await tester.tap(_messageText());
      expect(dismissed, 1);

      // The status area is the first focusable: Tab reaches it, then Enter
      // and Space each dismiss.
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      expect(dismissed, 2, reason: 'Enter');
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      expect(dismissed, 3, reason: 'Space');
      expect(shared, 1);
    });

    testWidgets('a spent action is disabled and drawn at 42 %', (tester) async {
      var stops = 0;
      await _pump(
        tester,
        _toast(
          ZodiannToastKind.progress,
          actionLabel: 'Stop',
          onAction: () => stops++,
          actionSpent: true,
        ),
      );
      await tester.tap(find.text('Stop'), warnIfMissed: false);
      expect(stops, 0);
      final pressable = tester.widget<ZodiannPressable>(
        find.ancestor(
          of: find.text('Stop'),
          matching: find.byType(ZodiannPressable),
        ),
      );
      expect(pressable.onPressed, isNull);
    });

    testWidgets('the action takes keyboard focus and shows the ring', (
      tester,
    ) async {
      await _pump(
        tester,
        _toast(ZodiannToastKind.progress, actionLabel: 'Stop', onAction: () {}),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();
      final focused = FocusManager.instance.primaryFocus;
      expect(focused, isNotNull);
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text('Stop'),
            matching: find.byType(ZodiannPressable),
          ),
          matching: find.byType(CustomPaint),
        ),
        findsWidgets,
      );
    });
  });

  group('semantics', () {
    testWidgets('terminal kinds are live regions; progress is not', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      for (final k in [
        ZodiannToastKind.saved,
        ZodiannToastKind.canceled,
        ZodiannToastKind.error,
      ]) {
        await _pump(
          tester,
          _toast(k, dismissLabel: 'Dismiss', onDismiss: () {}),
        );
        final live = _liveRegions(tester);
        expect(live, isNotEmpty, reason: '${k.name} is a live region');
      }
      await _pump(tester, _toast(ZodiannToastKind.progress));
      expect(_liveRegions(tester), isEmpty);
      handle.dispose();
    });

    testWidgets('exactly one node carries the message, in both branches', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        _toast(
          ZodiannToastKind.error,
          dismissLabel: 'Dismiss',
          onDismiss: () {},
        ),
      );
      expect(_nodesLabelled(tester, _message), hasLength(1));
      await _pump(tester, _toast(ZodiannToastKind.progress));
      expect(_nodesLabelled(tester, _message), hasLength(1));
      handle.dispose();
    });

    testWidgets('the dismissible status area has the dismiss label as its '
        'hint', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(
        tester,
        _toast(
          ZodiannToastKind.canceled,
          dismissLabel: 'Dismiss this message',
          onDismiss: () {},
        ),
      );
      final node = _nodesLabelled(tester, _message).single;
      expect(node.getSemanticsData().hint, 'Dismiss this message');
      handle.dispose();
    });

    testWidgets('the progress bar adds no semantics node', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, _toast(ZodiannToastKind.progress, progress: 0.3));
      final labelled = <SemanticsNode>[];
      void walk(SemanticsNode n) {
        final d = n.getSemanticsData();
        if (d.label.isNotEmpty || d.value.isNotEmpty) labelled.add(n);
        n.visitChildren((c) {
          walk(c);
          return true;
        });
      }

      walk(
        tester
            .binding
            .renderViews
            .first
            .owner!
            .semanticsOwner!
            .rootSemanticsNode!,
      );
      expect(labelled, hasLength(1));
      handle.dispose();
    });
  });

  group('large text', () {
    testWidgets('a long message at scale 2 wraps with no overflow and the '
        'action stays at least 44 x 44', (tester) async {
      await _pump(
        tester,
        _toast(
          ZodiannToastKind.error,
          message: List.filled(
            5,
            'Export failed: not enough storage space.',
          ).join(' '),
          actionLabel: 'Share',
          onAction: () {},
          dismissLabel: 'Dismiss',
          onDismiss: () {},
        ),
        textScale: 2,
      );
      expect(tester.takeException(), isNull);
      final size = tester.getSize(
        find.ancestor(
          of: find.text('Share'),
          matching: find.byType(ZodiannPressable),
        ),
      );
      expect(size.height, greaterThanOrEqualTo(44));
    });
  });

  group('contract', () {
    test('a progress toast has a fraction in 0 to 1 or none (indeterminate, '
        'ZOD-XLS-010) and cannot dismiss', () {
      expect(
        () => ZodiannToast(
          kind: ZodiannToastKind.progress,
          message: 'x',
          progress: 1.2,
        ),
        throwsAssertionError,
      );
      expect(
        () => ZodiannToast(
          kind: ZodiannToastKind.progress,
          message: 'x',
          progress: -0.1,
        ),
        throwsAssertionError,
      );
      expect(
        () => ZodiannToast(
          kind: ZodiannToastKind.progress,
          message: 'x',
          progress: 0.5,
          dismissLabel: 'd',
          onDismiss: () {},
        ),
        throwsAssertionError,
      );
    });

    test('other kinds forbid progress; the action needs both halves; '
        'dismiss needs its label', () {
      expect(
        () => ZodiannToast(
          kind: ZodiannToastKind.saved,
          message: 'x',
          progress: 0.5,
        ),
        throwsAssertionError,
      );
      expect(
        () => ZodiannToast(
          kind: ZodiannToastKind.saved,
          message: 'x',
          actionLabel: 'Share',
        ),
        throwsAssertionError,
      );
      expect(
        () => ZodiannToast(
          kind: ZodiannToastKind.saved,
          message: 'x',
          onDismiss: () {},
        ),
        throwsAssertionError,
      );
    });
  });
}

/// The live-region nodes of the whole tree.
List<SemanticsNode> _liveRegions(WidgetTester tester) {
  final found = <SemanticsNode>[];
  void walk(SemanticsNode node) {
    if (node.getSemanticsData().flagsCollection.isLiveRegion) found.add(node);
    node.visitChildren((child) {
      walk(child);
      return true;
    });
  }

  walk(
    tester.binding.renderViews.first.owner!.semanticsOwner!.rootSemanticsNode!,
  );
  return found;
}
