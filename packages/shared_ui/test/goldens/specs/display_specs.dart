// ZOD-UI-015: golden specs of the display components.
import 'package:astro_core/astro_core.dart' show Body;
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../../support/golden_harness.dart';

final GoldenSpec bannerSpec = GoldenSpec(
  component: 'ZodiannBanner',
  covers: const ['ZodiannBanner'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(360, 280),
      build: (combo, copy) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 320,
            child: ZodiannBanner(
              variant: ZodiannBannerVariant.neutral,
              icon: ZodiannIcons.info,
              message: copy.l10n.deltaTForecastBanner,
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: 320,
            child: ZodiannBanner(
              variant: ZodiannBannerVariant.danger,
              icon: ZodiannIcons.alert,
              message: copy.l10n.storageUnavailableBanner,
            ),
          ),
        ],
      ),
    ),
  ],
);

final GoldenSpec tagSpec = GoldenSpec(
  component: 'ZodiannTag',
  covers: const ['ZodiannTag'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(360, 160),
      build: (combo, copy) {
        final labels = [
          copy.l10n.aspectConjunction,
          copy.l10n.aspectSextile,
          copy.l10n.aspectSquare,
          copy.l10n.aspectTrine,
          copy.l10n.aspectOpposition,
          copy.l10n.bodySun,
          copy.l10n.bodyMoon,
          copy.l10n.bodyMercury,
        ];
        return SizedBox(
          width: 320,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final variant in ZodiannTagVariant.values)
                ZodiannTag(
                  variant: variant,
                  label: labels[variant.index % labels.length],
                ),
            ],
          ),
        );
      },
    ),
  ],
);

final GoldenSpec bodyChipSpec = GoldenSpec(
  component: 'ZodiannBodyChip',
  covers: const ['ZodiannBodyChip'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(400, 140),
      build: (combo, copy) {
        final names = {
          Body.sun: copy.l10n.bodySun,
          Body.moon: copy.l10n.bodyMoon,
          Body.mercury: copy.l10n.bodyMercury,
          Body.venus: copy.l10n.bodyVenus,
          Body.mars: copy.l10n.bodyMars,
          Body.jupiter: copy.l10n.bodyJupiter,
        };
        return SizedBox(
          width: 360,
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, MapEntry(key: body, value: name))
                  in names.entries.indexed)
                ZodiannBodyChip(
                  body: body,
                  label: name,
                  selected: i == 0 || i == 1 || i == 4 || i == 5,
                  onChanged: i == 5 ? null : (_) {},
                ),
            ],
          ),
        );
      },
    ),
  ],
);

final GoldenSpec panelSpec = GoldenSpec(
  component: 'ZodiannPanel',
  covers: const ['ZodiannPanel', 'ZodiannPanelHead'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(400, 200),
      build: (combo, copy) => SizedBox(
        width: 360,
        child: ZodiannPanel(
          head: ZodiannPanelHead(
            title: copy.l10n.wheelTimeTitle,
            meta: copy.l10n.wheelPositionsCount(10),
            end: ZodiannButton(
              label: copy.l10n.wheelTimeNow,
              size: ZodiannButtonSize.small,
              variant: ZodiannButtonVariant.quiet,
              onPressed: () {},
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Text(copy.l10n.underPointer),
          ),
        ),
      ),
    ),
  ],
);

