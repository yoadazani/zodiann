import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_storage/shared_storage.dart';

/// Which storage banner to show (NFR-R1; ZOD-NFR-014).
enum StorageBannerKind {
  /// Storage cannot be opened or written (also a database from a newer
  /// version of the app).
  unavailable,

  /// The device is out of space.
  full,
}

/// The banner a [failure] calls for, or `null` for none. A corrupt value is
/// read as "not set" and the next write repairs it, so it needs no banner.
StorageBannerKind? bannerKindFor(StorageFailureKind failure) =>
    switch (failure) {
      StorageFailureKind.full => StorageBannerKind.full,
      StorageFailureKind.unavailable ||
      StorageFailureKind.unsupportedVersion => StorageBannerKind.unavailable,
      StorageFailureKind.corrupt => null,
    };

/// Where the stores report failures. `main()` overrides it with the reporter
/// its `PrefsSettingsStore` was built with; the default is a private reporter
/// that nothing reports to, so a screen pumped without bootstrap shows no
/// banner.
final Provider<StorageFailureReporter> storageFailureReporterProvider =
    Provider<StorageFailureReporter>((ref) {
      final reporter = StorageFailureReporter();
      ref.onDispose(reporter.dispose);
      return reporter;
    });

/// The failures reported before the app existed (during `bootstrapOverrides`),
/// as a live view that keeps growing with the reporter. The banner folds it in
/// when it is first read, so a startup failure is replayed and not lost.
final Provider<List<StorageException>> earlyStorageFailuresProvider =
    Provider<List<StorageException>>((ref) => const []);

/// The banner to show, or `null` (ZOD-NFR-014). The failure stays for the
/// whole session: a successful write does not clear it, because nothing
/// announces that storage has recovered (the reporter only announces failures).
final NotifierProvider<StorageBannerNotifier, StorageBannerKind?>
storageBannerProvider =
    NotifierProvider<StorageBannerNotifier, StorageBannerKind?>(
      StorageBannerNotifier.new,
    );

/// Folds failures into the banner: `full` wins over `unavailable`, and nothing
/// replaces `full`.
class StorageBannerNotifier extends Notifier<StorageBannerKind?> {
  @override
  StorageBannerKind? build() {
    // The early list is read synchronously and the subscription starts in the
    // same call, so in practice nothing falls between them (startup reads are
    // awaited, so pending events have drained before the app builds). An event
    // seen by both is harmless: the merge is idempotent.
    final subscription = ref
        .watch(storageFailureReporterProvider)
        .failures
        .listen(_onFailure);
    ref.onDispose(subscription.cancel);
    return _merge(null, ref.read(earlyStorageFailuresProvider));
  }

  StorageBannerKind? _merge(
    StorageBannerKind? current,
    Iterable<StorageException> failures,
  ) {
    var kind = current;
    for (final failure in failures) {
      final next = bannerKindFor(failure.kind);
      if (next == null || kind == StorageBannerKind.full) continue;
      kind = next;
    }
    return kind;
  }

  void _onFailure(StorageException failure) {
    final merged = _merge(state, [failure]);
    if (merged != state) state = merged;
  }
}
