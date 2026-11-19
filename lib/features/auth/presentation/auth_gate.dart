import 'package:flutter/material.dart';

import '../../../data/flashcard_provider.dart';
import '../../../services/auth_service.dart';
import '../../navigation/presentation/main_navigation_screen.dart';
import 'login_screen.dart';

/// Bramka uwierzytelniania decydująca o wyświetleniu ekranu logowania
/// lub głównego interfejsu aplikacji FlashLearn w oparciu o sesję Firebase.
class AuthGate extends StatefulWidget {
  const AuthGate({
    super.key,
    this.authService,
    this.initialUser,
  });

  final AuthService? authService;
  final FlashLearnUser? initialUser;

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  late final AuthService _authService;
  FlashLearnUser? _currentUser;
  bool _isLoading = true;
  String? _loadedUid;

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? AuthService();

    if (widget.initialUser != null) {
      _currentUser = widget.initialUser;
      _isLoading = false;
    } else {
      _checkInitialAuth();
    }
  }

  void _checkInitialAuth() {
    // Sprawdzamy bieżącego użytkownika lub nasłuchujemy zmian strumienia
    final current = _authService.currentFlashLearnUser;
    if (current != null) {
      setState(() {
        _currentUser = current;
        _isLoading = false;
      });
    } else {
      // Jeśli brak bieżącego użytkownika, czekamy chwilę na pierwszy event strumienia
      _authService.authStateChanges.first.timeout(
        const Duration(milliseconds: 600),
        onTimeout: () => null,
      ).then((user) {
        if (mounted) {
          setState(() {
            _currentUser = user;
            _isLoading = false;
          });
        }
      });
    }

    // Ciągłe nasłuchiwanie zmian stanu sesji (logowanie / wylogowanie)
    _authService.authStateChanges.listen((user) {
      if (mounted) {
        setState(() {
          _currentUser = user;
          _isLoading = false;
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  Icons.school_rounded,
                  size: 40,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              const SizedBox(height: 20),
              const CircularProgressIndicator(),
              const SizedBox(height: 12),
              Text(
                'Wczytywanie profilu...',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      );
    }

    final user = _currentUser;
    if (user == null) {
      return LoginScreen(
        authService: _authService,
        onLoginSuccess: () {
          final logged = _authService.currentFlashLearnUser;
          if (logged != null && mounted) {
            setState(() {
              _currentUser = logged;
            });
          }
        },
      );
    }

    // Użytkownik jest zalogowany – ładujemy jego dane z bazy SQLite
    final store = FlashcardProvider.of(context);
    if (_loadedUid != user.uid) {
      _loadedUid = user.uid;
      // Wywołanie asynchroniczne załadowania danych konkretnego użytkownika
      WidgetsBinding.instance.addPostFrameCallback((_) {
        store.loadUserData(user.uid, email: user.email);
      });
    }

    return const MainNavigationScreen();
  }
}
