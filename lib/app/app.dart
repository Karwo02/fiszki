import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import '../core/constants/app_constants.dart';
import '../core/theme/app_theme.dart';
import '../data/flashcard_provider.dart';
import '../data/flashcard_store.dart';
import '../features/auth/presentation/auth_gate.dart';
import '../features/navigation/presentation/main_navigation_screen.dart';
import '../services/auth_service.dart';

/// Główny widget aplikacji FlashLearn.
///
/// Konfiguruje motyw Material Design 3, lokalizację polską,
/// globalny magazyn danych [FlashcardStore], bramkę uwierzytelniania [AuthGate]
/// oraz punkt wejścia do nawigacji.
class FlashLearnApp extends StatefulWidget {
  const FlashLearnApp({
    super.key,
    this.store,
    this.authService,
    this.initialUser,
    this.requireAuth,
  });

  /// Opcjonalny magazyn danych (np. dla testów z zamockowanymi danymi).
  final FlashcardStore? store;

  /// Opcjonalna usługa uwierzytelniania.
  final AuthService? authService;

  /// Opcjonalny zalogowany użytkownik początkowy.
  final FlashLearnUser? initialUser;

  /// Czy wymuszać sprawdzanie sesji użytkownika przez [AuthGate].
  ///
  /// Domyślnie `true` dla standardowego uruchomienia aplikacji.
  /// Automatycznie `false`, jeśli wstrzyknięto customowy `store` w testach widżetów bez `authService`.
  final bool? requireAuth;

  @override
  State<FlashLearnApp> createState() => _FlashLearnAppState();
}

class _FlashLearnAppState extends State<FlashLearnApp> {
  late final FlashcardStore _store;
  late final AuthService _authService;

  bool get _shouldRequireAuth {
    if (widget.requireAuth != null) return widget.requireAuth!;
    // Jeśli w teście podano sam store bez authService i initialUser, wchodzimy bezpośrednio
    if (widget.store != null && widget.authService == null && widget.initialUser == null) {
      return false;
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    _store = widget.store ?? FlashcardStore();
    _authService = widget.authService ?? AuthService();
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

        home: _shouldRequireAuth
            ? AuthGate(
                authService: _authService,
                initialUser: widget.initialUser,
              )
            : const MainNavigationScreen(),
      ),
    );
  }
}
