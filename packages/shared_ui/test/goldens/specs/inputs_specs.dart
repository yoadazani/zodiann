// ZOD-UI-015: golden specs of the input components.
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../support/golden_harness.dart';

/// Owns the controller a filled field needs, and disposes it.
class _Owned extends StatefulWidget {
  const _Owned({required this.text, required this.builder});

  final String text;
  final Widget Function(TextEditingController controller) builder;

  @override
  State<_Owned> createState() => _OwnedState();
}

class _OwnedState extends State<_Owned> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.text,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(_controller);
}

const _date = '2026-12-19';

Widget _field(
  GoldenCopy copy, {
  String text = '',
  String? error,
  bool enabled = true,
  String? hint,
}) => SizedBox(
  width: 300,
  child: _Owned(
    text: text,
    builder: (controller) => ZodiannTextField(
      label: copy.l10n.squareAnchorLabel,
      controller: controller,
      hintText: hint,
      errorText: error,
      enabled: enabled,
      ltr: true,
    ),
  ),
);

final GoldenSpec textFieldSpec = GoldenSpec(
  component: 'ZodiannTextField',
  covers: const ['ZodiannTextField'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(360, 440),
      build: (combo, copy) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _field(copy, hint: _date),
          const SizedBox(height: 12),
          _field(copy, text: _date),
          const SizedBox(height: 12),
          _field(
            copy,
            text: '2026-13-40',
            error: copy.l10n.squareAnchorErrorDate(_date),
          ),
          const SizedBox(height: 12),
          _field(copy, text: _date, enabled: false),
        ],
      ),
    ),
    GoldenCase(
      id: 'focus',
      size: const Size(360, 140),
      focusFirst: true,
      build: (combo, copy) => _field(copy, hint: _date),
    ),
  ],
);

List<ZodiannSelectOption<String>> _stepOptions(GoldenCopy copy) => [
  ZodiannSelectOption(value: 'hour', label: copy.l10n.wheelTimeStepHour),
  ZodiannSelectOption(value: 'day', label: copy.l10n.wheelTimeStepDay),
  ZodiannSelectOption(value: 'week', label: copy.l10n.wheelTimeStepWeek),
];

Widget _select(GoldenCopy copy, String value, {bool enabled = true}) =>
    SizedBox(
      width: 240,
      child: ZodiannSelectField<String>(
        label: copy.l10n.wheelTimeStep,
        options: _stepOptions(copy),
        value: value,
        onChanged: enabled ? (_) {} : null,
      ),
    );

final GoldenSpec selectFieldSpec = GoldenSpec(
  component: 'ZodiannSelectField',
  covers: const ['ZodiannSelectField'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(320, 260),
      build: (combo, copy) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _select(copy, 'hour'),
          const SizedBox(height: 12),
          _select(copy, 'week'),
          const SizedBox(height: 12),
          _select(copy, 'day', enabled: false),
        ],
      ),
    ),
    GoldenCase(
      id: 'focus',
      size: const Size(320, 120),
      focusFirst: true,
      build: (combo, copy) => _select(copy, 'day'),
    ),
  ],
);

Widget _segmented(GoldenCopy copy, String value, {bool enabled = true}) =>
    ZodiannSegmentedControl<String>(
      segments: [
        ZodiannSegment(value: 'hour', label: copy.l10n.wheelTimeStepHour),
        ZodiannSegment(value: 'day', label: copy.l10n.wheelTimeStepDay),
        ZodiannSegment(value: 'week', label: copy.l10n.wheelTimeStepWeek),
      ],
      value: value,
      onChanged: enabled ? (_) {} : null,
      semanticLabel: copy.l10n.wheelTimeStep,
    );

// ZOD-UI-016: the control at a narrow width and a large text scale. The cells
// wrap the control in a MediaQuery, since GoldenCase has only a size.
Widget _adaptive(double scale, List<Widget> children) => Builder(
  builder: (context) => MediaQuery(
    data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: children,
    ),
  ),
);

