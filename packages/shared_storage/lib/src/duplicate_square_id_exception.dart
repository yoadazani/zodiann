import 'square_store.dart';

/// Thrown by [SquareStore.addAll] when some of the squares to add have an id
/// that is already stored (readable or not) or that repeats in the list.
///
/// Not a storage failure: nothing is broken, so it is never reported to the
/// storage banner. Nothing was stored; the caller gives [ids] new ids and may
/// try again.
final class DuplicateSquareIdException implements Exception {
  /// Creates the refusal for [ids].
  const DuplicateSquareIdException(this.ids);

  /// The ids that clash.
  final Set<String> ids;

  @override
  String toString() => 'DuplicateSquareIdException: ${ids.length} id(s) clash';
}
