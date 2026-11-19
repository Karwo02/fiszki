/// Wynik ukończonej sesji nauki.
class StudySessionResult {
  const StudySessionResult({
    String? id,
    required this.setId,
    required this.setName,
    required this.totalReviewed,
    required this.masteredCount,
    required this.repeatedCount,
    required this.completedAt,
  }) : id = id ?? '';

  /// Unikalny identyfikator sesji.
  final String id;

  /// ID zestawu, którego dotyczyła sesja.
  final String setId;

  /// Nazwa zestawu w momencie ukończenia sesji.
  final String setName;

  /// Liczba ocenionych fiszek w sesji.
  final int totalReviewed;

  /// Liczba fiszek oznaczonych jako „Umiem".
  final int masteredCount;

  /// Liczba fiszek oznaczonych jako „Powtórz".
  final int repeatedCount;

  /// Data i godzina ukończenia sesji.
  final DateTime completedAt;

  /// Procentowy wynik skuteczności w sesji (0.0 – 1.0).
  double get scorePercent =>
      totalReviewed == 0 ? 0.0 : masteredCount / totalReviewed;

  /// Zaokrąglony wynik procentowy (0 – 100).
  int get scorePercentRounded => (scorePercent * 100).round();
}
