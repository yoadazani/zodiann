// ZOD-WHL-024 criterion 1 against the designer's own screenshots: the phone
// and tablet-portrait wheels are the compact drawing. The two drawings differ
// in where the sign band ends: 240 kit units from the centre in the compact
// one, 250 in the desktop one (`WheelProportions.compact.signBandInner` and
// `desktop.signBandInner`, times 300).
import 'dart:io';

import 'package:image/image.dart' as img;
import 'package:test/test.dart';

import '../support/wheel_png.dart';

const _design = 'design-reference/zodiann';

/// Each screenshot and the band's inner edge in the drawing it shows.
const _screenshots = {
  'responsive/mobile/zodiac-wheel_mobile_en_dark.png': 240,
  'responsive/mobile/zodiac-wheel_mobile_he_dark.png': 240,
  'responsive/mobile/zodiac-wheel_mobile_he_light.png': 240,
  'responsive/tablet/zodiac-wheel_tablet_en_dark.png': 240,
  'responsive/tablet/zodiac-wheel_tablet_he_light.png': 240,
  // The controls: the desktop drawing. The landscape tablet is 1194 wide.
  'screens/01-zodiac-wheel_desktop_en_dark.png': 250,
  'responsive/tablet/zodiac-wheel_tablet-landscape_he_dark.png': 250,
};

void main() {
  for (final MapEntry(key: path, value: edge) in _screenshots.entries) {
    test('$path shows a band ending at $edge units', () {
      final image = img.decodePng(File('$_design/$path').readAsBytesSync())!;
      final wheel = findWheel(image, path.contains('dark'));
      expect(wheel.bandInner, closeTo(edge, 2));
    });
  }
}
