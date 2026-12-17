// ZOD-NFR-009 (NFR-X5): the audit of every text/background token pair the app
// actually uses, in both themes. Text must reach WCAG AA 4.5:1 (all app text
// is under 18 px); non-text marks and glyph graphics must reach 3:1
// (WCAG 1.4.11). Disabled controls are exempt (WCAG 1.4.3).
//
// The manifest comes from a grep of `packages/*/lib` for the colour reads
// (`text`, `text2`, `text3`, `danger`, `accentStrong`, `onAccent`,
// `onDangerSolid`, the square `-ink`, `axis`, `diag`, `center`, `today`, and
// `bodies.`, `zodiac.`, `aspects.`), each row naming the widget that draws it.
// Not used for text, so not asserted at 4.5: `ok` (no widget reads it).
// This file supersedes ZOD-UI-001's `contrast_test.dart`.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_ui/shared_ui.dart';

double _lum(Color c) => c.computeLuminance();

/// WCAG ratio of two opaque colours.
double _ratio(Color a, Color b) {
  final (hi, lo) = _lum(a) > _lum(b) ? (_lum(a), _lum(b)) : (_lum(b), _lum(a));
  return (hi + 0.05) / (lo + 0.05);
}

/// [fg] over [backdrop], composited when translucent, then measured against
/// [bg] (itself composited over [backdrop]).
double _contrast(Color fg, Color bg, [Color? backdrop]) {
  final base = backdrop ?? const Color(0xFF000000);
  final solidBg = Color.alphaBlend(bg, base);
  return _ratio(Color.alphaBlend(fg, solidBg), solidBg);
}

/// The brightness filter of `zodiann_pressable.dart` (×factor, clamped).
Color _bright(Color c, double f) => Color.from(
  alpha: 1,
  red: math.min(1, c.r * f),
  green: math.min(1, c.g * f),
  blue: math.min(1, c.b * f),
);

class _Row {
  const _Row(this.fg, this.bg, this.min, this.usedBy, [this.backdrop]);
  final Color fg;
  final Color bg;
  final double min;
  final String usedBy;
  final Color? backdrop;
}

List<_Row> _manifest(ZodiannTokens t) {
  final s = t.surfaces;
  final q = t.square;
  final rows = <_Row>[];
  for (final bg in [s.bg, s.bgRaised, s.surface]) {
    for (final fg in [s.text, s.text2, s.text3]) {
      rows.add(_Row(fg, bg, 4.5, 'body, labels, hints, table headers'));
    }
  }
  // Rows and controls on surface-2 / surface-3 carry text and text-2 only.
  for (final bg in [s.surface2, s.surface3]) {
    for (final fg in [s.text, s.text2]) {
      rows.add(
        _Row(fg, bg, 4.5, 'secondary button, hover row, selected segment'),
      );
    }
  }
  // Selected drawer item, selected table row, selected chip and tag: accent-soft
  // over the surface.
  for (final fg in [s.text, s.text2, s.accentStrong]) {
    rows.add(
      _Row(fg, s.accentSoft, 4.5, 'selected item on accent-soft', s.surface),
    );
  }
  rows.addAll([
    _Row(s.onAccent, s.accent, 4.5, 'primary button, play button'),
    _Row(s.accentStrong, s.surface3, 4.5, 'selected segment label'),
    _Row(s.danger, s.bg, 4.5, 'wheel out-of-range label'),
    _Row(s.danger, s.bgRaised, 4.5, 'input error text'),
    _Row(s.danger, s.surface, 4.5, 'input error text in a panel'),
    _Row(s.text, s.dangerSoft, 4.5, 'danger banner body', s.surface),
    _Row(q.axisInk, q.axisFill, 4.5, 'axis highlight text'),
    _Row(q.diagInk, q.diagFill, 4.5, 'diagonal highlight text'),
    _Row(q.eighthInk, q.eighthFill, 4.5, 'eighth highlight text'),
    _Row(q.cellInk, q.cellFill, 4.5, 'plain cell text'),
    // Tag inks (zodiann_tag_style.dart): the outline tags sit on the surface.
    _Row(q.centerTagInk, s.surface, 4.5, 'center tag ink'),
    _Row(q.todayTagInk, s.surface, 4.5, 'today tag ink'),
    // The compass degree text (square_axis_frame.dart); the details panel only
    // uses axis and diag as a bar colour, not text.
    // The compass frame sits inside the square screen's ZodiannPanel (surface).
    _Row(q.axis, s.surface, 4.5, 'axis degree text in the square panel'),
  ]);
  return rows;
}

