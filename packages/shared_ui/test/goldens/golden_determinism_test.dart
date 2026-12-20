// ZOD-UI-015, Review Focus 1: a golden must not depend on timing. Each case
// below is a known source of flaky frames (the text caret, an animation in
// flight, a route's barrier); it is rendered twice and the PNG bytes must be
// identical. The specs are throwaway: they are not in `allGoldenSpecs`.
import 'package:flutter/scheduler.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../support/golden_harness.dart';
import '../support/load_bundled_fonts.dart';

/// Runs [action] in the first frame, with a context under the Navigator.
class _AfterFirstFrame extends StatefulWidget {
  const _AfterFirstFrame({required this.action, required this.child});

  final void Function(BuildContext context) action;
  final Widget child;

  @override
  State<_AfterFirstFrame> createState() => _AfterFirstFrameState();
}

class _AfterFirstFrameState extends State<_AfterFirstFrame> {
  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.action(context);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Starts `false` and flips to `true` after the first frame, so the control
/// is captured with its animation in flight.
class _Flip extends StatefulWidget {
  const _Flip({required this.builder});

  final Widget Function(bool value) builder;

  @override
  State<_Flip> createState() => _FlipState();
}

class _FlipState extends State<_Flip> {
  bool _value = false;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _value = true);
    });
  }

  @override
  Widget build(BuildContext context) => widget.builder(_value);
}

GoldenSpec _spec(
  String component,
  String covers,
  GoldenBuilder build, {
  bool focusFirst = false,
}) => GoldenSpec(
  component: component,
  covers: [covers],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(400, 300),
      focusFirst: focusFirst,
      build: build,
    ),
  ],
);

final _specs = <GoldenSpec>[
  _spec(
    'FocusedTextField',
    'ZodiannTextField',
    (combo, copy) => ZodiannTextField(
      label: copy.pick('Name', 'שם'),
      hintText: copy.pick('Search', 'חיפוש'),
    ),
    focusFirst: true,
  ),
  _spec(
    'AnimatedSwitch',
    'ZodiannSwitch',
    (combo, copy) => _Flip(
      builder: (value) => ZodiannSwitch(
        value: value,
        onChanged: (_) {},
        semanticLabel: copy.pick('Reduce motion', 'הפחתת תנועה'),
      ),
    ),
  ),
  _spec(
    'AnimatedSegmentedControl',
    'ZodiannSegmentedControl',
    (combo, copy) => _Flip(
      builder: (second) => ZodiannSegmentedControl<int>(
        segments: [
          ZodiannSegment(value: 0, label: copy.pick('One', 'אחד')),
          ZodiannSegment(value: 1, label: copy.pick('Two', 'שניים')),
        ],
        value: second ? 1 : 0,
        onChanged: (_) {},
      ),
    ),
  ),
  _spec(
    'DialogRoute',
    'ZodiannDialog',
    (combo, copy) => _AfterFirstFrame(
      action: (context) => showZodiannDialog<void>(
        context,
        builder: (_) => ZodiannDialog(
          title: copy.pick('Delete this square?', 'למחוק את הריבוע?'),
          actions: [
            ZodiannButton(
              label: copy.pick('Cancel', 'ביטול'),
              onPressed: () {},
              variant: ZodiannButtonVariant.quiet,
            ),
          ],
        ),
      ),
      child: const SizedBox.shrink(),
    ),
  ),
  _spec(
    'DrawerRoute',
    'ZodiannDrawer',
    (combo, copy) => _AfterFirstFrame(
      action: (context) => showZodiannDrawer(
        context,
        builder: (_) => ZodiannDrawer(
          wordmark: 'Zodiann',
          groups: [
            ZodiannDrawerGroup(
              label: copy.pick('Tools', 'כלים'),
              items: [
                ZodiannDrawerItem(
                  icon: ZodiannIcons.info,
                  name: copy.pick('Wheel', 'גלגל'),
                  description: copy.pick('Positions', 'מיקומים'),
                  selected: true,
                  onTap: () {},
                ),
              ],
            ),
          ],
          closeLabel: copy.pick('Close menu', 'סגירת תפריט'),
          onClose: () {},
          versionLabel: copy.pick('Version 1', 'גרסה 1'),
          offlineLabel: copy.pick('Works offline', 'עובד ללא חיבור'),
        ),
      ),
      child: const SizedBox.shrink(),
    ),
  ),
];

void main() {
  setUpAll(loadBundledFonts);

  for (final spec in _specs) {
    for (final combo in [GoldenCombo.darkHe, GoldenCombo.lightEn]) {
      testWidgets(
        '${spec.component} renders identically twice (${combo.name})',
        (tester) async {
          final c = spec.cases.first;
          final first = await renderGoldenBytes(tester, spec, c, combo);
          final second = await renderGoldenBytes(tester, spec, c, combo);
          expect(second, orderedEquals(first));
          // Not trivially identical because both are blank.
          final blank = GoldenSpec(
            component: "Blank",
            covers: const [],
            cases: [
              GoldenCase(
                id: "states",
                size: c.size,
                build: (_, _) => const SizedBox.shrink(),
              ),
            ],
          );
          final empty = await renderGoldenBytes(
            tester,
            blank,
            blank.cases.first,
            combo,
          );
          expect(
            first,
            isNot(orderedEquals(empty)),
            reason: "the case drew something",
          );
        },
      );
    }
  }
}
