// ZOD-UI-016: ZodiannSegmentedControl adapts to narrow widths and large text:
// one line when the labels fit, wrapped labels (word boundaries, at most two
// lines) when they do not, and a vertical stack when a word does not fit.
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:shared_ui/src/widgets/zodiann_segmented_control.dart'
    show ZodiannSegmentedMode;
import 'package:shared_ui/src/widgets/zodiann_pressable.dart';

import '../support/button_harness.dart';
import '../support/golden_copy.dart';
import '../support/load_bundled_fonts.dart';

List<ZodiannSegment<String>> _segs(List<String> labels) => [
  for (final l in labels) ZodiannSegment(value: l, label: l),
];

/// Pumps a control in a phone-sized view [width] dp wide, at text [scale].
Future<void> pumpControl(
  WidgetTester tester, {
  required List<String> labels,
  String? value,
  double width = 390,
  double scale = 1.0,
  bool rtl = false,
  bool? expand,
  bool tight = false,
  ValueChanged<String>? onChanged,
  List<ZodiannSegment<String>>? segments,
  Widget Function(Widget control)? wrap,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(width, 900);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final list = segments ?? _segs(labels);
  await pumpInApp(
    tester,
    Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: (wrap ?? (w) => w)(
          ZodiannSegmentedControl<String>(
            segments: list,
            value: value ?? list.first.value,
            onChanged: onChanged ?? (_) {},
            expand: expand,
            tightSegments: tight,
            semanticLabel: 'group',
          ),
        ),
      ),
    ),
    hebrew: rtl,
  );
}

ZodiannSegmentedMode modeOf(WidgetTester tester) {
  for (final mode in ZodiannSegmentedMode.values) {
    if (find.byKey(ValueKey(mode)).evaluate().isNotEmpty) return mode;
  }
  throw StateError('no mode marker in the tree');
}

/// Every label is shown whole: no ellipsis, no mid-word break, at most two
/// lines unless stacked, and nothing overflowed (D9).
void expectEveryLabelWhole(WidgetTester tester, List<String> labels) {
  expect(tester.takeException(), isNull, reason: 'overflow or error');
  final stacked = modeOf(tester) == ZodiannSegmentedMode.stacked;
  for (final label in labels) {
    final p = tester.renderObject<RenderParagraph>(find.text(label).first);
    expect(p.didExceedMaxLines, isFalse, reason: '"$label" exceeded its lines');
    // The paragraph as the render object laid it out.
    final rendered = TextPainter(
      text: p.text,
      textDirection: p.textDirection,
      textScaler: p.textScaler,
      locale: p.locale,
      maxLines: p.maxLines,
      ellipsis: p.overflow == TextOverflow.ellipsis ? '…' : null,
    )..layout(maxWidth: p.constraints.maxWidth);
    final lines = rendered.computeLineMetrics();
    rendered.dispose();
    final scratch = TextPainter(
      text: p.text,
      textDirection: p.textDirection,
      textScaler: p.textScaler,
      locale: p.locale,
    );
    if (lines.length == 1) {
      scratch.layout();
      expect(
        lines.single.width,
        closeTo(scratch.width, 0.5),
        reason: '"$label" is ellipsized or clipped',
      );
    } else {
      scratch.layout(maxWidth: p.size.width);
      expect(
        lines.length,
        scratch.computeLineMetrics().length,
        reason: '"$label" lines differ from a free layout',
      );
      if (!stacked) {
        expect(lines.length, lessThanOrEqualTo(2), reason: '"$label" lines');
      }
    }
    final longest = lines.map((l) => l.width).reduce(math.max);
    scratch.layout();
    final chunk = TextPainter(
      text: p.text,
      textDirection: p.textDirection,
      textScaler: p.textScaler,
      locale: p.locale,
    )..layout();
    expect(
      longest,
      greaterThanOrEqualTo(chunk.minIntrinsicWidth - 0.5),
      reason: '"$label" is broken inside a word',
    );
    scratch.dispose();
    chunk.dispose();
  }
}

/// One real (or, for Settings, planned) control: its labels in a language and
/// whether its consumer passes tightSegments on a phone.
class _Set {
  const _Set(
    this.name,
    this.en,
    this.he, {
    this.tight = false,
    this.icons = false,
  });
  final String name;
  final List<String> en;
  final List<String> he;
  final bool tight;
  final bool icons;
}

List<_Set> _realSets() {
  final en = GoldenCopy(hebrew: false).l10n;
  final he = GoldenCopy(hebrew: true).l10n;
  return [
    // The Settings controls (ZOD-SET-002..004) are not built yet; their labels
    // are the ones the owner saw clipped on the device and are re-checked there.
    const _Set(
      'language',
      ['System', 'English', 'עברית'],
      ['מערכת', 'English', 'עברית'],
    ),
    const _Set('theme', ['System', 'Dark', 'Light'], ['מערכת', 'כהה', 'בהיר']),
    const _Set(
      'date order',
      ['Day/month', 'Month/day'],
      ['יום/חודש', 'חודש/יום'],
    ),
    _Set(
      'square mode',
      [en.squareModeNumbers, en.squareModeDates, en.squareModeDateTime],
      [he.squareModeNumbers, he.squareModeDates, he.squareModeDateTime],
    ),
    _Set(
      'square size',
      ['9×9', '13×13', '17×17', '21×21', en.squareSizeCustom],
      ['9×9', '13×13', '17×17', '21×21', he.squareSizeCustom],
      tight: true,
    ),
    _Set(
      'wheel step',
      [
        en.wheelTimeStepHour,
        en.wheelTimeStepDay,
        en.wheelTimeStepWeek,
        en.wheelTimeStepThirtyDays,
      ],
      [
        he.wheelTimeStepHour,
        he.wheelTimeStepDay,
        he.wheelTimeStepWeek,
        he.wheelTimeStepThirtyDays,
      ],
      tight: true,
    ),
    _Set(
      'wheel mode bar',
      [en.wheelDragRotate, en.wheelDragChangeDate],
      [he.wheelDragRotate, he.wheelDragChangeDate],
      icons: true,
    ),
  ];
}

