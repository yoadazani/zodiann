import 'package:feature_wheel/feature_wheel.dart'
    show
        deviceZoneNameProvider,
        formatUtcOffset,
        wheelClockProvider,
        wheelTimeZoneProvider;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show BuildContext, Widget;
import 'package:shared_ui/shared_ui.dart';

import '../localization/language_choice.dart';
import '../localization/language_choice_provider.dart';
import 'date_order_store.dart';
import 'settings_panel.dart';
import 'settings_row.dart';
import 'settings_value.dart';

/// The Language and region panel of the Settings screen (ZOD-SET-002; MASTER
/// §9, `screens/04-*`): the language (System, עברית, English), the date order
/// used in English, the 24-hour time format and the device time zone.
///
/// Choosing a language re-renders the running app at once, with no restart, and
/// saves the choice (`languageChoiceProvider`, L-3). The date order is stored
/// only: Hebrew always shows day.month.year (L-12, the hint says so) and the
/// date-format rule (`DateFormatRule`, ZOD-L10-010) applies it everywhere. The time
/// format and the time zone are statements, not settings: times are 24-hour in
/// both languages (L-13), and cells are shown in the device's zone (NFR-A3).
class LanguageRegionPanel extends ConsumerWidget {
  /// The panel.
  const LanguageRegionPanel({super.key});

  // Left-to-right isolates around the Latin runs, so a zone name and an offset
  // keep their order inside Hebrew text (L-7).
  static String _ltr(String text) =>
      '${String.fromCharCode(0x2066)}$text${String.fromCharCode(0x2069)}';

  // A word joiner (U+2060) after each slash: the line may break before or after
  // the zone name, never inside "Asia/Jerusalem".
  static String _unbreakable(String name) =>
      name.replaceAll('/', '/${String.fromCharCode(0x2060)}');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ZodiannLocalizations.of(context);
    final choice = ref.watch(languageChoiceProvider);
    final order = ref.watch(dateOrderProvider);
    // The offset in force at the clock's "now", not at the wheel's chosen
    // moment: this row says what zone the device is in today. Read when the
    // panel builds, so it does not refresh at a daylight-saving boundary while
    // the screen stays open.
    final now = ref.watch(wheelClockProvider)().toUtc();
    final offset = _ltr(
      formatUtcOffset(ref.watch(wheelTimeZoneProvider).offsetMinutesAt(now)),
    );
    final name = ref.watch(deviceZoneNameProvider);
    final zoneText = name == null
        ? l.settingsTimeZoneValueNoName(offset)
        : l.settingsTimeZoneValue(_ltr(_unbreakable(name)), offset);
    return SettingsPanel(
      title: l.settingsPanelLanguageRegion,
      children: [
        SettingsRow(
          label: l.settingsLanguageLabel,
          placement: SettingsControlPlacement.endBelowOnPhone,
          control: ZodiannSegmentedControl<LanguageChoice>(
            semanticLabel: l.settingsLanguageLabel,
            value: choice,
            onChanged: ref.read(languageChoiceProvider.notifier).choose,
            segments: [
              ZodiannSegment(
                value: LanguageChoice.system,
                label: l.settingsLanguageSystem,
              ),
              ZodiannSegment(
                value: LanguageChoice.hebrew,
                label: l.settingsLanguageHebrew,
              ),
              ZodiannSegment(
                value: LanguageChoice.english,
                label: l.settingsLanguageEnglish,
              ),
            ],
          ),
        ),
        SettingsRow(
          label: l.settingsDateOrderLabel,
          hint: l.settingsDateOrderHint,
          placement: SettingsControlPlacement.endBelowOnPhone,
          control: ZodiannSegmentedControl<DateOrder>(
            semanticLabel: l.settingsDateOrderLabel,
            value: order,
            onChanged: ref.read(dateOrderProvider.notifier).set,
            segments: [
              ZodiannSegment(
                value: DateOrder.dayMonthYear,
                label: l.settingsDateOrderDmy,
              ),
              ZodiannSegment(
                value: DateOrder.monthDayYear,
                label: l.settingsDateOrderMdy,
              ),
            ],
          ),
        ),
        SettingsRow(
          label: l.settingsTimeFormatLabel,
          control: SettingsValue(l.settingsTimeFormatValue),
        ),
        SettingsRow(
          label: l.settingsTimeZoneLabel,
          hint: l.settingsTimeZoneHint,
          control: SettingsValue(zoneText),
        ),
      ],
    );
  }
}