final GoldenSpec tableSpec = GoldenSpec(
  component: 'ZodiannTable',
  covers: const ['ZodiannTable', 'ZodiannTableHeader', 'ZodiannTableRow'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(480, 420),
      build: (combo, copy) {
        final columns = [
          ZodiannTableColumn(label: copy.l10n.tableColumnBody, flex: 2),
          ZodiannTableColumn(label: copy.l10n.tableColumnSign, flex: 2),
          ZodiannTableColumn(
            label: copy.l10n.tableColumnPosition,
            alignment: ZodiannTableAlign.end,
            flex: 2,
          ),
          ZodiannTableColumn(label: copy.l10n.tableColumnMotion, flex: 2),
        ];
        List<ZodiannTableRow> rows() => [
          ZodiannTableRow(
            cells: [
              Text(copy.l10n.bodySun),
              Text(copy.l10n.signSagittarius),
              const Text('27°56′'),
              Text(copy.l10n.motionDirect),
            ],
          ),
          ZodiannTableRow(
            selected: true,
            cells: [
              Text(copy.l10n.bodyMercury),
              Text(copy.l10n.signCapricorn),
              const Text('4°12′'),
              Text(copy.l10n.motionRetrograde),
            ],
          ),
          ZodiannTableRow(
            isLast: true,
            cells: [
              Text(copy.l10n.bodyMoon),
              Text(copy.l10n.signPisces),
              const Text('19°03′'),
              Text(copy.l10n.motionDirect),
            ],
          ),
        ];
        return SizedBox(
          width: 440,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ZodiannTable(columns: columns, rows: rows()),
              const SizedBox(height: 16),
              ZodiannTable(
                columns: columns,
                rows: rows(),
                density: ZodiannTableDensity.compact,
              ),
            ],
          ),
        );
      },
    ),
    GoldenCase(
      id: 'top-aligned',
      size: const Size(480, 300),
      build: (combo, copy) {
        final l = copy.l10n;
        final columns = [
          ZodiannTableColumn(label: l.aboutSourcesColSource, flex: 7),
          ZodiannTableColumn(label: l.aboutSourcesColRole, flex: 6),
          ZodiannTableColumn(label: l.aboutSourcesColAccuracy, flex: 5),
        ];
        Text muted(BuildContext context, String t) => Text(
          t,
          style: TextStyle(
            color: Theme.of(context).extension<ZodiannSurfaces>()!.text2,
          ),
        );
        return SizedBox(
          width: 440,
          child: Builder(
            builder: (context) => ZodiannTable(
              columns: columns,
              cellAlign: ZodiannTableCellAlign.top,
              rows: [
                ZodiannTableRow(
                  cells: [
                    Text(l.aboutSourceSwissName),
                    muted(context, l.aboutSourceSwissRole),
                    muted(context, l.aboutSourceSwissAccuracy),
                  ],
                ),
                ZodiannTableRow(
                  cells: [
                    Text(l.aboutSourceMoshierName),
                    muted(context, l.aboutSourceMoshierRole),
                    muted(context, l.aboutSourceMoshierAccuracy),
                  ],
                ),
                ZodiannTableRow(
                  cells: [
                    Text(l.aboutSourceEngineName),
                    muted(context, l.aboutSourceEngineRole),
                    muted(context, l.aboutSourceEngineAccuracy),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  ],
);

final GoldenSpec logoSpec = GoldenSpec(
  component: 'ZodiannLogo',
  covers: const ['ZodiannLogo'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(200, 120),
      languageNeutral: true,
      build: (combo, copy) =>
          ZodiannLogo(size: 64, semanticLabel: copy.l10n.appTitle),
    ),
  ],
);

const _icons = <ZodiannIconData>[
  ZodiannIcons.alert,
  ZodiannIcons.anchor,
  ZodiannIcons.book,
  ZodiannIcons.calendar,
  ZodiannIcons.check,
  ZodiannIcons.chevD,
  ZodiannIcons.chevL,
  ZodiannIcons.chevR,
  ZodiannIcons.clock,
  ZodiannIcons.copy,
  ZodiannIcons.datewheel,
  ZodiannIcons.download,
  ZodiannIcons.file,
  ZodiannIcons.folder,
  ZodiannIcons.globe,
  ZodiannIcons.grid,
  ZodiannIcons.info,
  ZodiannIcons.menu,
  ZodiannIcons.moon,
  ZodiannIcons.more,
  ZodiannIcons.pause,
  ZodiannIcons.pencil,
  ZodiannIcons.play,
  ZodiannIcons.rotate,
  ZodiannIcons.save,
  ZodiannIcons.shield,
  ZodiannIcons.sliders,
  ZodiannIcons.sun,
  ZodiannIcons.target,
  ZodiannIcons.trash,
  ZodiannIcons.upload,
  ZodiannIcons.wheel,
  ZodiannIcons.x,
];

final GoldenSpec iconSpec = GoldenSpec(
  component: 'ZodiannIcon',
  covers: const ['ZodiannIcon', 'ZodiannDirectionalIcon'],
  cases: [
    GoldenCase(
      id: 'states',
      size: const Size(400, 240),
      build: (combo, copy) => SizedBox(
        width: 360,
        child: Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final icon in _icons) ZodiannIcon(icon, size: 24),
            iconBack(size: 24),
            iconFwd(size: 24),
          ],
        ),
      ),
    ),
  ],
);

/// The display components' specs, in the order they were added.
final List<GoldenSpec> displaySpecs = [
  bannerSpec,
  tagSpec,
  bodyChipSpec,
  panelSpec,
  tableSpec,
  logoSpec,
  iconSpec,
];
