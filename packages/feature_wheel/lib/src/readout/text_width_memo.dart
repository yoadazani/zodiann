/// The width of a text last measured, kept for as long as nothing that sets it
/// has changed (ZOD-NFR-001).
///
/// The under-pointer readout measures three texts every build to choose one
/// line or two. A drag rebuilds it on every frame, yet only the degree changes
/// between frames: the sign's glyph and name change once in thirty degrees.
final class TextWidthMemo {
  Object? _inputs;
  double _width = 0;

  /// The width for [inputs], from [measure] only when [inputs] differ from the
  /// last call's. [inputs] holds everything that sets the width: the text, its
  /// style as laid out, the direction, the text scale and the locale.
  double of(Object inputs, double Function() measure) {
    if (_inputs != inputs) {
      _width = measure();
      _inputs = inputs;
    }
    return _width;
  }
}
