// ZOD-UI-017: the badge of a ZodiannRadioList keeps its natural width and never
// squeezes its label. Beside the label while the label's longest word, the
// gap and the badge fit; otherwise below the label, start-aligned. The
// expected placement is worked out here from rendered facts (unbounded scratch
// layouts of the real strings), never by asking the widget.
import 'dart:ui' show SemanticsRole;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart'
    show JSONMessageCodec, LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';
import 'package:shared_ui/src/widgets/zodiann_pressable.dart';

import '../support/button_harness.dart';
import '../support/load_bundled_fonts.dart';

const _en = [
  ZodiannRadioOption(
    value: 'files',
    label: 'Swiss Ephemeris, data files',
    badge: 'Recommended',
  ),
  ZodiannRadioOption(
    value: 'moshier',
    label: 'Swiss Ephemeris, built-in (Moshier)',
  ),
  ZodiannRadioOption(
    value: 'engine',
    label: 'astronomy-engine',
    badge: 'Backup',
  ),
];

const _he = [
  ZodiannRadioOption(
    value: 'files',
    label: 'Swiss Ephemeris, קובצי נתונים',
    badge: 'מומלץ',
  ),
  ZodiannRadioOption(
    value: 'moshier',
    label: 'Swiss Ephemeris, מובנה (Moshier)',
  ),
  ZodiannRadioOption(
    value: 'engine',
    label: 'astronomy-engine',
    badge: 'גיבוי',
  ),
];

// The room right of the dot: dot 18 and its 12 dp gap; the gap before a badge.
const _dotAndGap = 18.0 + 12.0;
const _badgeGap = 12.0;
const _belowGap = 4.0;

// List widths: a 320 dp phone's Settings panel (320 - 2 x 16 gutter - 2 x 16
// panel padding), then 320 and 390 as list widths.
const _widths = [256.0, 320.0, 390.0];
const _scales = [1.0, 1.5, 2.0];

class _Host extends StatefulWidget {
  const _Host({
    required this.options,
    this.initial,
    this.autofocus = false,
    this.reject = false,
    this.spy,
  });

  final List<ZodiannRadioOption<String>> options;
  final String? initial;
  final bool autofocus;

  /// A parent that never accepts a change (focus moves, selection stays).
  final bool reject;
  final ValueChanged<String>? spy;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late String? value = widget.initial;

  @override
  Widget build(BuildContext context) => ZodiannRadioList<String>(
    options: widget.options,
    value: value,
    autofocus: widget.autofocus,
    semanticLabel: 'Ephemeris source',
    onChanged: (v) {
      widget.spy?.call(v);
      if (!widget.reject) setState(() => value = v);
    },
  );

  String? get selected => value;
}

Future<void> _pump(
  WidgetTester tester, {
  required List<ZodiannRadioOption<String>> options,
  required double width,
  double scale = 1.0,
  bool hebrew = false,
  String? initial = 'files',
  bool autofocus = false,
  bool bold = false,
  bool reject = false,
  ValueChanged<String>? spy,
  Widget Function(Widget child)? wrap,
}) async {
  final host = _Host(
    options: options,
    initial: initial,
    autofocus: autofocus,
    reject: reject,
    spy: spy,
  );
  await pumpInApp(
    tester,
    Builder(
      builder: (context) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale), boldText: bold),
        child: SizedBox(width: width, child: wrap == null ? host : wrap(host)),
      ),
    ),
    hebrew: hebrew,
  );
  await tester.pump();
}

String? _selected(WidgetTester tester) =>
    tester.state<_HostState>(find.byType(_Host)).selected;

/// `Text` merges bold into its style under the system "Bold text" setting.
TextStyle _withBold(BuildContext context, TextStyle style) =>
    MediaQuery.boldTextOf(context)
    ? style.merge(const TextStyle(fontWeight: FontWeight.bold))
    : style;

/// One unbounded scratch layout of [text] as the row renders it.
({double width, double word, double height}) _measure(
  BuildContext context,
  String text, {
  required bool badge,
  required double scale,
}) {
  final theme = Theme.of(context);
  final styles = theme.extension<ZodiannTextStyles>()!;
  final s = theme.extension<ZodiannSurfaces>()!;
  final base = DefaultTextStyle.of(context).style;
  final style = _withBold(
    context,
    badge
        ? base.merge(styles.body.copyWith(fontSize: 12, color: s.text3))
        : base.merge(styles.body.copyWith(color: s.text)),
  );
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: Directionality.of(context),
    textScaler: TextScaler.linear(scale),
    locale: Localizations.maybeLocaleOf(context),
  )..layout();
  final result = (
    width: painter.width,
    word: painter.minIntrinsicWidth,
    height: painter.height,
  );
  painter.dispose();
  return result;
}