/// Pumps a real control set the way its consumer does (phone, expanded).
Future<void> _pumpSet(
  WidgetTester tester,
  _Set set, {
  required bool rtl,
  required double width,
  required double scale,
}) {
  final labels = rtl ? set.he : set.en;
  return pumpControl(
    tester,
    labels: labels,
    width: width,
    scale: scale,
    rtl: rtl,
    tight: set.tight,
    segments: set.icons
        ? [
            ZodiannSegment(
              value: labels[0],
              label: labels[0],
              icon: ZodiannIcons.rotate,
            ),
            ZodiannSegment(
              value: labels[1],
              label: labels[1],
              icon: ZodiannIcons.datewheel,
            ),
          ]
        : null,
  );
}

/// What the rendered control must be, worked out from the requirements and
/// the rendered text alone (never from the control's own measuring):
///
/// - the segments of a phone control share the width equally, after the 4 dp
///   frame (3 inset + 1 hairline) on each side and 2 dp between segments;
/// - a segment's label has its width less 12 dp of padding a side (4 when
///   tight) less the 16 dp icon and its 6 dp gap, if any;
/// - one line when every label fits that on one line; otherwise wrapped when
///   every segment is at least 44 dp wide, no word is wider than its room and
///   no label needs a third line; otherwise stacked.
ZodiannSegmentedMode requiredMode(
  WidgetTester tester,
  List<String> labels, {
  required double controlWidth,
  required bool tight,
  required bool icons,
}) {
  final n = labels.length;
  final segmentWidth = (controlWidth - 2 * 4 - (n - 1) * 2) / n;
  final inset = tight ? 4.0 : 12.0;
  final iconPart = icons ? 16.0 + 6.0 : 0.0;
  final room = segmentWidth - 2 * inset - iconPart;
  TextPainter painter(String label, {int? maxLines}) {
    final p = tester.renderObject<RenderParagraph>(find.text(label).first);
    return TextPainter(
      text: p.text,
      textDirection: p.textDirection,
      textScaler: p.textScaler,
      locale: p.locale,
      maxLines: maxLines,
    );
  }

  var everyLabelOnOneLine = true;
  var everyLabelWrapsWhole = segmentWidth >= 44;
  for (final label in labels) {
    final one = painter(label, maxLines: 1)..layout();
    if (one.width > room + 0.01) everyLabelOnOneLine = false;
    // The longest word is read from a layout without a width limit: in a room
    // narrower than a word the engine reports the width of the pieces it broke
    // the word into (seen on a Galaxy A51 and in this host engine), which would
    // call a broken word "fitting".
    one.dispose();
    final free = painter(label)..layout();
    final longestWord = free.minIntrinsicWidth;
    free.dispose();
    final two = painter(label, maxLines: 2)..layout(maxWidth: room);
    if (longestWord > room + 0.01 || two.didExceedMaxLines) {
      everyLabelWrapsWhole = false;
    }
    two.dispose();
  }
  if (everyLabelOnOneLine) return ZodiannSegmentedMode.oneLine;
  return everyLabelWrapsWhole
      ? ZodiannSegmentedMode.wrapped
      : ZodiannSegmentedMode.stacked;
}

// Sentences with short words: they wrap at spaces long before a word breaks.
const _modes3 = ['Numbers', 'Dates', 'Date and time'];
const _sentences = ['Open the old door now', 'Close the window as well'];

