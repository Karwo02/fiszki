/// Stałe używane w całej aplikacji FlashLearn.
class AppConstants {
  AppConstants._();

  /// Nazwa aplikacji wyświetlana w interfejsie.
  static const String appName = 'FlashLearn';

  /// Wersja aplikacji.
  static const String appVersion = '1.0.0';

  /// Domyślne marginesy i odstępy (dp).
  static const double paddingSmall = 8.0;
  static const double paddingMedium = 16.0;
  static const double paddingLarge = 24.0;
  static const double paddingXL = 32.0;

  /// Promienie zaokrąglenia kart i przycisków.
  static const double radiusSmall = 8.0;
  static const double radiusMedium = 12.0;
  static const double radiusLarge = 16.0;
  static const double radiusXL = 24.0;

  /// Czas trwania animacji (ms).
  static const Duration animationFast = Duration(milliseconds: 150);
  static const Duration animationMedium = Duration(milliseconds: 300);
  static const Duration animationSlow = Duration(milliseconds: 500);
}
