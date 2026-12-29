/// The names of the exported image files (ZOD-XLS-015).
library;

import 'package:gann_core/gann_core.dart';

/// The formats a screen image is exported in.
enum ImageExportFormat {
  /// A PNG image.
  png,

  /// A one-page PDF holding the image.
  pdf;

  /// The file extension, without the dot.
  String get extension => name;
}

/// The theme an exported image is drawn in, chosen at export time and
/// independent of the theme the app is showing.
enum ExportImageTheme {
  /// The light (porcelain) theme.
  light,

  /// The dark (graphite) theme.
  dark,
}

/// `gann-square-of-nine_<mode>_<size>x<size>_<light|dark>.<png|pdf>`, for
/// example `gann-square-of-nine_dates_43x43_dark.png`: the workbook's name
/// (EX-4) with the theme, so the files of one square sit side by side.
///
/// Fixed text, an enum name and digits only; never translated. Throws
/// [ArgumentError] for a [size] the square cannot have.
String squareImageFileName(
  SquareMode mode,
  int size,
  ExportImageTheme theme,
  ImageExportFormat format,
) {
  if (size < SquareConfig.minSize ||
      size > SquareConfig.maxSize ||
      size.isEven) {
    throw ArgumentError.value(
      size,
      'size',
      'must be odd and between ${SquareConfig.minSize} and '
          '${SquareConfig.maxSize}',
    );
  }
  return 'gann-square-of-nine_${mode.name}_${size}x${size}_${theme.name}'
      '.${format.extension}';
}

/// `gann-zodiac-wheel_<yyyyMMdd>-<HHmm>_<light|dark>.<png|pdf>`, for example
/// `gann-zodiac-wheel_20261229-0905_light.pdf`. [localMoment] is the wheel's
/// moment as wall time in the screen's zone (the date fields of the value are
/// used as they are).
String wheelImageFileName(
  DateTime localMoment,
  ExportImageTheme theme,
  ImageExportFormat format,
) {
  String two(int v) => v.toString().padLeft(2, '0');
  final date =
      '${localMoment.year.toString().padLeft(4, '0')}'
      '${two(localMoment.month)}${two(localMoment.day)}';
  return 'gann-zodiac-wheel_$date-${two(localMoment.hour)}'
      '${two(localMoment.minute)}_${theme.name}.${format.extension}';
}
