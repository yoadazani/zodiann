/// The five aspects, in the spec's table order (conjunction first; the first
/// match in this order decides, ZOD-ASP-001).
///
/// The value's `name` is the stable, language-independent key (L-9): store
/// and compare aspects by it, never by an index or a translated name.
/// [angle] and [defaultOrb] are the spec's "Aspects" table, in degrees;
/// keep the order and the keys.
enum AspectKind {
  conjunction(angle: 0, defaultOrb: 8),
  sextile(angle: 60, defaultOrb: 4),
  square(angle: 90, defaultOrb: 6),
  trine(angle: 120, defaultOrb: 6),
  opposition(angle: 180, defaultOrb: 8);

  const AspectKind({required this.angle, required this.defaultOrb});

  /// The separation of the two longitudes that makes this aspect exact.
  final double angle;

  /// How far from [angle] the separation may be, unless the caller says
  /// otherwise.
  final double defaultOrb;

  /// Parses the JSON form produced by [toJson] (the value's `name`).
  ///
  /// Throws [FormatException] for a non-string or an unknown name.
  static AspectKind fromJson(Object? json) {
    if (json is String) {
      for (final aspect in values) {
        if (aspect.name == json) return aspect;
      }
    }
    throw FormatException('Unknown AspectKind', json);
  }

  /// The stable, language-independent key used in JSON (L-9).
  String toJson() => name;
}