Widget _stepControl(GoldenCopy copy) => ZodiannSegmentedControl<String>(
  segments: [
    ZodiannSegment(value: 'hour', label: copy.l10n.wheelTimeStepHour),
    ZodiannSegment(value: 'day', label: copy.l10n.wheelTimeStepDay),
    ZodiannSegment(value: 'week', label: copy.l10n.wheelTimeStepWeek),
    ZodiannSegment(value: 'd30', label: copy.l10n.wheelTimeStepThirtyDays),
  ],
  value: 'day',
  onChanged: (_) {},
  tightSegments: true,
);

Widget _sizeControl(GoldenCopy copy) => ZodiannSegmentedControl<String>(
  segments: [
    for (final side in const [9, 13, 17, 21])
      ZodiannSegment(value: '$side', label: '$side×$side'),
    ZodiannSegment(value: 'custom', label: copy.l10n.squareSizeCustom),
  ],
  value: '13',
  onChanged: (_) {},
  tightSegments: true,
);

Widget _modeControl(GoldenCopy copy) => ZodiannSegmentedControl<String>(
  segments: [
    ZodiannSegment(value: 'numbers', label: copy.l10n.squareModeNumbers),
    ZodiannSegment(value: 'dates', label: copy.l10n.squareModeDates),
    ZodiannSegment(value: 'datetime', label: copy.l10n.squareModeDateTime),
  ],
  value: 'dates',
  onChanged: (_) {},
);

final GoldenSpec segmentedControlSpec = GoldenSpec(
  component: 'ZodiannSegmentedControl',
  covers: const ['ZodiannSegmentedControl'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(360, 260),
      build: (combo, copy) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _segmented(copy, 'hour'),
          const SizedBox(height: 12),
          _segmented(copy, 'day'),
          const SizedBox(height: 12),
          _segmented(copy, 'week'),
          const SizedBox(height: 12),
          _segmented(copy, 'day', enabled: false),
        ],
      ),
    ),
    GoldenCase(
      id: 'focus',
      size: const Size(360, 100),
      focusFirst: true,
      build: (combo, copy) => _segmented(copy, 'day'),
    ),
    // 320 dp at text scale 1.5: the labels wrap at their spaces.
    GoldenCase(
      id: 'wrapped',
      size: const Size(320, 270),
      build: (combo, copy) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: _adaptive(1.5, [_stepControl(copy), _modeControl(copy)]),
      ),
    ),
    // 320 dp at text scale 2.0: a word does not fit, so the segments stack.
    GoldenCase(
      id: 'stacked',
      size: const Size(320, 760),
      build: (combo, copy) => Padding(
        padding: const EdgeInsets.all(8),
        child: _adaptive(2.0, [_sizeControl(copy), _modeControl(copy)]),
      ),
    ),
  ],
);

Widget _switches(GoldenCopy copy) => Wrap(
  spacing: 16,
  runSpacing: 16,
  children: [
    for (final value in [true, false]) ...[
      ZodiannSwitch(
        value: value,
        onChanged: (_) {},
        semanticLabel: copy.l10n.actionSave,
      ),
      ZodiannSwitch(
        value: value,
        onChanged: null,
        semanticLabel: copy.l10n.actionSave,
      ),
    ],
  ],
);

final GoldenSpec switchSpec = GoldenSpec(
  component: 'ZodiannSwitch',
  covers: const ['ZodiannSwitch'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(240, 100),
      languageNeutral: true,
      build: (combo, copy) => _switches(copy),
    ),
    GoldenCase(
      id: 'focus',
      size: const Size(240, 100),
      languageNeutral: true,
      focusFirst: true,
      build: (combo, copy) => _switches(copy),
    ),
  ],
);

