import 'package:flutter/widgets.dart';

import '../data/book_store.dart';

/// Hands the book down the widget tree and rebuilds screens when it changes.
/// One [InheritedNotifier] instead of a state-management package: the app has
/// exactly one piece of shared state.
class BookScope extends InheritedNotifier<BookStore> {
  const BookScope({
    required BookStore super.notifier,
    required super.child,
    super.key,
  });

  static BookStore of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BookScope>()!.notifier!;

  /// For callbacks that only act, not rebuild.
  static BookStore read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<BookScope>()!.notifier!;
}
