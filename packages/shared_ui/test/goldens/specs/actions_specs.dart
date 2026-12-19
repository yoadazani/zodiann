// ZOD-UI-015: golden specs of the action components: buttons, icon buttons
// and the play button.
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../support/golden_harness.dart';

typedef _Row = ({
  ZodiannButtonVariant variant,
  String Function(GoldenCopy) label,
  ZodiannIconData? icon,
});

final List<_Row> _rows = [
  (
    variant: ZodiannButtonVariant.primary,
    label: (c) => c.l10n.actionExportXlsx,
    icon: ZodiannIcons.download,
  ),
  (
    variant: ZodiannButtonVariant.secondary,
    label: (c) => c.l10n.actionSave,
    icon: ZodiannIcons.save,
  ),
  (
    variant: ZodiannButtonVariant.accentOutline,
    label: (c) => c.l10n.squareShowToday,
    icon: ZodiannIcons.calendar,
  ),
  (variant: ZodiannButtonVariant.quiet, label: (c) => c.cancel, icon: null),
  (
    variant: ZodiannButtonVariant.danger,
    label: (c) => c.delete,
    icon: ZodiannIcons.trash,
  ),
  (
    variant: ZodiannButtonVariant.dangerSolid,
    label: (c) => c.delete,
    icon: ZodiannIcons.trash,
  ),
];

ZodiannButton _button(
  _Row row,
  GoldenCopy copy, {
  bool enabled = true,
  ZodiannButtonSize size = ZodiannButtonSize.regular,
}) => ZodiannButton(
  label: row.label(copy),
  variant: row.variant,
  size: size,
  icon: row.icon == null ? null : ZodiannIcon(row.icon!),
  onPressed: enabled ? () {} : null,
);

final GoldenSpec buttonSpec = GoldenSpec(
  component: 'ZodiannButton',
  covers: const ['ZodiannButton'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(640, 400),
      build: (combo, copy) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final row in _rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Wrap(
                spacing: 12,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _button(row, copy),
                  _button(row, copy, enabled: false),
                  _button(row, copy, size: ZodiannButtonSize.small),
                ],
              ),
            ),
        ],
      ),
    ),
    GoldenCase(
      id: 'focus',
      size: const Size(640, 100),
      focusFirst: true,
      build: (combo, copy) => Wrap(
        spacing: 12,
        children: [
          _button(_rows[0], copy),
          _button(_rows[1], copy),
          _button(_rows[3], copy),
        ],
      ),
    ),
  ],
);

Widget _iconButtons(GoldenCopy copy, {bool enabled = true}) => Wrap(
  spacing: 12,
  runSpacing: 12,
  children: [
    for (final variant in ZodiannIconButtonVariant.values) ...[
      ZodiannIconButton(
        icon: const ZodiannIcon(ZodiannIcons.menu),
        semanticLabel: copy.l10n.openMenu,
        variant: variant,
        onPressed: enabled ? () {} : null,
      ),
      if (enabled)
        ZodiannIconButton(
          icon: const ZodiannIcon(ZodiannIcons.menu),
          semanticLabel: copy.l10n.openMenu,
          variant: variant,
          onPressed: null,
        ),
    ],
  ],
);

final GoldenSpec iconButtonSpec = GoldenSpec(
  component: 'ZodiannIconButton',
  covers: const ['ZodiannIconButton'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(240, 100),
      languageNeutral: true,
      build: (combo, copy) => _iconButtons(copy),
    ),
    GoldenCase(
      id: 'focus',
      size: const Size(240, 100),
      languageNeutral: true,
      focusFirst: true,
      build: (combo, copy) => _iconButtons(copy, enabled: false),
    ),
  ],
);

Widget _playButtons(GoldenCopy copy, {required bool enabled}) => Wrap(
  spacing: 12,
  children: [
    for (final playing in [false, true])
      ZodiannPlayButton(
        playing: playing,
        semanticLabel: playing
            ? copy.l10n.wheelTimePause
            : copy.l10n.wheelTimePlay,
        onPressed: enabled ? () {} : null,
      ),
    if (enabled)
      for (final playing in [false, true])
        ZodiannPlayButton(
          playing: playing,
          semanticLabel: playing
              ? copy.l10n.wheelTimePause
              : copy.l10n.wheelTimePlay,
          onPressed: null,
        ),
  ],
);

final GoldenSpec playButtonSpec = GoldenSpec(
  component: 'ZodiannPlayButton',
  covers: const ['ZodiannPlayButton'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(280, 100),
      languageNeutral: true,
      build: (combo, copy) => _playButtons(copy, enabled: true),
    ),
    GoldenCase(
      id: 'focus',
      size: const Size(280, 100),
      languageNeutral: true,
      focusFirst: true,
      build: (combo, copy) => _playButtons(copy, enabled: true),
    ),
  ],
);

/// The action components' specs.
final List<GoldenSpec> actionsSpecs = [
  buttonSpec,
  iconButtonSpec,
  playButtonSpec,
];
