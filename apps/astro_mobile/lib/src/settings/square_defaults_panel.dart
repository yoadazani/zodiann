import 'package:feature_square/feature_square.dart'
    show maxSquareStepHours, minSquareStepHours, squareSizePresets;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:gann_core/gann_core.dart' show SquareMode;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'settings_panel.dart';
import 'settings_row.dart';
import 'square_defaults_store.dart';

/// The Square defaults panel of the Settings screen (ZOD-SET-004; MASTER §9,
/// `screens/04-*`): the mode, the size and the step in date and time mode that
/// a newly created Square screen state starts with.
///
/// Each change is saved at once (`squareDefaultsSettingProvider`). It never
/// alters a Square state that already exists: the defaults are read when a
/// state is created (SQ-1, SQ-4).
class SquareDefaultsPanel extends ConsumerWidget {
  /// The panel.
  const SquareDefaultsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ZodiannLocalizations.of(context);
    final defaults = ref.watch(squareDefaultsSettingProvider);
    final controller = ref.read(squareDefaultsSettingProvider.notifier);
    return SettingsPanel(
      title: l.settingsPanelSquareDefaults,
      children: [
        SettingsRow(
          label: l.settingsSquareModeLabel,
          placement: SettingsControlPlacement.endBelowOnPhone,
          control: ZodiannSegmentedControl<SquareMode>(
            semanticLabel: l.settingsSquareModeLabel,
            value: defaults.mode,
            onChanged: controller.setMode,
            segments: [
              ZodiannSegment(
                value: SquareMode.numbers,
                label: l.settingsSquareModeNumbers,
              ),
              ZodiannSegment(
                value: SquareMode.dates,
                label: l.settingsSquareModeDates,
              ),
              ZodiannSegment(
                value: SquareMode.datetime,
                label: l.settingsSquareModeDateTime,
              ),
            ],
          ),
        ),
        SettingsRow(
          label: l.settingsSquareSizeLabel,
          placement: SettingsControlPlacement.endBelowOnPhone,
          control: ZodiannSegmentedControl<int>(
            semanticLabel: l.settingsSquareSizeLabel,
            value: defaults.size,
            onChanged: controller.setSize,
            segments: [
              for (final side in squareSizePresets)
                ZodiannSegment(value: side, label: '$side×$side'),
            ],
          ),
        ),
        SettingsRow(
          label: l.settingsSquareStepLabel,
          placement: SettingsControlPlacement.endBelowOnPhone,
          // Below the label the row gives its control the full width; the
          // stepper keeps its own width at the end (its plus button follows
          // the edge of the space it is given, not of its box).
          control: Align(
            alignment: AlignmentDirectional.centerEnd,
            widthFactor: 1,
            heightFactor: 1,
            child: ZodiannOrbStepper(
              semanticLabel: l.settingsSquareStepLabel,
              value: defaults.stepHours.toDouble(),
              min: minSquareStepHours.toDouble(),
              max: maxSquareStepHours.toDouble(),
              valueLabel: l.settingsSquareStepValue(defaults.stepHours),
              valueLabelFor: (v) => l.settingsSquareStepValue(v.round()),
              // "4 שעות" is a phrase: it takes the language's direction.
              valueTextDirection: Directionality.of(context),
              decrementLabel: l.settingsSquareStepDecrease,
              incrementLabel: l.settingsSquareStepIncrease,
              onChanged: (v) => controller.setStepHours(v.round()),
            ),
          ),
        ),
      ],
    );
  }
}
