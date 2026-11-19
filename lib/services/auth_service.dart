import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

/// Model użytkownika FlashLearn.
class FlashLearnUser {
  const FlashLearnUser({
    required this.uid,
    required this.email,
  });

  final String uid;
  final String? email;

  factory FlashLearnUser.fromFirebase(User user) {
    return FlashLearnUser(uid: user.uid, email: user.email);
  }
}

/// Typy błędów uwierzytelniania.
enum AuthErrorType {
  invalidEmail,
  userNotFound,
  wrongPassword,
  emailAlreadyInUse,
  weakPassword,
  tooManyRequests,
  networkError,
  notConfigured,
  unknown,
}

/// Wyjątek uwierzytelniania z przyjaznym komunikatem w języku polskim.
class AuthException implements Exception {
  const AuthException({
    required this.message,
    required this.type,
  });

  final String message;
  final AuthErrorType type;

  @override
  String toString() => message;

  /// Tworzy [AuthException] na podstawie [FirebaseAuthException].
  factory AuthException.fromFirebase(FirebaseAuthException e) {
    switch (e.code) {
      case 'invalid-email':
        return const AuthException(
          message: 'Podany adres e-mail jest nieprawidłowy.',
          type: AuthErrorType.invalidEmail,
        );
      case 'user-not-found':
        return const AuthException(
          message: 'Nie znaleziono konta z podanym adresem e-mail.',
          type: AuthErrorType.userNotFound,
        );
      case 'wrong-password':
      case 'invalid-credential':
        return const AuthException(
          message: 'Nieprawidłowe hasło. Spróbuj ponownie.',
          type: AuthErrorType.wrongPassword,
        );
      case 'email-already-in-use':
        return const AuthException(
          message: 'Konto z tym adresem e-mail już istnieje.',
          type: AuthErrorType.emailAlreadyInUse,
        );
      case 'weak-password':
        return const AuthException(
          message: 'Hasło jest zbyt słabe. Użyj co najmniej 6 znaków.',
          type: AuthErrorType.weakPassword,
        );
      case 'too-many-requests':
        return const AuthException(
          message: 'Zbyt wiele prób logowania. Odczekaj chwilę i spróbuj ponownie.',
          type: AuthErrorType.tooManyRequests,
        );
      case 'network-request-failed':
        return const AuthException(
          message: 'Brak połączenia z internetem. Sprawdź połączenie sieciowe.',
          type: AuthErrorType.networkError,
        );
      default:
        return AuthException(
          message: 'Wystąpił błąd uwierzytelniania: ${e.message ?? e.code}',
          type: AuthErrorType.unknown,
        );
    }
  }
}

/// Usługa uwierzytelniania Firebase z obsługą trybu rzeczywistego oraz testowego.
class AuthService {
  AuthService({
    FirebaseAuth? auth,
    StreamController<FlashLearnUser?>? customAuthStreamController,
  })  : _injectedAuth = auth,
        _customController = customAuthStreamController;

  final FirebaseAuth? _injectedAuth;
  final StreamController<FlashLearnUser?>? _customController;

  FirebaseAuth? get _auth {
    if (_injectedAuth != null) return _injectedAuth;
    if (Firebase.apps.isNotEmpty) {
      try {
        return FirebaseAuth.instance;
      } catch (_) {
        return null;
      }
    }
    return null;
  }

  /// Informacja, czy instancja Firebase jest zainicjalizowana.
  bool get isFirebaseInitialized => _auth != null;

  /// Strumień zmian stanu uwierzytelniania.
  Stream<FlashLearnUser?> get authStateChanges {
    if (_customController != null) {
      return _customController.stream;
    }

    final auth = _auth;
    if (auth != null) {
      return auth.authStateChanges().map((user) {
        if (user == null) return null;
        return FlashLearnUser.fromFirebase(user);
      });
    }

    // Jeśli Firebase nie jest jeszcze połączony, zwracamy pusty strumień
    return const Stream.empty();
  }

  /// Aktualnie zalogowany użytkownik FlashLearn.
  FlashLearnUser? get currentFlashLearnUser {
    final auth = _auth;
    if (auth == null) return null;
    final user = auth.currentUser;
    if (user == null) return null;
    return FlashLearnUser.fromFirebase(user);
  }

  /// Loguje użytkownika na istniejące konto e-mail/hasło.
  Future<FlashLearnUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final auth = _auth;
    if (auth == null) {
      throw const AuthException(
        message: 'Aplikacja oczekuje na konfigurację Firebase Console. '
            'Wykonaj kroki opisane w instrukcji RAPORT_ETAP4.md.',
        type: AuthErrorType.notConfigured,
      );
    }

    try {
      final credential = await auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthException(
          message: 'Nie udało się zalogować. Spróbuj ponownie.',
          type: AuthErrorType.unknown,
        );
      }
      return FlashLearnUser.fromFirebase(user);
    } on FirebaseAuthException catch (e) {
      throw AuthException.fromFirebase(e);
    } catch (e) {
      if (e is AuthException) rethrow;
      throw AuthException(
        message: 'Wystąpił nieoczekiwany błąd: $e',
        type: AuthErrorType.unknown,
      );
    }
  }

  /// Rejestruje nowe konto e-mail/hasło.
  Future<FlashLearnUser> registerWithEmail({
    required String email,
    required String password,
  }) async {
    final auth = _auth;
    if (auth == null) {
      throw const AuthException(
        message: 'Aplikacja oczekuje na konfigurację Firebase Console. '
            'Wykonaj kroki opisane w instrukcji RAPORT_ETAP4.md.',
        type: AuthErrorType.notConfigured,
      );
    }

    try {
      final credential = await auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = credential.user;
      if (user == null) {
        throw const AuthException(
          message: 'Nie udało się utworzyć konta. Spróbuj ponownie.',
          type: AuthErrorType.unknown,
        );
      }
      return FlashLearnUser.fromFirebase(user);
    } on FirebaseAuthException catch (e) {
      throw AuthException.fromFirebase(e);
    } catch (e) {
      if (e is AuthException) rethrow;
      throw AuthException(
        message: 'Wystąpił nieoczekiwany błąd: $e',
        type: AuthErrorType.unknown,
      );
    }
  }

  /// Wylogowuje bieżącego użytkownika.
  Future<void> signOut() async {
    final auth = _auth;
    if (auth != null) {
      await auth.signOut();
    }
  }
}
