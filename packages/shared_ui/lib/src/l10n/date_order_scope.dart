import 'package:flutter/widgets.dart';

import 'date_order.dart';

/// Carries the user's English date order (L-12) down the widget tree, so any
/// widget can ask `DateFormatRule.of(context)` without importing the app layer
/// (ARCH-3). The app places it around the whole app from the saved setting
/// (ZOD-L10-010); without one, dates are day-first.
class DateOrderScope extends InheritedWidget {
  /// A scope holding [order] for [child].
  const DateOrderScope({super.key, required this.order, required super.child});

  /// The order English dates are shown in.
  final DateOrder order;

  /// The order in force at [context]: day-first when there is no scope.
  /// Registers a dependency, so the caller rebuilds when the order changes.
  static DateOrder of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<DateOrderScope>()?.order ??
      DateOrder.dayMonthYear;

  @override
  bool updateShouldNotify(DateOrderScope oldWidget) => order != oldWidget.order;
}
