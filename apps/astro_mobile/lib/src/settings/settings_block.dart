import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import 'settings_row.dart';

/// A full-width block inside a Settings panel: a title (and an optional hint)
/// above [child], for the controls too long to sit in a row (Visible bodies,
/// Aspect orbs, Ephemeris source; kit `.set-row.stack`).
///
/// Padded like a [SettingsRow]; the gap under the title is 12 at every width.
/// The child gets the block's content width and is responsible for keeping its
/// own touch targets at least 44 × 44 and 8 apart.
class SettingsBlock extends StatelessWidget {
  /// A block titled [title] around [child].
  const SettingsBlock({
    super.key,
    required this.title,
    this.hint,
    required this.child,
  });

  /// The title (500).
  final String title;

  /// A quieter line under the title.
  final String? hint;

  /// The block's content.
  final Widget child;

  /// The gap between the title and the content.
  static const double titleGap = ZodiannSpace.s3;

  @override
  Widget build(BuildContext context) {
    final layout = ZodiannLayout.of(context);
    final phone = layout == ZodiannLayout.phone;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: layout.panelPadding,
        vertical: phone ? ZodiannSpace.s3 : ZodiannSpace.s4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SettingsLabel(label: title, hint: hint),
          const SizedBox(height: titleGap),
          child,
        ],
      ),
    );
  }
}