Widget _stepper(GoldenCopy copy, double value) => ZodiannOrbStepper(
  value: value,
  min: 0,
  max: 10,
  step: 1,
  onChanged: (_) {},
  valueLabel: '±${value.round()}°',
  decrementLabel: copy.pick('Decrease', 'הקטנה'),
  incrementLabel: copy.pick('Increase', 'הגדלה'),
  semanticLabel: copy.l10n.aspectConjunction,
);

Widget _steppers(GoldenCopy copy) => Column(
  mainAxisSize: MainAxisSize.min,
  children: [
    _stepper(copy, 8),
    const SizedBox(height: 12),
    _stepper(copy, 0),
    const SizedBox(height: 12),
    _stepper(copy, 10),
  ],
);

final GoldenSpec orbStepperSpec = GoldenSpec(
  component: 'ZodiannOrbStepper',
  covers: const ['ZodiannOrbStepper'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(240, 200),
      languageNeutral: true,
      build: (combo, copy) => _steppers(copy),
    ),
    GoldenCase(
      id: 'focus',
      size: const Size(240, 200),
      languageNeutral: true,
      focusFirst: true,
      build: (combo, copy) => _steppers(copy),
    ),
  ],
);

Widget _radios(GoldenCopy copy, String value, {bool enabled = true}) =>
    SizedBox(
      width: 320,
      child: ZodiannRadioList<String>(
        options: [
          ZodiannRadioOption(
            value: 'a',
            label: copy.l10n.aspectConjunction,
            badge: copy.l10n.motionMean,
          ),
          ZodiannRadioOption(value: 'b', label: copy.l10n.aspectSextile),
          ZodiannRadioOption(value: 'c', label: copy.l10n.aspectSquare),
        ],
        value: value,
        onChanged: enabled ? (_) {} : null,
        semanticLabel: copy.l10n.screenSettingsTitle,
      ),
    );

final GoldenSpec radioListSpec = GoldenSpec(
  component: 'ZodiannRadioList',
  covers: const ['ZodiannRadioList'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(360, 340),
      build: (combo, copy) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _radios(copy, 'a'),
          const SizedBox(height: 16),
          _radios(copy, 'b', enabled: false),
        ],
      ),
    ),
    GoldenCase(
      id: 'focus',
      size: const Size(360, 180),
      focusFirst: true,
      build: (combo, copy) => _radios(copy, 'b'),
    ),
    // ZOD-UI-017: the Settings panel's list on a 320 dp phone (256 wide) at
    // text scale 2.0. The badges drop below their labels, start-aligned; in
    // Hebrew the short "Recommended" still fits beside its label.
    GoldenCase(
      id: 'badge_below',
      size: const Size(272, 420),
      build: (combo, copy) => Padding(
        padding: const EdgeInsets.all(8),
        child: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: SizedBox(
              width: 256,
              child: ZodiannRadioList<String>(
                options: [
                  ZodiannRadioOption(
                    value: 'files',
                    label: copy.pick(
                      'Swiss Ephemeris, data files',
                      'Swiss Ephemeris, קובצי נתונים',
                    ),
                    badge: copy.pick('Recommended', 'מומלץ'),
                  ),
                  ZodiannRadioOption(
                    value: 'moshier',
                    label: copy.pick(
                      'Swiss Ephemeris, built-in (Moshier)',
                      'Swiss Ephemeris, מובנה (Moshier)',
                    ),
                  ),
                  ZodiannRadioOption(
                    value: 'engine',
                    label: 'astronomy-engine',
                    badge: copy.pick('Backup', 'גיבוי'),
                  ),
                ],
                value: 'files',
                onChanged: (_) {},
                semanticLabel: copy.l10n.screenSettingsTitle,
              ),
            ),
          ),
        ),
      ),
    ),
  ],
);

/// The input components' specs.
final List<GoldenSpec> inputsSpecs = [
  textFieldSpec,
  selectFieldSpec,
  segmentedControlSpec,
  switchSpec,
  orbStepperSpec,
  radioListSpec,
];
