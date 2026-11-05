import 'package:flutter/material.dart';

import 'flashcard.dart';

/// Dostępne kategorie tematyczne zestawów.
class FlashcardCategory {
  FlashcardCategory._();

  static const String languages = 'Języki';
  static const String science = 'Nauki ścisłe';
  static const String history = 'Historia';
  static const String it = 'Informatyka';
  static const String geography = 'Geografia';
  static const String other = 'Inne';

  static const List<String> all = [
    languages,
    science,
    history,
    it,
    geography,
    other,
  ];
}

/// Model zestawu fiszek w aplikacji FlashLearn.
class FlashcardSet {
  FlashcardSet({
    required this.id,
    required this.name,
    required this.description,
    this.category = FlashcardCategory.other,
    required this.color,
    required this.icon,
    List<Flashcard>? cards,
    this.lastStudied,
  }) : cards = cards ?? [];

  /// Unikalny identyfikator zestawu.
  final String id;

  /// Nazwa zestawu (np. „Angielski – Poziom B2”).
  String name;

  /// Opis zestawu.
  String description;

  /// Kategoria tematyczna.
  String category;

  /// Kolor wyróżniający zestaw.
  Color color;

  /// Ikona reprezentująca zestaw.
  IconData icon;

  /// Lista fiszek należących do zestawu.
  List<Flashcard> cards;

  /// Data ostatniej sesji nauki tego zestawu.
  DateTime? lastStudied;

  /// Łączna liczba fiszek w zestawie.
  int get totalCards => cards.length;

  /// Liczba opanowanych fiszek w zestawie.
  int get masteredCards => cards.where((c) => c.isMastered).length;

  /// Liczba fiszek do powtórzenia.
  int get toRepeat => totalCards - masteredCards;

  /// Procent opanowania zestawu (0.0 – 1.0).
  double get masteryPercent =>
      totalCards == 0 ? 0.0 : masteredCards / totalCards;

  /// Zaokrąglony procent opanowania (0 – 100).
  int get masteryPercentRounded => (masteryPercent * 100).round();

  /// Tworzy kopię zestawu z możliwością podmiany pól.
  FlashcardSet copyWith({
    String? id,
    String? name,
    String? description,
    String? category,
    Color? color,
    IconData? icon,
    List<Flashcard>? cards,
    DateTime? lastStudied,
  }) {
    return FlashcardSet(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      category: category ?? this.category,
      color: color ?? this.color,
      icon: icon ?? this.icon,
      cards: cards ?? List.from(this.cards),
      lastStudied: lastStudied ?? this.lastStudied,
    );
  }
}
