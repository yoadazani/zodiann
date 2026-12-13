import 'package:flutter/widgets.dart';
import 'package:gann_core/gann_core.dart' show CompassDirection;
import 'package:material_ui/material_ui.dart' show Theme;
import 'package:shared_ui/shared_ui.dart';

/// The most the labels grow with the system's text size: beyond it they would
/// not fit the band.
const double _maxTextScale = 1.5;

/// The square with its compass directions in a band outside each edge
/// (ZOD-SQR-017, MASTER §8.2, Appendix C): 90° north on top, 270° south below,
/// 0° west and 180° east at the sides.
///
/// The edges are physical ones: the square never mirrors (SQ-21).
class SquareAxisFrame extends StatelessWidget {
  /// A frame around [child].
  const SquareAxisFrame({super.key, required this.child});

  /// What the labels surround.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const band = ZodiannSize.squareAxisBand;
    Widget label(CompassDirection direction, {int quarterTurns = 0}) =>
        _AxisLabel(
          key: ValueKey(direction),
          direction: direction,
          quarterTurns: quarterTurns,
        );
    // Left to right in Hebrew too: a label reads "90° צפ׳", degree first.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        children: [
          Padding(padding: const EdgeInsets.all(band), child: child),
          Positioned(
            left: band,
            top: 0,
            right: band,
            height: band,
            child: label(CompassDirection.north),
          ),
          Positioned(
            left: band,
            right: band,
            bottom: 0,
            height: band,
            child: label(CompassDirection.south),
          ),
          // West reads bottom to top and east top to bottom, as the kit.
          Positioned(
            left: 0,
            top: band,
            bottom: band,
            width: band,
            child: label(CompassDirection.west, quarterTurns: 3),
          ),
          Positioned(
            top: band,
            right: 0,
            bottom: band,
            width: band,
            child: label(CompassDirection.east, quarterTurns: 1),
          ),
        ],
      ),
    );
  }
}

/// One edge's degree and letter, centred in its band.
class _AxisLabel extends StatelessWidget {
  const _AxisLabel({
    super.key,
    required this.direction,
    required this.quarterTurns,
  });

  final CompassDirection direction;
  final int quarterTurns;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l = ZodiannLocalizations.of(context);
    final degree = _degree(direction);
    final text = MediaQuery.withClampedTextScaling(
      maxScaleFactor: _maxTextScale,
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: degree,
              style: TextStyle(
                color: theme.extension<SquareColors>()!.axis,
                fontWeight: FontWeight.w500,
              ),
            ),
            TextSpan(text: _spaced(_letter(l, direction))),
          ],
        ),
        style: theme.extension<ZodiannTextStyles>()!.micro.copyWith(
          color: theme.extension<ZodiannSurfaces>()!.text3,
        ),
        maxLines: 1,
        softWrap: false,
        // The full name: "north", not the abbreviation.
        semanticsLabel: _spoken(degree, l.directionName(direction)),
      ),
    );
    return Center(
      child: quarterTurns == 0
          ? text
          : RotatedBox(quarterTurns: quarterTurns, child: text),
    );
  }
}

String _degree(CompassDirection direction) =>
    '${direction.angleDegrees.toInt()}°';

String _spaced(String letter) => ' $letter';

String _spoken(String degree, String name) => '$degree $name';

/// Only the four axes are labelled; the diagonals have no label.
String _letter(ZodiannLocalizations l, CompassDirection direction) =>
    switch (direction) {
      CompassDirection.west => l.squareAxisWest,
      CompassDirection.north => l.squareAxisNorth,
      CompassDirection.east => l.squareAxisEast,
      CompassDirection.south => l.squareAxisSouth,
      CompassDirection.northWest ||
      CompassDirection.northEast ||
      CompassDirection.southEast ||
      CompassDirection.southWest => throw ArgumentError.value(direction),
    };
