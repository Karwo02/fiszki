import 'dart:async';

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
  StreamSubscription<FlashLearnUser?>? _authSub;
  FlashLearnUser? _currentUser;
  bool _isAuthChecking = true;
  String? _loadedUid;

  @override
  void initState() {
    super.initState();
    _authService = widget.authService ?? AuthService();

    if (widget.initialUser != null) {
      _currentUser = widget.initialUser;
      _isAuthChecking = false;
    } else {
      _initAuth();
    }
  }

  void _initAuth() {
    final current = _authService.currentFlashLearnUser;
    if (current != null) {
      _currentUser = current;
      _isAuthChecking = false;
    }

    _authSub = _authService.authStateChanges.listen((user) {
      if (mounted) {
        setState(() {
          _currentUser = user;
          _isAuthChecking = false;
          if (user == null) {
            _loadedUid = null;
          }
        });
      }
    });

    if (current == null) {
      _authService.authStateChanges.first.timeout(
        const Duration(milliseconds: 500),
        onTimeout: () => null,
      ).then((user) {
        if (mounted && _isAuthChecking) {
          setState(() {
            _currentUser = user;
            _isAuthChecking = false;
          });
        }
      });
    }
  }

  @override
  void dispose() {
    _authSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isAuthChecking) {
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
      _loadedUid = null;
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
    final needsLoad = _loadedUid != user.uid || store.currentUserUid != user.uid;

    if (needsLoad) {
      _loadedUid = user.uid;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          store.loadUserData(user.uid, email: user.email);
        }
      });
    }

    return const MainNavigationScreen();
  }
}
