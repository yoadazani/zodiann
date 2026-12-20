import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'settings_panel.dart';

/// The Settings screen (ZOD-SET-001; MASTER §9, `screens/04-*`): five hairline
/// panels, in two columns from desktop width and one below it.
///
/// Start column: Language and region, Appearance, Square defaults, Your data.
/// End column: Wheel and computation. One column keeps the same order. The
/// panels' rows arrive with ZOD-SET-002 to 006; until then each shows its head
/// only. The screen draws no title: the top bar does (`screenSettingsTitle`).
class SettingsScreen extends StatelessWidget {
  /// The screen.
  const SettingsScreen({super.key});

  // The kit's `.content { max-width: 1180px }` for this page (D2): narrower
  // than the 1440 the wheel and the square use, so a private constant.
  static const double _maxWidth = 1180;

  @override
  Widget build(BuildContext context) {
    final l = ZodiannLocalizations.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final padding = MediaQuery.paddingOf(context);
    final layout = ZodiannLayout.of(context);
    final breakpoint = ZodiannBreakpoint.forWidth(width);
    final phone = breakpoint == ZodiannBreakpoint.phone;

    final language = SettingsPanel(
      title: l.settingsPanelLanguageRegion,
      children: const [],
    );
    final appearance = SettingsPanel(
      title: l.settingsPanelAppearance,
      children: const [],
    );
    final squareDefaults = SettingsPanel(
      title: l.settingsPanelSquareDefaults,
      children: const [],
    );
    final yourData = SettingsPanel(
      title: l.settingsPanelYourData,
      children: const [],
    );
    final wheel = SettingsPanel(
      title: l.settingsPanelWheelComputation,
      children: const [],
    );

    Widget stack(List<Widget> panels) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < panels.length; i++) ...[
          if (i > 0) SizedBox(height: layout.panelGap),
          panels[i],
        ],
      ],
    );

    final Widget body;
    if (breakpoint == ZodiannBreakpoint.desktop) {
      body = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: stack([language, appearance, squareDefaults, yourData]),
          ),
          SizedBox(width: layout.panelGap),
          Expanded(child: stack([wheel])),
        ],
      );
    } else {
      body = stack([language, appearance, squareDefaults, yourData, wheel]);
    }

    // The system's side and bottom insets are kept clear outside the content
    // box; the top inset is the top bar's height, kept inside it so the page
    // starts below the bar (as the square screen does).
    return SizedBox.expand(
      child: SingleChildScrollView(
        child: Padding(
          key: const ValueKey('settings-page'),
          padding: EdgeInsets.fromLTRB(
            padding.left,
            0,
            padding.right,
            padding.bottom,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxWidth),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  layout.gutter,
                  padding.top + (phone ? ZodiannSpace.s3 : ZodiannSpace.s6),
                  layout.gutter,
                  ZodiannSpace.s6,
                ),
                child: body,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