void main() {
  setUpAll(loadBundledFonts);

  group('oneLine', () {
    testWidgets('is kept when every label fits (390 dp, scale 1.0)', (
      tester,
    ) async {
      const labels = ['Numbers', 'Dates', 'Date and time'];
      await pumpControl(tester, labels: labels);
      expect(modeOf(tester), ZodiannSegmentedMode.oneLine);
      expectEveryLabelWhole(tester, labels);
      final style = tester.widget<DefaultTextStyle>(
        find
            .ancestor(
              of: find.text('Date and time'),
              matching: find.byType(DefaultTextStyle),
            )
            .first,
      );
      expect(style.maxLines, 1);
      expect(style.softWrap, isFalse);
      expect(style.overflow, TextOverflow.ellipsis);
    });

    testWidgets('shows "Date and time" whole at 411 dp and scale 1.1', (
      tester,
    ) async {
      const labels = ['Numbers', 'Dates', 'Date and time'];
      await pumpControl(tester, labels: labels, width: 411, scale: 1.1);
      expectEveryLabelWhole(tester, labels);
    });

    testWidgets('keeps its size: 44 layout box, 40 drawn track', (
      tester,
    ) async {
      await pumpControl(tester, labels: ['Numbers', 'Dates', 'Date and time']);
      final box = tester.getSize(find.byType(ZodiannSegmentedControl<String>));
      expect(box.height, 44);
      expect(box.width, 390);
    });
  });

  group('wrapped', () {
    testWidgets('wraps at word boundaries when words fit their segment', (
      tester,
    ) async {
      await pumpControl(tester, labels: _sentences, width: 320);
      expect(modeOf(tester), ZodiannSegmentedMode.wrapped);
      expectEveryLabelWhole(tester, _sentences);
      final box = tester.getSize(find.byType(ZodiannSegmentedControl<String>));
      expect(box.height, greaterThanOrEqualTo(44));
      for (final label in _sentences) {
        final slot = tester.getSize(
          find
              .ancestor(
                of: find.text(label),
                matching: find.byType(ZodiannPressable),
              )
              .first,
        );
        expect(slot.height, greaterThanOrEqualTo(44));
      }
    });

    testWidgets('wraps in Hebrew too', (tester) async {
      const labels = ['פתחו את הדלת הישנה עכשיו', 'סגרו את החלון הגדול גם כן'];
      await pumpControl(tester, labels: labels, width: 320, rtl: true);
      expect(modeOf(tester), ZodiannSegmentedMode.wrapped);
      expectEveryLabelWhole(tester, labels);
    });

    testWidgets('a longer label moves the whole control to the next mode', (
      tester,
    ) async {
      await pumpControl(tester, labels: ['Dates', 'Numbers'], width: 200);
      expect(modeOf(tester), ZodiannSegmentedMode.oneLine);
      await pumpControl(
        tester,
        labels: ['Dates', 'Numbers and dates'],
        width: 200,
      );
      expect(modeOf(tester), ZodiannSegmentedMode.wrapped);
    });

    testWidgets('a planned longest label stays inert and focus-skipped', (
      tester,
    ) async {
      final calls = <String>[];
      final segments = [
        const ZodiannSegment(value: 'a', label: 'Open the old door'),
        const ZodiannSegment(
          value: 'b',
          label: 'Sidereal wheel (planned)',
          planned: true,
        ),
      ];
      await pumpControl(
        tester,
        labels: const [],
        segments: segments,
        width: 260,
        onChanged: calls.add,
      );
      expect(modeOf(tester), ZodiannSegmentedMode.wrapped);
      await tester.tap(find.text('Sidereal wheel (planned)'));
      await tester.pump();
      expect(calls, isEmpty);
    });

    testWidgets('icons, a single segment, tight and unexpanded all lay out', (
      tester,
    ) async {
      final segments = [
        const ZodiannSegment(
          value: 'a',
          label: 'Rotate the wheel now',
          icon: ZodiannIcons.rotate,
        ),
        const ZodiannSegment(
          value: 'b',
          label: 'Change the date now',
          icon: ZodiannIcons.datewheel,
        ),
      ];
      await pumpControl(
        tester,
        labels: const [],
        segments: segments,
        width: 300,
        scale: 1.5,
      );
      expect(tester.takeException(), isNull);
      expect(modeOf(tester), ZodiannSegmentedMode.stacked);
      await pumpControl(tester, labels: ['Only one segment here'], width: 200);
      expect(tester.takeException(), isNull);
      expect(modeOf(tester), ZodiannSegmentedMode.oneLine);
      await pumpControl(
        tester,
        labels: _sentences,
        width: 320,
        tight: true,
        expand: false,
      );
      expect(tester.takeException(), isNull);
      expect(modeOf(tester), ZodiannSegmentedMode.oneLine);
      await pumpControl(tester, labels: _sentences, width: 260, expand: false);
      expect(modeOf(tester), ZodiannSegmentedMode.wrapped);
      expectEveryLabelWhole(tester, _sentences);
    });

    testWidgets('an unbounded width lays out at content width', (tester) async {
      await pumpInApp(
        tester,
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ZodiannSegmentedControl<String>(
            segments: _segs(_sentences),
            value: _sentences.first,
            onChanged: (_) {},
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(modeOf(tester), ZodiannSegmentedMode.oneLine);
    });
  });

  group('stacked', () {
    const modes = ['Numbers', 'Dates', 'Date and time'];

    testWidgets('is chosen when a word does not fit its segment', (
      tester,
    ) async {
      await pumpControl(tester, labels: modes, width: 320, scale: 2.0);
      expect(modeOf(tester), ZodiannSegmentedMode.stacked);
      expectEveryLabelWhole(tester, modes);
    });

    testWidgets('a label that is one long word is stacked, never wrapped', (
      tester,
    ) async {
      const en = ['Abcdefghijklmnopqrstuvwxyz', 'Zyxwvutsrqponmlkjihgfedcba'];
      await pumpControl(tester, labels: en, width: 320);
      expect(modeOf(tester), ZodiannSegmentedMode.stacked);
      expectEveryLabelWhole(tester, en);
      const he = ['אבגדהוזחטיכלמנסעפצקרשת', 'תשרקצפעסנמלכיטחזוהדגבא'];
      await pumpControl(tester, labels: he, width: 320, rtl: true);
      expect(modeOf(tester), ZodiannSegmentedMode.stacked);
      expectEveryLabelWhole(tester, he);
    });

    testWidgets('a narrow parent shows whole labels instead of ellipsizing', (
      tester,
    ) async {
      await pumpInApp(
        tester,
        SizedBox(
          width: 120,
          child: ZodiannSegmentedControl<String>(
            segments: _segs(modes),
            value: 'Dates',
            onChanged: (_) {},
          ),
        ),
      );
      expect(modeOf(tester), ZodiannSegmentedMode.stacked);
      expectEveryLabelWhole(tester, modes);
    });

    testWidgets('a three-line label is not ellipsized', (tester) async {
      const labels = [
        'one two three four five six seven eight nine ten eleven twelve',
        'ten',
      ];
      await pumpControl(tester, labels: labels, width: 180);
      expect(modeOf(tester), ZodiannSegmentedMode.stacked);
      expectEveryLabelWhole(tester, labels);
      final lines = tester
          .renderObject<RenderParagraph>(find.text(labels.first))
          .size
          .height;
      expect(lines, greaterThan(40), reason: 'wrapped onto three lines');
    });

    testWidgets('only a chunk wider than the whole row is cut, at two lines', (
      tester,
    ) async {
      await pumpInApp(
        tester,
        SizedBox(
          width: 60,
          child: ZodiannSegmentedControl<String>(
            segments: _segs(const ['Supercalifragilistic', 'Ok']),
            value: 'Ok',
            onChanged: (_) {},
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(modeOf(tester), ZodiannSegmentedMode.stacked);
      final p = tester.renderObject<RenderParagraph>(
        find.text('Supercalifragilistic'),
      );
      expect(p.maxLines, 2);
      expect(p.overflow, TextOverflow.ellipsis);
      final ok = tester.renderObject<RenderParagraph>(find.text('Ok'));
      expect(ok.maxLines, isNull, reason: 'other labels are not capped');
    });

    testWidgets('every slot is at least 44 x 44 and 8 dp apart, full width', (
      tester,
    ) async {
      await pumpControl(tester, labels: modes, width: 320, scale: 2.0);
      final rects = [
        for (final l in modes)
          tester.getRect(
            find
                .ancestor(
                  of: find.text(l),
                  matching: find.byType(ZodiannPressable),
                )
                .first,
          ),
      ];
      for (final r in rects) {
        expect(r.height, greaterThanOrEqualTo(44));
        expect(r.width, greaterThanOrEqualTo(44));
        expect(r.width, rects.first.width, reason: 'full width');
      }
      for (var i = 1; i < rects.length; i++) {
        expect(rects[i].top - rects[i - 1].bottom, greaterThanOrEqualTo(8));
      }
    });

    for (final rtl in [false, true]) {
      testWidgets('reads top to bottom in logical order (rtl: $rtl)', (
        tester,
      ) async {
        await pumpControl(
          tester,
          labels: modes,
          width: 320,
          scale: 2.0,
          rtl: rtl,
        );
        final tops = [
          for (final l in modes) tester.getTopLeft(find.text(l)).dy,
        ];
        expect(tops, [...tops]..sort());
      });
    }

    testWidgets('tap selects, the planned segment is inert', (tester) async {
      final calls = <String>[];
      final segments = [
        const ZodiannSegment(value: 'a', label: 'Numbers'),
        const ZodiannSegment(value: 'b', label: 'Dates', planned: true),
        const ZodiannSegment(value: 'c', label: 'Date and time'),
      ];
      await pumpControl(
        tester,
        labels: const [],
        segments: segments,
        width: 320,
        scale: 2.0,
        onChanged: calls.add,
      );
      expect(modeOf(tester), ZodiannSegmentedMode.stacked);
      await tester.tap(find.text('Dates'));
      await tester.tap(find.text('Date and time'));
      await tester.pump();
      expect(calls, ['c']);
    });

    testWidgets('the selected segment keeps its filled, ringed thumb', (
      tester,
    ) async {
      await pumpControl(
        tester,
        labels: modes,
        value: 'Dates',
        width: 320,
        scale: 2.0,
      );
      BoxDecoration deco(String l) =>
          tester
                  .widget<AnimatedContainer>(
                    find.descendant(
                      of: find.ancestor(
                        of: find.text(l),
                        matching: find.byType(ZodiannPressable),
                      ),
                      matching: find.byType(AnimatedContainer),
                    ),
                  )
                  .decoration!
              as BoxDecoration;
      expect(deco('Dates').color!.a, greaterThan(0));
      expect(deco('Dates').border!.top.color.a, greaterThan(0));
      expect(deco('Numbers').color!.a, 0);
    });
  });

  group('every real control set', () {
    for (final set in _realSets()) {
      for (final rtl in [false, true]) {
        for (final width in [320.0, 390.0, 411.0]) {
          for (final scale in [1.0, 1.5, 2.0]) {
            testWidgets(
              '${set.name} ${rtl ? "he" : "en"} $width dp x$scale shows whole '
              'labels in the mode the requirements call for',
              (tester) async {
                final labels = rtl ? set.he : set.en;
                await _pumpSet(
                  tester,
                  set,
                  rtl: rtl,
                  width: width,
                  scale: scale,
                );
                expect(
                  modeOf(tester),
                  requiredMode(
                    tester,
                    labels,
                    // A phone control fills the view.
                    controlWidth: width,
                    tight: set.tight,
                    icons: set.icons,
                  ),
                );
                expectEveryLabelWhole(tester, labels);
                // Requirement: the one-line look is unchanged at normal widths
                // and text scales.
                if (width >= 390 && scale == 1.0) {
                  expect(modeOf(tester), ZodiannSegmentedMode.oneLine);
                }
              },
            );
          }
        }
      }
    }
  });

  // Boundaries worked out by hand from the requirements: a phone control's
  // segments share the width after a 4 dp frame a side and 2 dp between them,
  // and a segment's label has its width less 12 dp (tight: 4) of padding a
  // side. Label widths are those of the rendered text, measured here.
  group('the mode changes exactly where the requirements put the boundary', () {
    // Measures strings the way the control's labels are drawn (scale 1.0).
    Future<double Function(String)> widthOf(WidgetTester tester) async {
      await pumpControl(tester, labels: const ['Numbers', 'Dates']);
      final p = tester.renderObject<RenderParagraph>(find.text('Numbers'));
      final style = (p.text as TextSpan).style;
      return (String text) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: p.textDirection,
          textScaler: p.textScaler,
          locale: p.locale,
          maxLines: 1,
        )..layout();
        final w = painter.width;
        painter.dispose();
        return w;
      };
    }

    // Two equal segments in a control [width] wide.
    double twoSegments(double room, {double padding = 12}) =>
        2 * (room + 2 * padding) + 2 + 8;

    testWidgets('one line holds to the last dp that fits the longest label', (
      tester,
    ) async {
      final w = await widthOf(tester);
      const labels = ['Alpha beta', 'Gamma delta epsilon'];
      final fits = twoSegments(w(labels.last));
      await pumpControl(tester, labels: labels, width: fits);
      expect(modeOf(tester), ZodiannSegmentedMode.oneLine);
      await pumpControl(tester, labels: labels, width: fits - 1);
      expect(modeOf(tester), ZodiannSegmentedMode.wrapped);
    });

    testWidgets('tight segments pad 4, so one line holds to a narrower width', (
      tester,
    ) async {
      final w = await widthOf(tester);
      const labels = ['Alpha beta', 'Gamma delta epsilon'];
      final fits = twoSegments(w(labels.last), padding: 4);
      await pumpControl(tester, labels: labels, width: fits, tight: true);
      expect(modeOf(tester), ZodiannSegmentedMode.oneLine);
      await pumpControl(tester, labels: labels, width: fits - 1, tight: true);
      expect(modeOf(tester), ZodiannSegmentedMode.wrapped);
    });

    testWidgets('wrapping holds to the last dp that fits the longest word', (
      tester,
    ) async {
      final w = await widthOf(tester);
      const labels = ['Alphabetical soup', 'Alphabetical stew'];
      final fits = twoSegments(w('Alphabetical'));
      await pumpControl(tester, labels: labels, width: fits);
      expect(modeOf(tester), ZodiannSegmentedMode.wrapped);
      await pumpControl(tester, labels: labels, width: fits - 1);
      expect(modeOf(tester), ZodiannSegmentedMode.stacked);
    });

    testWidgets('a label needing a third line is stacked, two lines wrap', (
      tester,
    ) async {
      final w = await widthOf(tester);
      const labels = [
        'Alphabet Alphabet Alphabet',
        'Alphabet Alphabet Alphabets',
      ];
      // The room of two words and the space between them.
      final fits = twoSegments(w('Alphabet Alphabet'));
      await pumpControl(tester, labels: labels, width: fits);
      expect(modeOf(tester), ZodiannSegmentedMode.wrapped);
      await pumpControl(tester, labels: labels, width: fits - 1);
      expect(modeOf(tester), ZodiannSegmentedMode.stacked);
    });

    testWidgets('a segment under 44 dp wide is stacked, from 44 dp wrapped', (
      tester,
    ) async {
      final w = await widthOf(tester);
      const labels = [
        'Ab Cd',
        'Ef Gh',
        'Ij Kl',
        'Mn Op',
        'Qr St',
        'Uv Wx',
        'Yz Ab',
      ];
      // Seven segments of 44 dp, six 2 dp gaps and the frame.
      const exactly = 7 * 44.0 + 6 * 2 + 8;
      // The words fit well within a 44 dp segment, so only its width decides.
      expect(w('Ab'), lessThan(44 - 24));
      expect(w('Ab Cd') + 24, greaterThan(44), reason: 'one line cannot fit');
      await pumpControl(tester, labels: labels, width: exactly);
      expect(modeOf(tester), ZodiannSegmentedMode.wrapped);
      await pumpControl(tester, labels: labels, width: exactly - 1);
      expect(modeOf(tester), ZodiannSegmentedMode.stacked);
    });
  });

  // Less room never calls for a less intrusive mode: a stated requirement that
  // needs no table of results.
  group('a larger text scale or a narrower width never relaxes the mode', () {
    for (final set in _realSets()) {
      for (final rtl in [false, true]) {
        testWidgets('${set.name} ${rtl ? "he" : "en"}', (tester) async {
          Future<int> modeAt(double width, double scale) async {
            await _pumpSet(tester, set, rtl: rtl, width: width, scale: scale);
            return modeOf(tester).index;
          }

          const widths = [411.0, 390.0, 320.0];
          const scales = [1.0, 1.5, 2.0];
          final grid = [
            for (final w in widths)
              [for (final k in scales) await modeAt(w, k)],
          ];
          for (var w = 0; w < widths.length; w++) {
            for (var k = 0; k < scales.length; k++) {
              if (k > 0) {
                expect(
                  grid[w][k],
                  greaterThanOrEqualTo(grid[w][k - 1]),
                  reason: 'scale ${scales[k]} at ${widths[w]} dp',
                );
              }
              if (w > 0) {
                expect(
                  grid[w][k],
                  greaterThanOrEqualTo(grid[w - 1][k]),
                  reason: '${widths[w]} dp at scale ${scales[k]}',
                );
              }
            }
          }
        });
      }
    }
  });

  group('keyboard', () {
    String? focused() => WidgetsBinding
        .instance
        .focusManager
        .primaryFocus
        ?.context
        ?.findAncestorWidgetOfExactType<ZodiannPressable>()
        ?.semanticLabel;
    Future<void> key(WidgetTester tester, LogicalKeyboardKey k) async {
      await tester.sendKeyEvent(k);
      await tester.pump();
    }

    final segments = [
      const ZodiannSegment(value: 'a', label: 'Numbers'),
      const ZodiannSegment(value: 'b', label: 'Dates', planned: true),
      const ZodiannSegment(value: 'c', label: 'Date and time'),
    ];

    testWidgets('stacked: Up and Down move focus without selecting', (
      tester,
    ) async {
      final calls = <String>[];
      await pumpControl(
        tester,
        labels: const [],
        segments: segments,
        width: 320,
        scale: 2.0,
        onChanged: calls.add,
      );
      expect(modeOf(tester), ZodiannSegmentedMode.stacked);
      await key(tester, LogicalKeyboardKey.tab);
      expect(focused(), 'Numbers');
      await key(tester, LogicalKeyboardKey.arrowDown);
      expect(focused(), 'Date and time', reason: 'skips the planned one');
      await key(tester, LogicalKeyboardKey.arrowDown);
      expect(focused(), 'Date and time', reason: 'nothing below to go to');
      await key(tester, LogicalKeyboardKey.arrowRight);
      await key(tester, LogicalKeyboardKey.arrowLeft);
      expect(focused(), 'Date and time', reason: 'sideways does nothing');
      await key(tester, LogicalKeyboardKey.arrowUp);
      expect(focused(), 'Numbers');
      expect(calls, isEmpty);
    });

    testWidgets('wrapped: Left and Right move focus, Up and Down do not', (
      tester,
    ) async {
      await pumpControl(tester, labels: _sentences, width: 320);
      expect(modeOf(tester), ZodiannSegmentedMode.wrapped);
      await key(tester, LogicalKeyboardKey.tab);
      expect(focused(), _sentences.first);
      await key(tester, LogicalKeyboardKey.arrowRight);
      expect(focused(), _sentences.last);
    });

    testWidgets('a mode change keeps focus, selection and the slot state', (
      tester,
    ) async {
      await pumpControl(tester, labels: _modes3, value: 'Dates');
      expect(modeOf(tester), ZodiannSegmentedMode.oneLine);
      await key(tester, LogicalKeyboardKey.tab);
      await key(tester, LogicalKeyboardKey.arrowRight);
      final node = FocusManager.instance.primaryFocus;
      expect(focused(), 'Dates');
      final state = tester.state(
        find
            .ancestor(
              of: find.text('Dates'),
              matching: find.byType(ZodiannPressable),
            )
            .first,
      );
      await pumpControl(
        tester,
        labels: _modes3,
        value: 'Dates',
        width: 320,
        scale: 2.0,
      );
      expect(modeOf(tester), ZodiannSegmentedMode.stacked);
      expect(FocusManager.instance.primaryFocus, same(node));
      expect(
        tester.state(
          find
              .ancestor(
                of: find.text('Dates'),
                matching: find.byType(ZodiannPressable),
              )
              .first,
        ),
        same(state),
      );
      await pumpControl(tester, labels: _modes3, value: 'Dates');
      expect(modeOf(tester), ZodiannSegmentedMode.oneLine);
      expect(FocusManager.instance.primaryFocus, same(node));
    });
  });

  group('keyboard focus enters, moves within and leaves the control', () {
    String? owner() => FocusManager.instance.primaryFocus?.debugLabel;
    Future<void> key(WidgetTester tester, LogicalKeyboardKey k) async {
      await tester.sendKeyEvent(k);
      await tester.pump();
    }

    // A focusable above and below the control, as in a settings panel.
    Widget Function(Widget) around() =>
        (control) => SizedBox(
          width: double.infinity,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Focus(
                debugLabel: 'above',
                autofocus: true,
                child: const SizedBox(width: 100, height: 40),
              ),
              control,
              Focus(
                debugLabel: 'below',
                child: const SizedBox(width: 100, height: 40),
              ),
            ],
          ),
        );

    final segments = [
      const ZodiannSegment(value: 'a', label: 'Numbers'),
      const ZodiannSegment(value: 'b', label: 'Dates', planned: true),
      const ZodiannSegment(value: 'c', label: 'Date and time'),
    ];

    testWidgets('stacked: Down enters at the top, Up and Down move within, '
        'Up and Down at the ends leave', (tester) async {
      final calls = <String>[];
      await pumpControl(
        tester,
        labels: const [],
        segments: segments,
        width: 320,
        scale: 2.0,
        onChanged: calls.add,
        wrap: around(),
      );
      expect(modeOf(tester), ZodiannSegmentedMode.stacked);
      expect(owner(), 'above');
      await key(tester, LogicalKeyboardKey.arrowDown);
      expect(owner(), 'segment Numbers', reason: 'enters at the first');
      await key(tester, LogicalKeyboardKey.arrowDown);
      expect(owner(), 'segment Date and time', reason: 'skips the planned');
      await key(tester, LogicalKeyboardKey.arrowDown);
      expect(owner(), 'below', reason: 'Down at the last segment leaves');
      await key(tester, LogicalKeyboardKey.arrowUp);
      expect(owner(), 'segment Date and time', reason: 'enters at the last');
      await key(tester, LogicalKeyboardKey.arrowUp);
      expect(owner(), 'segment Numbers');
      await key(tester, LogicalKeyboardKey.arrowUp);
      expect(owner(), 'above', reason: 'Up at the first segment leaves');
      expect(calls, isEmpty, reason: 'moving focus never selects');
    });

    testWidgets('stacked: with one enabled segment both Up and Down leave', (
      tester,
    ) async {
      await pumpControl(
        tester,
        labels: const [],
        segments: [
          const ZodiannSegment(value: 'a', label: 'Numbers', planned: true),
          const ZodiannSegment(value: 'b', label: 'Dates'),
          const ZodiannSegment(
            value: 'c',
            label: 'Date and time',
            planned: true,
          ),
        ],
        value: 'b',
        width: 320,
        scale: 2.0,
        wrap: around(),
      );
      expect(modeOf(tester), ZodiannSegmentedMode.stacked);
      await key(tester, LogicalKeyboardKey.arrowDown);
      expect(owner(), 'segment Dates');
      await key(tester, LogicalKeyboardKey.arrowDown);
      expect(owner(), 'below');
      await key(tester, LogicalKeyboardKey.arrowUp);
      expect(owner(), 'segment Dates');
      await key(tester, LogicalKeyboardKey.arrowUp);
      expect(owner(), 'above');
    });

    testWidgets('stacked: Tab still walks in, through and out', (tester) async {
      await pumpControl(
        tester,
        labels: const [],
        segments: segments,
        width: 320,
        scale: 2.0,
        wrap: around(),
      );
      await key(tester, LogicalKeyboardKey.tab);
      expect(owner(), 'segment Numbers');
      await key(tester, LogicalKeyboardKey.tab);
      expect(owner(), 'segment Date and time');
      await key(tester, LogicalKeyboardKey.tab);
      expect(owner(), 'below');
    });

    testWidgets('stacked: a key the control does not own still reaches an '
        'outer handler at the ends too', (tester) async {
      final seen = <TraversalDirection>[];
      await pumpControl(
        tester,
        labels: const [],
        segments: segments,
        width: 320,
        scale: 2.0,
        wrap: (control) => Actions(
          actions: {
            DirectionalFocusIntent: CallbackAction<DirectionalFocusIntent>(
              onInvoke: (i) {
                seen.add(i.direction);
                return null;
              },
            ),
          },
          child: control,
        ),
      );
      await key(tester, LogicalKeyboardKey.tab);
      await key(tester, LogicalKeyboardKey.arrowUp);
      expect(seen, [TraversalDirection.up], reason: 'Up at the first segment');
      await key(tester, LogicalKeyboardKey.arrowDown);
      expect(seen, [TraversalDirection.up], reason: "a move is the control's");
      await key(tester, LogicalKeyboardKey.arrowDown);
      expect(seen.last, TraversalDirection.down, reason: 'Down at the last');
      expect(seen.length, 2);
    });

    testWidgets('a row keeps stopping at its ends (Left and Right)', (
      tester,
    ) async {
      await pumpControl(tester, labels: _sentences, width: 320, wrap: around());
      expect(modeOf(tester), ZodiannSegmentedMode.wrapped);
      await key(tester, LogicalKeyboardKey.arrowDown);
      expect(owner(), 'segment ${_sentences.first}');
      await key(tester, LogicalKeyboardKey.arrowLeft);
      expect(owner(), 'segment ${_sentences.first}', reason: 'stops at start');
      await key(tester, LogicalKeyboardKey.arrowRight);
      await key(tester, LogicalKeyboardKey.arrowRight);
      expect(owner(), 'segment ${_sentences.last}', reason: 'stops at end');
    });

    testWidgets('a Hebrew stack: Down at the last segment leaves too', (
      tester,
    ) async {
      await pumpControl(
        tester,
        labels: const ['אבגדהוזחטיכלמנסעפצקרשת', 'תשרקצפעסנמלכיטחזוהדגבא'],
        width: 320,
        scale: 2.0,
        rtl: true,
        wrap: around(),
      );
      expect(modeOf(tester), ZodiannSegmentedMode.stacked);
      await key(tester, LogicalKeyboardKey.arrowDown);
      await key(tester, LogicalKeyboardKey.arrowDown);
      await key(tester, LogicalKeyboardKey.arrowDown);
      expect(owner(), 'below');
      await key(tester, LogicalKeyboardKey.arrowUp);
      await key(tester, LogicalKeyboardKey.arrowUp);
      await key(tester, LogicalKeyboardKey.arrowUp);
      expect(owner(), 'above');
    });
  });

  group('extreme parents', () {
    for (final width in [0.0, 20.0]) {
      for (final expand in [true, false]) {
        testWidgets(
          'a ${width.toInt()} dp parent, expand $expand, stacks without '
          'an exception',
          (tester) async {
            await pumpInApp(
              tester,
              SizedBox(
                width: width,
                child: ZodiannSegmentedControl<String>(
                  segments: _segs(const ['Numbers', 'Dates']),
                  value: 'Dates',
                  expand: expand,
                  onChanged: (_) {},
                ),
              ),
            );
            expect(tester.takeException(), isNull);
            expect(modeOf(tester), ZodiannSegmentedMode.stacked);
          },
        );
      }
    }
  });

  group('every mode', () {
    final modes = {
      ZodiannSegmentedMode.oneLine: (390.0, 1.0, _modes3),
      ZodiannSegmentedMode.wrapped: (
        320.0,
        1.0,
        ['Open the old door', 'Shut the window', 'Close it all now'],
      ),
      ZodiannSegmentedMode.stacked: (320.0, 2.0, _modes3),
    };
    for (final entry in modes.entries) {
      final (width, scale, labels) = entry.value;
      testWidgets('${entry.key.name}: tap selects, a planned one is inert', (
        tester,
      ) async {
        final calls = <String>[];
        final segments = [
          ZodiannSegment(value: labels[0], label: labels[0]),
          ZodiannSegment(value: labels[1], label: labels[1], planned: true),
          if (labels.length > 2)
            ZodiannSegment(value: labels[2], label: labels[2]),
        ];
        await pumpControl(
          tester,
          labels: const [],
          segments: segments,
          width: width,
          scale: scale,
          onChanged: calls.add,
        );
        expect(modeOf(tester), entry.key);
        await tester.tap(find.text(labels[1]));
        await tester.pump();
        expect(calls, isEmpty);
        final last = segments.last;
        await tester.tap(find.text(last.label));
        await tester.pump();
        expect(calls, [last.value]);
      });
    }
  });

  group(
    'keys reach the outer handler on the axis the control does not own',
    () {
      String? focused() => WidgetsBinding
          .instance
          .focusManager
          .primaryFocus
          ?.context
          ?.findAncestorWidgetOfExactType<ZodiannPressable>()
          ?.semanticLabel;
      Future<void> key(WidgetTester tester, LogicalKeyboardKey k) async {
        await tester.sendKeyEvent(k);
        await tester.pump();
      }

      Widget Function(Widget) probe(List<TraversalDirection> seen) =>
          (control) => Actions(
            actions: {
              DirectionalFocusIntent: CallbackAction<DirectionalFocusIntent>(
                onInvoke: (i) {
                  seen.add(i.direction);
                  return null;
                },
              ),
            },
            child: control,
          );

      testWidgets('a row hands Up and Down on, and moves on Left and Right', (
        tester,
      ) async {
        final seen = <TraversalDirection>[];
        await pumpControl(
          tester,
          labels: _sentences,
          width: 320,
          wrap: probe(seen),
        );
        expect(modeOf(tester), ZodiannSegmentedMode.wrapped);
        await key(tester, LogicalKeyboardKey.tab);
        await key(tester, LogicalKeyboardKey.arrowUp);
        await key(tester, LogicalKeyboardKey.arrowDown);
        expect(seen, [TraversalDirection.up, TraversalDirection.down]);
        await key(tester, LogicalKeyboardKey.arrowRight);
        expect(focused(), _sentences.last);
        expect(seen.length, 2, reason: 'Right was answered by the control');
      });

      testWidgets('a stack hands Left and Right on, and moves on Up and Down', (
        tester,
      ) async {
        final seen = <TraversalDirection>[];
        await pumpControl(
          tester,
          labels: _modes3,
          width: 320,
          scale: 2.0,
          wrap: probe(seen),
        );
        expect(modeOf(tester), ZodiannSegmentedMode.stacked);
        await key(tester, LogicalKeyboardKey.tab);
        await key(tester, LogicalKeyboardKey.arrowLeft);
        await key(tester, LogicalKeyboardKey.arrowRight);
        expect(seen, [TraversalDirection.left, TraversalDirection.right]);
        await key(tester, LogicalKeyboardKey.arrowDown);
        expect(focused(), 'Dates');
        expect(seen.length, 2, reason: 'Down was answered by the control');
      });

      testWidgets('a wrapped Hebrew row: Left is the next segment, on screen', (
        tester,
      ) async {
        const labels = [
          'פתחו את הדלת הישנה עכשיו',
          'סגרו את החלון הגדול גם כן',
        ];
        await pumpControl(tester, labels: labels, width: 320, rtl: true);
        expect(modeOf(tester), ZodiannSegmentedMode.wrapped);
        expect(
          tester.getCenter(find.text(labels[0])).dx,
          greaterThan(tester.getCenter(find.text(labels[1])).dx),
          reason: 'the first segment is on the right',
        );
        await key(tester, LogicalKeyboardKey.tab);
        expect(focused(), labels[0]);
        await key(tester, LogicalKeyboardKey.arrowLeft);
        expect(focused(), labels[1]);
        await key(tester, LogicalKeyboardKey.arrowRight);
        expect(focused(), labels[0]);
      });

      testWidgets('a Hebrew stack: Up and Down follow reading order', (
        tester,
      ) async {
        const labels = [
          'אבגדהוזחטיכלמנסעפצקרשת',
          'תאריכים',
          'תשרקצפעסנמלכיטחזוהדגבא',
        ];
        await pumpControl(
          tester,
          labels: labels,
          width: 320,
          scale: 2.0,
          rtl: true,
        );
        expect(modeOf(tester), ZodiannSegmentedMode.stacked);
        await key(tester, LogicalKeyboardKey.tab);
        expect(focused(), labels[0]);
        await key(tester, LogicalKeyboardKey.arrowDown);
        expect(focused(), labels[1]);
        await key(tester, LogicalKeyboardKey.arrowUp);
        expect(focused(), labels[0]);
      });
    },
  );

  group('live change', () {
    testWidgets('width only, then scale only: modes follow, every slot keeps '
        'its state, the ring still paints', (tester) async {
      Future<void> key(LogicalKeyboardKey k) async {
        await tester.sendKeyEvent(k);
        await tester.pump();
      }

      Map<String, State> states() => {
        for (final l in _modes3)
          l: tester.state(
            find
                .ancestor(
                  of: find.text(l),
                  matching: find.byType(ZodiannPressable),
                )
                .first,
          ),
      };

      await pumpControl(tester, labels: _modes3, value: 'Dates');
      await key(LogicalKeyboardKey.tab);
      final before = states();
      final node = FocusManager.instance.primaryFocus;
      // Width only: 390 -> 320 at scale 1.0 wraps.
      await pumpControl(tester, labels: _modes3, value: 'Dates', width: 320);
      final afterWidth = modeOf(tester);
      // Scale only: stacked at 320 / 2.0.
      await pumpControl(
        tester,
        labels: _modes3,
        value: 'Dates',
        width: 320,
        scale: 2.0,
      );
      expect(modeOf(tester), ZodiannSegmentedMode.stacked);
      expect(afterWidth, isNot(ZodiannSegmentedMode.stacked));
      // Back by scale only, then by width only.
      await pumpControl(tester, labels: _modes3, value: 'Dates', width: 320);
      await pumpControl(tester, labels: _modes3, value: 'Dates');
      expect(modeOf(tester), ZodiannSegmentedMode.oneLine);
      expect(FocusManager.instance.primaryFocus, same(node));
      final after = states();
      for (final l in _modes3) {
        expect(after[l], same(before[l]), reason: '"$l" was remounted');
      }
      // The ring is painted over the focused thumb after the round trip.
      await pumpControl(
        tester,
        labels: _modes3,
        value: 'Dates',
        width: 320,
        scale: 2.0,
      );
      expect(
        find.byWidgetPredicate((w) => w.runtimeType.toString() == '_RingLayer'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });
}
