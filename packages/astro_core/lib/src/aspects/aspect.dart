import '../ephemeris/body.dart';
import 'aspect_kind.dart';

/// An aspect between two bodies (WH-6). Derived from their positions and
/// **never persisted** (DATA-2).
final class Aspect {
  /// Throws [ArgumentError] if a body is the node, or [first] does not come
  /// before [second] in [Body] order.
  Aspect({required this.first, required this.second, required this.kind}) {
    if (first == Body.node || second == Body.node) {
      throw ArgumentError('The lunar node takes no part in aspects.');
    }
    if (first.index >= second.index) {
      throw ArgumentError(
        'first (${first.name}) must come before second (${second.name}) in '
        'Body order.',
      );
    }
  }

  final Body first;
  final Body second;
  final AspectKind kind;

  @override
  bool operator ==(Object other) =>
      other is Aspect &&
      other.first == first &&
      other.second == second &&
      other.kind == kind;

  @override
  int get hashCode => Object.hash(first, second, kind);

  @override
  String toString() => 'Aspect(${first.name} ${kind.name} ${second.name})';
}
