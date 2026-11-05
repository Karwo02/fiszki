import 'package:flutter/material.dart';

import 'flashcard_store.dart';

/// Udostępnia [FlashcardStore] w dół drzewa widgetów przy użyciu [InheritedNotifier].
///
/// Każdy widget wywołujący `FlashcardProvider.of(context)` automatycznie
/// nasłuchuje na zmiany w magazynie i przebudowuje się po `notifyListeners()`.
class FlashcardProvider extends InheritedNotifier<FlashcardStore> {
  const FlashcardProvider({
    super.key,
    required FlashcardStore store,
    required super.child,
  }) : super(notifier: store);

  /// Pobiera instancję [FlashcardStore] z kontekstu.
  static FlashcardStore of(BuildContext context) {
    final provider =
        context.dependOnInheritedWidgetOfExactType<FlashcardProvider>();
    assert(
      provider != null && provider.notifier != null,
      'Nie znaleziono FlashcardProvider w bieżącym BuildContext.',
    );
    return provider!.notifier!;
  }

  /// Bezpieczne pobranie instancji [FlashcardStore] (może zwrócić `null`).
  static FlashcardStore? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<FlashcardProvider>()
        ?.notifier;
  }
}