/// Lays [text] out at [room] the way the row renders it and asserts that every
/// line break falls after a space or a hyphen, never inside a word (the
/// defect of the owner's phone: "Swi / ss / Eph / em / eris"). The engine's
/// own `minIntrinsicWidth` does not report a hyphen as a break, which is why
/// the rule in the widget is conservative for hyphenated labels.
void _expectBreaksOnlyAtWords(
  BuildContext context,
  String text,
  double room,
  double scale,
  String why,
) {
  final theme = Theme.of(context);
  final styles = theme.extension<ZodiannTextStyles>()!;
  final s = theme.extension<ZodiannSurfaces>()!;
  final style = _withBold(
    context,
    DefaultTextStyle.of(context).style
        .merge(styles.body.copyWith(color: s.text)),
  );
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: Directionality.of(context),
    textScaler: TextScaler.linear(scale),
    locale: Localizations.maybeLocaleOf(context),
  )..layout(maxWidth: room);
  final lines = painter.computeLineMetrics().length;
  var start = 0;
  for (var i = 0; i < lines - 1; i++) {
    final end = painter.getLineBoundary(TextPosition(offset: start)).end;
    final last = text[end - 1];
    expect(
      last == ' ' || last == '-',
      isTrue,
      reason:
          '$why: "$text" breaks inside a word, after "${text.substring(0, end)}"',
    );
    start = end;
  }
  painter.dispose();
}

BuildContext _listContext(WidgetTester tester) =>
    tester.element(find.byType(ZodiannRadioList<String>));

/// Whether [o]'s badge belongs beside its label in a list [width] wide.
bool _oracleBeside(
  WidgetTester tester,
  ZodiannRadioOption<String> o,
  double width,
  double scale,
) {
  final context = _listContext(tester);
  final word = _measure(context, o.label, badge: false, scale: scale).word;
  final badge = _measure(context, o.badge!, badge: true, scale: scale).width;
  return word + _badgeGap + badge <= width - _dotAndGap + 0.01;
}

bool _isBelow(WidgetTester tester, ZodiannRadioOption<String> o) {
  final label = tester.getRect(find.text(o.label));
  final badge = tester.getRect(find.text(o.badge!));
  return badge.top >= label.bottom - 0.01;
}

Iterable<ZodiannRadioOption<String>> _badged(
  List<ZodiannRadioOption<String>> options,
) => options.where((o) => o.badge != null);

/// Every label keeps its words whole, every badge is whole and inside the
/// list, the two never overlap, and every row is at least 44 high.
void _expectEveryRowWhole(
  WidgetTester tester,
  List<ZodiannRadioOption<String>> options,
  double scale, {
  String? reason,
}) {
  expect(tester.takeException(), isNull, reason: reason);
  final context = _listContext(tester);
  final list = tester.getRect(find.byType(ZodiannRadioList<String>));
  for (final o in options) {
    final why = '$reason ${o.label}';
    final label = tester.renderObject<RenderParagraph>(find.text(o.label));
    _expectBreaksOnlyAtWords(context, o.label, label.size.width, scale, why);
    final badge = o.badge;
    if (badge != null) {
      final b = tester.renderObject<RenderParagraph>(find.text(badge));
      final m = _measure(context, badge, badge: true, scale: scale);
      expect(
        b.size.width,
        greaterThanOrEqualTo(m.width - 0.5),
        reason: '$why: the badge is cut',
      );
      expect(
        b.size.height,
        closeTo(m.height, 0.5),
        reason: '$why: the badge is on more than one line',
      );
      final br = tester.getRect(find.text(badge));
      final lr = tester.getRect(find.text(o.label));
      expect(
        br.left >= list.left - 0.01 &&
            br.right <= list.right + 0.01 &&
            br.top >= list.top - 0.01 &&
            br.bottom <= list.bottom + 0.01,
        isTrue,
        reason: '$why: the badge leaves the list',
      );
      expect(br.overlaps(lr), isFalse, reason: '$why: label and badge overlap');
    }
  }
  for (var i = 0; i < options.length; i++) {
    final row = tester.getRect(find.byType(ZodiannPressable).at(i));
    expect(
      row.height,
      greaterThanOrEqualTo(44 - 0.01),
      reason: '$reason row $i',
    );
  }
}