void main() {
  final themes = {'Graphite': graphiteTokens, 'Porcelain': porcelainTokens};

  themes.forEach((name, t) {
    test('$name: every used text pair meets its minimum', () {
      final failing = [
        for (final r in _manifest(t))
          if (_contrast(r.fg, r.bg, r.backdrop) < r.min)
            '${r.usedBy}: '
                '${_contrast(r.fg, r.bg, r.backdrop).toStringAsFixed(2)}',
      ];
      expect(failing, isEmpty, reason: name);
    });

    test(
      '$name: solid danger label meets 4.5:1 at rest, hover and pressed',
      () {
        final c = ZodiannButtonColors.resolve(
          t.surfaces,
          ZodiannButtonVariant.dangerSolid,
        );
        for (final (state, f) in [
          ('rest', 1.0),
          ('hover', ZodiannStates.hoverBrightness),
          ('pressed', ZodiannStates.pressedBrightness),
        ]) {
          expect(
            _ratio(_bright(c.label, f), _bright(c.fill, f)),
            greaterThanOrEqualTo(4.5),
            reason: '$name dangerSolid label at $state',
          );
        }
      },
    );

    test('$name: the primary label meets 4.5:1 at rest, hover and pressed', () {
      final c = ZodiannButtonColors.resolve(
        t.surfaces,
        ZodiannButtonVariant.primary,
      );
      for (final f in [
        1.0,
        ZodiannStates.hoverBrightness,
        ZodiannStates.pressedBrightness,
      ]) {
        expect(
          _ratio(_bright(c.label, f), _bright(c.fill, f)),
          greaterThanOrEqualTo(4.5),
          reason: '$name primary label at ×$f',
        );
      }
    });

    test('$name: aspect chords reach 3:1 on the inner disc at 90%', () {
      // aspect_chords_layer.dart draws them at 0.9 over bg-raised.
      final a = t.aspects;
      for (final (key, c) in [
        ('conj', a.conj),
        ('soft', a.soft),
        ('hard', a.hard),
      ]) {
        expect(
          _contrast(c.withValues(alpha: 0.9), t.surfaces.bgRaised),
          greaterThanOrEqualTo(3),
          reason: '$name $key chord on bg-raised',
        );
      }
    });

    test(
      '$name: glyph colours reach 3:1 on every backdrop they sit on (WCAG 1.4.11)',
      () {
        final z = t.zodiac;
        final b = t.bodies;
        final a = t.aspects;
        final all = {
          'fire': z.fire,
          'earth': z.earth,
          'air': z.air,
          'water': z.water,
          'sun': b.sun,
          'moon': b.moon,
          'mercury': b.mercury,
          'venus': b.venus,
          'mars': b.mars,
          'jupiter': b.jupiter,
          'saturn': b.saturn,
          'uranus': b.uranus,
          'neptune': b.neptune,
          'pluto': b.pluto,
          'node': b.node,
          'conj': a.conj,
          'soft': a.soft,
          'hard': a.hard,
        };
        // bg: sign ring and scale. bg-raised: the true-position dots on the inner
        // disc. surface: the body glyph discs and the positions table.
        for (final (bgName, bg) in [
          ('bg', t.surfaces.bg),
          ('bg-raised', t.surfaces.bgRaised),
          ('surface', t.surfaces.surface),
        ]) {
          all.forEach((key, c) {
            expect(
              _ratio(c, bg),
              greaterThanOrEqualTo(3),
              reason: '$name $key on $bgName',
            );
          });
        }
      },
    );
  });

  test('the solid danger label is near-black in dark and white in light', () {
    expect(
      ZodiannButtonColors.resolve(
        graphiteTokens.surfaces,
        ZodiannButtonVariant.dangerSolid,
      ).label,
      graphiteTokens.surfaces.onAccent,
    );
    expect(
      ZodiannButtonColors.resolve(
        porcelainTokens.surfaces,
        ZodiannButtonVariant.dangerSolid,
      ).label,
      const Color(0xFFFFFFFF),
    );
  });
}
