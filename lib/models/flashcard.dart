/// Model pojedynczej fiszki w aplikacji FlashLearn.
class Flashcard {
  Flashcard({
    required this.id,
    required this.question,
    required this.answer,
    this.isMastered = false,
  });

  /// Unikalny identyfikator fiszki.
  final String id;

  /// Treść pytania (przód fiszki).
  String question;

  /// Treść odpowiedzi (tył fiszki).
  String answer;

  /// Czy fiszka została opanowana przez użytkownika.
  bool isMastered;

  /// Tworzy kopię fiszki z możliwością podmiany pól.
  Flashcard copyWith({
    String? id,
    String? question,
    String? answer,
    bool? isMastered,
  }) {
    return Flashcard(
      id: id ?? this.id,
      question: question ?? this.question,
      answer: answer ?? this.answer,
      isMastered: isMastered ?? this.isMastered,
    );
  }
}

