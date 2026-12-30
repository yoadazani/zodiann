import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_storage/shared_storage.dart';
import 'package:shared_ui/shared_ui.dart' show DateOrder;

import '../storage/settings_store_provider.dart';
import '../storage/settings_write_queue.dart';

/// Where the English date order is saved: `dmy` or `mdy` (never display text).
///
/// **One owner for this key.** [dateOrderFromName], [dateOrderName] and
/// [loadDateOrder] are the only reader and writer. ZOD-SET-007 (`UserSettings`)
/// must reuse them and stop [DateOrderController] writing the key itself in the
/// same change, so the order is never stored twice. The key is a backup key
/// (`BackupFile`); `DateFormatRule` (ZOD-L10-010) applies the order to every
/// displayed date.
const SettingsKey<String> dateOrderKey = SettingsKey<String>('dateOrder');

/// The value saved for [order].
String dateOrderName(DateOrder order) => switch (order) {
  DateOrder.dayMonthYear => 'dmy',
  DateOrder.monthDayYear => 'mdy',
};

/// The order saved under [name]; null or anything unknown is
/// [DateOrder.dayMonthYear], the default.
DateOrder dateOrderFromName(String? name) {
  for (final order in DateOrder.values) {
    if (dateOrderName(order) == name) return order;
  }
  return DateOrder.dayMonthYear;
}

/// The saved order. An unset, invalid, wrong-typed or unreadable value is
/// [DateOrder.dayMonthYear] and writes nothing: there is nothing to detect.
/// Storage failures never stop the app; the store itself reports them to the
/// banner (ZOD-NFR-014). Other errors are bugs and propagate.
Future<DateOrder> loadDateOrder(SettingsStore store) async {
  try {
    return dateOrderFromName(await store.read(dateOrderKey));
  } on StorageException {
    return DateOrder.dayMonthYear;
  }
}

/// The order the app started with, set by `main()` through
/// `bootstrapOverrides`.
final Provider<DateOrder> initialDateOrderProvider = Provider<DateOrder>(
  (ref) => DateOrder.dayMonthYear,
);

/// The English date order the user chose (L-12). Hebrew ignores it: the date
/// rule (`DateFormatRule`, ZOD-L10-010) decides that, not this setting.
///
/// **App-level, not a feature contract** (ARCH-3): feature packages receive the
/// order through `DateOrderScope`, which `ZodiannApp` fills from this provider.
final class DateOrderController extends Notifier<DateOrder> {
  @override
  DateOrder build() => ref.read(initialDateOrderProvider);

  /// Back to day/month/year without writing: a fresh install has no saved
  /// order. Used after "Delete all data".
  void reset() => state = DateOrder.dayMonthYear;

  /// Shows [order] without writing (ZOD-DAT-008): the import has just written
  /// it to the store.
  void replaceWith(DateOrder order) => state = order;

  /// Shows [order] and saves it. Choosing the current order does nothing. A
  /// failed write keeps the new order for the session: the store has already
  /// reported it to the banner.
  void set(DateOrder order) {
    if (order == state) return;
    state = order;
    final store = ref.read(settingsStoreProvider);
    if (store == null) return;
    // The shared queue keeps the order and lets "Delete all data" hold writes.
    ref
        .read(settingsWriteQueueProvider)
        .enqueue(() => store.write(dateOrderKey, dateOrderName(order)));
  }
}

/// See [DateOrderController].
final NotifierProvider<DateOrderController, DateOrder> dateOrderProvider =
    NotifierProvider<DateOrderController, DateOrder>(DateOrderController.new);
