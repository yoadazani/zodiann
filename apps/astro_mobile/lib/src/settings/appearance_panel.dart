import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../theme/theme_mode_provider.dart';
import 'settings_panel.dart';
import 'settings_row.dart';
import 'settings_value.dart';

/// The Appearance panel of the Settings screen (ZOD-SET-003; MASTER §9,
/// `screens/04-*`): the theme (System, Dark, Light) and a read-only
/// reduced-motion row.
///
/// Choosing a theme re-themes the running app at once and saves the choice
/// (`themeModeProvider`). The reduced-motion row is a statement, not a
/// setting: the app does not override the device's accessibility preference
/// (NFR-X6).
class AppearancePanel extends ConsumerWidget {
  /// The panel.
  const AppearancePanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = ZodiannLocalizations.of(context);
    final mode = ref.watch(themeModeProvider);
    return SettingsPanel(
      title: l.settingsPanelAppearance,
      children: [
        SettingsRow(
          label: l.settingsThemeLabel,
          placement: SettingsControlPlacement.endBelowOnPhone,
          control: ZodiannSegmentedControl<ThemeMode>(
            semanticLabel: l.settingsThemeLabel,
            value: mode,
            onChanged: ref.read(themeModeProvider.notifier).set,
            segments: [
              ZodiannSegment(
                value: ThemeMode.system,
                label: l.settingsThemeSystem,
                icon: ZodiannIcons.globe,
              ),
              ZodiannSegment(
                value: ThemeMode.dark,
                label: l.settingsThemeDark,
                icon: ZodiannIcons.moon,
              ),
              ZodiannSegment(
                value: ThemeMode.light,
                label: l.settingsThemeLight,
                icon: ZodiannIcons.sun,
              ),
            ],
          ),
        ),
        SettingsRow(
          label: l.settingsReducedMotionLabel,
          hint: l.settingsReducedMotionHint,
          control: SettingsValue(l.settingsReducedMotionValue),
        ),
      ],
    );
  }
}
