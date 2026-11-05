import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/app_theme.dart';
import '../data/flashcard_provider.dart';
import '../data/flashcard_store.dart';
import '../features/navigation/presentation/main_navigation_screen.dart';

/// Główny widget aplikacji FlashLearn.
///
/// Konfiguruje motyw Material Design 3, lokalizację polską,
/// globalny magazyn danych w pamięci [FlashcardStore] oraz punkt wejścia do nawigacji.
class FlashLearnApp extends StatefulWidget {
  const FlashLearnApp({
    super.key,
    this.store,
  });

  /// Opcjonalny magazyn danych (np. dla testów z zamockowanymi danymi).
  final FlashcardStore? store;

  @override
  State<FlashLearnApp> createState() => _FlashLearnAppState();
}

class _FlashLearnAppState extends State<FlashLearnApp> {
  late final FlashcardStore _store;

  @override
  void initState() {
    super.initState();
    _store = widget.store ?? FlashcardStore();
  }

  @override
  Widget build(BuildContext context) {
    return FlashcardProvider(
      store: _store,
      child: MaterialApp(
        title: AppConstants.appName,
        debugShowCheckedModeBanner: false,

        // Motywy Material Design 3
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.system,

        // Lokalizacja po polsku
        locale: const Locale('pl', 'PL'),
        supportedLocales: const [
          Locale('pl', 'PL'),
          Locale('en', 'US'),
        ],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],

        home: const MainNavigationScreen(),
      ),
    );
  }
}
