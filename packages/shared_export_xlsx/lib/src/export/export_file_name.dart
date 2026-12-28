/// The name of the exported file (ZOD-XLS-008).
library;

import 'package:gann_core/gann_core.dart';

const String _prefix = 'gann-square-of-nine_';
const String _extension = '.xlsx';

/// The file name for a square of [mode] and [size] (EX-4):
/// `gann-square-of-nine_<mode>_<size>x<size>.xlsx`, for example
/// `gann-square-of-nine_dates_43x43.xlsx`.
///
/// The mode part is the [SquareMode] name (`numbers`, `dates`, `datetime`).
/// The name is never translated and depends on nothing but the two arguments.
/// It is built from a fixed prefix, an enum name and digits only, so it is safe
/// as a file name on every platform and in a mail attachment.
///
/// Throws [ArgumentError] for a [size] the workbook cannot hold (not odd, or
/// outside [SquareConfig.minSize]..[SquareConfig.maxSize]).
String exportFileName(SquareMode mode, int size) {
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
  return '$_prefix${mode.name}_${size}x$size$_extension';
}
