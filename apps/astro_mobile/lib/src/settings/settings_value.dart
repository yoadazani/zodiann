import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

/// A Settings row's read-only value, the end side of a `SettingsRow` that
/// shows a fact and not a control (kit `.ro`): small text in `text-2`, aligned
/// to the end, wrapping when the row is narrow. Not focusable and not
/// tappable.
class SettingsValue extends StatelessWidget {
  /// A value showing [text].
  const SettingsValue(this.text, {super.key});

  /// The localized text.
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    return Text(
      text,
      textAlign: TextAlign.end,
      style: styles.small.copyWith(color: s.text2),
    );
  }
}
