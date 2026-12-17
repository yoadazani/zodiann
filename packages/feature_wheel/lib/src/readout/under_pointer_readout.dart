import 'package:astro_core/astro_core.dart' show Body, ZodiacPosition;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

import '../canvas/sign_element.dart';
import '../state/wheel_state.dart';
import 'bodies_near_pointer.dart';
import 'pointer_chip.dart';
import 'text_width_memo.dart';

/// What is under the fixed pointer (ZOD-WHL-009, WH-7, MASTER §7.3): the
/// position in display type, the sign, and one chip per body within
/// [pointerOrbDegrees].
///
/// The position is the screen state's pointer longitude, so it follows the
/// wheel as it turns. The sizes follow the screen's breakpoint, not this
/// widget's width. A reading too wide for one line moves the sign below the
/// degree. It is not a live region: it changes on every frame of a drag.
class UnderPointerReadout extends ConsumerWidget {
  /// A readout over the bodies at [longitudes].
  const UnderPointerReadout({super.key, required this.longitudes});

  /// The ecliptic longitude of each body to consider, in degrees. A body that
  /// is not here gets no chip.
  final Map<Body, double> longitudes;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pointer = ref.watch(
      wheelStateProvider.select((state) => state.pointerLongitude),
    );
    final theme = Theme.of(context);
    final surfaces = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    final strings = ZodiannLocalizations.of(context);
    final heading = styles.label.copyWith(
      fontWeight: FontWeight.w400,
      color: surfaces.text2,
    );
    final near = bodiesNearPointer(longitudes, pointer);

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(strings.underPointer, style: heading),
        const SizedBox(height: ZodiannSpace.s1),
        _Reading(position: ZodiacPosition.fromLongitude(pointer)),
        const SizedBox(height: ZodiannSpace.s4),
        Text(strings.withinPointerOrb, style: heading),
        const SizedBox(height: ZodiannSpace.s2),
        if (near.isEmpty)
          // Holds one chip's height, so nothing below moves as bodies come
          // and go.
          const Visibility(
            visible: false,
            maintainSize: true,
            maintainAnimation: true,
            maintainState: true,
            child: PointerChip(body: Body.sun, longitude: 0),
          )
        else
          Wrap(
            spacing: ZodiannSpace.s2,
            runSpacing: ZodiannSpace.s2,
            children: [
              for (final body in near)
                PointerChip(
                  key: ValueKey(body),
                  body: body,
                  longitude: longitudes[body]!,
                ),
            ],
          ),
      ],
    );
  }
}

/// The degree, sign glyph and sign name: on one line when they fit, otherwise
/// the sign under the degree.
class _Reading extends StatefulWidget {
  const _Reading({required this.position});

  final ZodiacPosition position;

  @override
  State<_Reading> createState() => _ReadingState();
}

class _ReadingState extends State<_Reading> {
  // One per text: a drag changes the degree on every frame, the sign rarely.
  final _degreeWidth = TextWidthMemo();
  final _glyphWidth = TextWidthMemo();
  final _nameWidth = TextWidthMemo();

  @override
  Widget build(BuildContext context) {
    final position = widget.position;
    final theme = Theme.of(context);
    final surfaces = theme.extension<ZodiannSurfaces>()!;
    final styles = theme.extension<ZodiannTextStyles>()!;
    final breakpoint = ZodiannBreakpoint.forWidth(
      MediaQuery.sizeOf(context).width,
    );
    final phone = breakpoint == ZodiannBreakpoint.phone;

    final display = styles.displayReadout;
    final degreeStyle = switch (breakpoint) {
      ZodiannBreakpoint.desktop => display,
      ZodiannBreakpoint.tablet => display.copyWith(
        fontSize: ZodiannSize.readoutTablet,
        // The role's tracking is in em: keep the ratio at the smaller size.
        letterSpacing:
            display.letterSpacing! /
            display.fontSize! *
            ZodiannSize.readoutTablet,
      ),
      ZodiannBreakpoint.phone => styles.displayReadoutPhone,
    };
    final nameSize = phone
        ? ZodiannSize.readoutSignNamePhone
        : ZodiannSize.readoutSignName;
    final nameStyle = styles.body.copyWith(
      fontSize: nameSize,
      letterSpacing: -0.01 * nameSize,
      height: 1,
      color: surfaces.text2,
    );
    final glyphStyle = styles.glyph.copyWith(
      fontSize: ZodiannSize.readoutGlyph,
      color: elementColor(
        theme.extension<ZodiacColors>()!,
        elementOf(position.sign),
      ),
    );

    final degreeText = position.degreeMinute;
    final glyphText = ZodiannGlyphs.signs[position.sign.index];
    final nameText = ZodiannLocalizations.of(context).signName(position.sign);

    final degree = Text(
      degreeText,
      key: const ValueKey('readout-degree'),
      textDirection: TextDirection.ltr,
      style: degreeStyle,
    );
    final glyph = ExcludeSemantics(
      child: Text(
        glyphText,
        key: const ValueKey('readout-glyph'),
        style: glyphStyle,
      ),
    );
    final name = Text(
      nameText,
      key: const ValueKey('readout-sign'),
      style: nameStyle,
    );

    Widget line(List<Widget> children) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        spacing: ZodiannSpace.s3,
        children: children,
      ),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final width =
            _widthOf(
              context,
              _degreeWidth,
              degreeText,
              degreeStyle,
              TextDirection.ltr,
            ) +
            _widthOf(context, _glyphWidth, glyphText, glyphStyle) +
            _widthOf(context, _nameWidth, nameText, nameStyle) +
            2 * ZodiannSpace.s3;
        if (width <= constraints.maxWidth) return line([degree, glyph, name]);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            line([degree]),
            const SizedBox(height: ZodiannSpace.s1),
            line([glyph, name]),
          ],
        );
      },
    );
  }

  /// The width a [Text] of [value] in [style] takes on one line, with the
  /// accessibility settings `Text` itself applies.
  static double _widthOf(
    BuildContext context,
    TextWidthMemo memo,
    String value,
    TextStyle style, [
    TextDirection? direction,
  ]) {
    var effective = DefaultTextStyle.of(context).style.merge(style);
    if (MediaQuery.boldTextOf(context)) {
      effective = effective.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    effective = effective.merge(
      TextStyle(
        letterSpacing: MediaQuery.maybeLetterSpacingOverrideOf(context),
        wordSpacing: MediaQuery.maybeWordSpacingOverrideOf(context),
      ),
    );
    final textDirection = direction ?? Directionality.of(context);
    final textScaler = MediaQuery.textScalerOf(context);
    final locale = Localizations.maybeLocaleOf(context);
    return memo.of((value, effective, textDirection, textScaler, locale), () {
      final painter = TextPainter(
        text: TextSpan(text: value, style: effective),
        textDirection: textDirection,
        textScaler: textScaler,
        locale: locale,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    });
  }
}