void main() {
  setUpAll(loadBundledFonts);

  group('placement', () {
    for (final hebrew in [false, true]) {
      final options = hebrew ? _he : _en;
      final lang = hebrew ? 'HE' : 'EN';

      testWidgets('$lang: beside at 390 dp and text scale 1.0, as before', (
        tester,
      ) async {
        await _pump(tester, options: options, width: 390, hebrew: hebrew);
        for (final o in _badged(options)) {
          expect(_isBelow(tester, o), isFalse, reason: o.label);
          final l = tester.getRect(find.text(o.label));
          final b = tester.getRect(find.text(o.badge!));
          // On the end edge: right of the label in English, left in Hebrew.
          expect(
            hebrew ? b.right <= l.left + 0.01 : b.left >= l.right - 0.01,
            isTrue,
            reason: o.label,
          );
        }
        _expectEveryRowWhole(tester, options, 1.0);
      });

      testWidgets('$lang: every row is whole at every width and scale, and '
          'sits where the rule says', (tester) async {
        for (final width in _widths) {
          for (final scale in _scales) {
            await _pump(
              tester,
              options: options,
              width: width,
              scale: scale,
              hebrew: hebrew,
            );
            final why = '$lang width $width scale $scale';
            for (final o in _badged(options)) {
              expect(
                _isBelow(tester, o),
                !_oracleBeside(tester, o, width, scale),
                reason: '$why ${o.label}',
              );
            }
            _expectEveryRowWhole(tester, options, scale, reason: why);
          }
        }
      });

      testWidgets('$lang: less room never moves a badge back beside', (
        tester,
      ) async {
        final below = <String, bool>{};
        // Widths wide to narrow at each scale; scales small to large at each
        // width. Once below, a row stays below.
        for (final scale in _scales) {
          for (final width in [390.0, 320.0, 288.0, 256.0, 200.0]) {
            await _pump(
              tester,
              options: options,
              width: width,
              scale: scale,
              hebrew: hebrew,
            );
            for (final o in _badged(options)) {
              final key = '$scale ${o.label}';
              final now = _isBelow(tester, o);
              if (below[key] ?? false) {
                expect(now, isTrue, reason: '$key at $width');
              }
              below[key] = now;
            }
          }
        }
        below.clear();
        for (final width in [390.0, 256.0, 200.0]) {
          for (final scale in _scales) {
            await _pump(
              tester,
              options: options,
              width: width,
              scale: scale,
              hebrew: hebrew,
            );
            for (final o in _badged(options)) {
              final key = '$width ${o.label}';
              final now = _isBelow(tester, o);
              if (below[key] ?? false) {
                expect(now, isTrue, reason: '$key at scale $scale');
              }
              below[key] = now;
            }
          }
        }
      });

      testWidgets('$lang: the flip is exactly where the rule puts it', (
        tester,
      ) async {
        final o = options[2];
        await _pump(
          tester,
          options: options,
          width: 390,
          scale: 2,
          hebrew: hebrew,
        );
        final context = _listContext(tester);
        final word = _measure(context, o.label, badge: false, scale: 2).word;
        final badge = _measure(context, o.badge!, badge: true, scale: 2).width;
        final flip = _dotAndGap + word + _badgeGap + badge;
        // A hair under the flip: the room is smaller than the word, the gap
        // and the badge together, so the badge goes below. At the flip it fits
        // exactly, and the label must still break only at words.
        final belowWidth = flip - 0.005;
        await _pump(
          tester,
          options: options,
          width: belowWidth,
          scale: 2,
          hebrew: hebrew,
        );
        expect(_isBelow(tester, o), isTrue, reason: 'width $belowWidth');
        await _pump(
          tester,
          options: options,
          width: flip,
          scale: 2,
          hebrew: hebrew,
        );
        expect(_isBelow(tester, o), isFalse, reason: 'width $flip');
        _expectEveryRowWhole(tester, options, 2, reason: 'at the flip');
      });

      testWidgets('$lang: bold text is measured with the bold glyphs', (
        tester,
      ) async {
        final o = options[0];
        Future<double> flipWidth({required bool bold}) async {
          await _pump(
            tester,
            options: options,
            width: 390,
            scale: 1.5,
            hebrew: hebrew,
            bold: bold,
          );
          final context = _listContext(tester);
          final word = _measure(
            context,
            o.label,
            badge: false,
            scale: 1.5,
          ).word;
          final badge = _measure(
            context,
            o.badge!,
            badge: true,
            scale: 1.5,
          ).width;
          return _dotAndGap + word + _badgeGap + badge;
        }

        final regular = await flipWidth(bold: false);
        final flip = await flipWidth(bold: true);
        expect(flip, greaterThan(regular + 1), reason: 'bold is wider');
        await _pump(
          tester,
          options: options,
          width: flip - 0.005,
          scale: 1.5,
          hebrew: hebrew,
          bold: true,
        );
        expect(_isBelow(tester, o), isTrue);
        await _pump(
          tester,
          options: options,
          width: flip,
          scale: 1.5,
          hebrew: hebrew,
          bold: true,
        );
        expect(_isBelow(tester, o), isFalse);
        _expectEveryRowWhole(tester, options, 1.5, reason: 'bold');
      });

      testWidgets('$lang: below, the badge is under the label, start-aligned, '
          '4 dp apart, the dot centred', (tester) async {
        await _pump(
          tester,
          options: options,
          width: 200,
          scale: 2,
          hebrew: hebrew,
        );
        final o = options[0];
        expect(_isBelow(tester, o), isTrue);
        final label = tester.getRect(find.text(o.label));
        final badge = tester.getRect(find.text(o.badge!));
        if (hebrew) {
          expect(badge.right, closeTo(label.right, 0.01));
        } else {
          expect(badge.left, closeTo(label.left, 0.01));
        }
        expect(badge.top - label.bottom, closeTo(_belowGap, 0.01));
        final row = tester.getRect(find.byType(ZodiannPressable).first);
        expect(
          row.height,
          closeTo(8 + label.height + _belowGap + badge.height + 8, 0.01),
        );
        final dot = tester.getRect(
          find.byKey(const ValueKey('zodiann-radio-dot-0')),
        );
        expect(dot.center.dy, closeTo(row.center.dy, 0.5));
      });
    }

    testWidgets('mixed rows: one badge beside, one below, dots aligned, a row '
        'without a badge unchanged', (tester) async {
      const options = [
        ZodiannRadioOption(value: 'a', label: 'Files', badge: 'Backup'),
        ZodiannRadioOption(
          value: 'b',
          label: 'Swiss Ephemeris, data files',
          badge: 'Recommended',
        ),
        ZodiannRadioOption(value: 'c', label: 'Moshier'),
      ];
      await _pump(tester, options: options, width: 180, initial: 'a');
      expect(_isBelow(tester, options[0]), isFalse);
      expect(_isBelow(tester, options[1]), isTrue);
      _expectEveryRowWhole(tester, options, 1.0);
      final dots = [
        for (var i = 0; i < 3; i++)
          tester.getRect(find.byKey(ValueKey('zodiann-radio-dot-$i'))).left,
      ];
      expect(dots.toSet().length, 1);
      // The row without a badge is a single 44 dp row, as before.
      expect(tester.getRect(find.byType(ZodiannPressable).at(2)).height, 44);
    });

    testWidgets('a word wider than the row throws nothing and keeps rows at '
        'least 44', (tester) async {
      for (final badge in [
        'Backup',
        'Recommendedxxxxxxxxxxxxxxxxxxxxxxxxxxxx',
      ]) {
        final options = [
          ZodiannRadioOption(
            value: 'a',
            label: 'Abcdefghijklmnopqrstuvwxyz0123456789',
            badge: badge,
          ),
        ];
        await _pump(tester, options: options, width: 120, initial: 'a');
        expect(tester.takeException(), isNull, reason: badge);
        expect(
          tester.getRect(find.byType(ZodiannPressable)).height,
          greaterThanOrEqualTo(44),
        );
      }
    });

    testWidgets(
      'works under Align, Center, ListView and SingleChildScrollView',
      (tester) async {
        final wraps = <String, Widget Function(Widget)>{
          'Align': (c) => Align(alignment: Alignment.topLeft, child: c),
          'Center': (c) => Center(child: c),
          'ListView': (c) => ListView(children: [c]),
          'SingleChildScrollView': (c) => SingleChildScrollView(child: c),
        };
        for (final entry in wraps.entries) {
          await _pump(
            tester,
            options: _en,
            width: 256,
            scale: 2,
            wrap: entry.value,
          );
          _expectEveryRowWhole(tester, _en, 2, reason: entry.key);
          expect(_isBelow(tester, _en[0]), isTrue, reason: entry.key);
        }
      },
    );
  });

  group('behaviour with every badge below', () {
    testWidgets('semantics are the same beside and below', (tester) async {
      final handle = tester.ensureSemantics();
      for (final (width, scale) in [(390.0, 1.0), (256.0, 2.0)]) {
        await _pump(tester, options: _en, width: width, scale: scale);
        // The second case is the below form, the first the beside form.
        expect(_isBelow(tester, _en[0]), width == 256, reason: 'placement');
        for (var i = 0; i < 3; i++) {
          expect(
            tester.getSemantics(find.byType(ZodiannPressable).at(i)),
            isSemantics(
              label: _en[i].label,
              hint: _en[i].badge,
              isButton: true,
              hasCheckedState: true,
              isChecked: i == 0,
              isInMutuallyExclusiveGroup: true,
              hasEnabledState: true,
              isEnabled: true,
              hasTapAction: true,
              hasFocusAction: true,
              isFocusable: true,
            ),
            reason: 'row $i at $width / $scale',
          );
        }
        expect(
          tester
              .getSemantics(find.byType(ZodiannRadioList<String>))
              .getSemanticsData()
              .role,
          SemanticsRole.radioGroup,
        );
      }
      handle.dispose();
    });

    testWidgets('tap and arrow keys select, wrap, and mirror in Hebrew', (
      tester,
    ) async {
      for (final hebrew in [false, true]) {
        await tester.pumpWidget(const SizedBox()); // a fresh list and focus
        final options = hebrew ? _he : _en;
        await _pump(
          tester,
          options: options,
          width: 200,
          scale: 2,
          hebrew: hebrew,
          autofocus: true,
        );
        await tester.pump();
        // The precondition: every badge is below, so this is the new form.
        for (final o in _badged(options)) {
          expect(_isBelow(tester, o), isTrue, reason: o.label);
        }
        expect(_selected(tester), 'files');
        final next = hebrew
            ? LogicalKeyboardKey.arrowLeft
            : LogicalKeyboardKey.arrowRight;
        final previous = hebrew
            ? LogicalKeyboardKey.arrowRight
            : LogicalKeyboardKey.arrowLeft;
        await tester.sendKeyEvent(next);
        await tester.pump();
        expect(_selected(tester), 'moshier');
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        expect(_selected(tester), 'engine');
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        expect(_selected(tester), 'files', reason: 'wraps at the end');
        await tester.sendKeyEvent(previous);
        await tester.pump();
        expect(_selected(tester), 'engine', reason: 'wraps at the start');
        // A tap on the badge text selects its row.
        await tester.tap(find.text(options[0].badge!));
        await tester.pump();
        expect(_selected(tester), 'files');
      }
    });

    testWidgets('a width or scale change re-chooses per row; selection, focus '
        'and dot state survive', (tester) async {
      await _pump(tester, options: _en, width: 390, autofocus: true);
      await tester.pump();
      expect(_isBelow(tester, _en[0]), isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(_selected(tester), 'moshier');
      final focus = FocusManager.instance.primaryFocus;
      final dot = tester.state(
        find.byKey(const ValueKey('zodiann-radio-dot-1')),
      );

      await _pump(
        tester,
        options: _en,
        width: 256,
        scale: 2,
        initial: 'moshier',
        autofocus: true,
      );
      expect(_isBelow(tester, _en[0]), isTrue);
      expect(_isBelow(tester, _en[2]), isTrue);
      expect(_selected(tester), 'moshier');
      expect(FocusManager.instance.primaryFocus, same(focus));
      expect(
        tester.state(find.byKey(const ValueKey('zodiann-radio-dot-1'))),
        same(dot),
      );

      await _pump(tester, options: _en, width: 390, initial: 'moshier');
      expect(_isBelow(tester, _en[0]), isFalse);
      expect(_selected(tester), 'moshier');
      expect(FocusManager.instance.primaryFocus, same(focus));
    });

    testWidgets('Enter and Space activate the focused row with every badge '
        'below', (tester) async {
      final calls = <String>[];
      // The parent rejects changes, so an arrow key moves focus only and the
      // focused row is not the selected one.
      await _pump(
        tester,
        options: _en,
        width: 200,
        scale: 2,
        autofocus: true,
        reject: true,
        spy: calls.add,
      );
      await tester.pump();
      for (final o in _badged(_en)) {
        expect(_isBelow(tester, o), isTrue, reason: o.label);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(calls, ['moshier'], reason: 'the arrow asks for the next row');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(calls, ['moshier', 'moshier', 'moshier']);
    });

    // The listener only marks the rows dirty: a system fonts change cannot be
    // simulated to change glyph widths here, so this pins the wiring (added
    // while mounted, removed on unmount), not the re-chosen placement.
    testWidgets('a system fonts change rebuilds the rows, and unmounting '
        'removes the listener', (tester) async {
      Future<void> fontsChanged() async {
        await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
          'flutter/system',
          const JSONMessageCodec().encodeMessage({'type': 'fontsChange'}),
          (_) {},
        );
      }

      await _pump(tester, options: _en, width: 256, scale: 2);
      final element = tester.element(find.byType(ZodiannRadioList<String>));
      expect(element.dirty, isFalse);
      await fontsChanged();
      expect(element.dirty, isTrue);
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      await fontsChanged();
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });
}
