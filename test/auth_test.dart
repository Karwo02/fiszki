import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:flashlearn/data/database/app_database.dart';
import 'package:flashlearn/data/flashcard_provider.dart';
import 'package:flashlearn/data/flashcard_store.dart';
import 'package:flashlearn/features/auth/presentation/account_screen.dart';
import 'package:flashlearn/features/auth/presentation/auth_gate.dart';
import 'package:flashlearn/features/auth/presentation/login_screen.dart';
import 'package:flashlearn/features/navigation/presentation/main_navigation_screen.dart';
import 'package:flashlearn/models/flashcard.dart';
import 'package:flashlearn/models/flashcard_set.dart';
import 'package:flashlearn/services/auth_service.dart';

/// Testowy mock usługi uwierzytelniania.
class FakeAuthService implements AuthService {
  FakeAuthService({
    FlashLearnUser? initialUser,
    this.shouldFailLogin = false,
    this.loginErrorMessage = 'Nieprawidłowe dane logowania',
  }) : _currentUser = initialUser {
    _controller = StreamController<FlashLearnUser?>.broadcast();
  }

  FlashLearnUser? _currentUser;
  final bool shouldFailLogin;
  final String loginErrorMessage;
  late final StreamController<FlashLearnUser?> _controller;

  @override
  bool get isFirebaseInitialized => true;

  @override
  FlashLearnUser? get currentFlashLearnUser => _currentUser;

  @override
  Stream<FlashLearnUser?> get authStateChanges => _controller.stream;

  @override
  Future<FlashLearnUser> signInWithEmail({
    required String email,
    required String password,
  }) async {
    if (shouldFailLogin) {
      throw AuthException(
        message: loginErrorMessage,
        type: AuthErrorType.wrongPassword,
      );
    }
    _currentUser = FlashLearnUser(uid: 'mock_uid_${email.hashCode}', email: email);
    _controller.add(_currentUser);
    return _currentUser!;
  }

  @override
  Future<FlashLearnUser> registerWithEmail({
    required String email,
    required String password,
  }) async {
    if (shouldFailLogin) {
      throw AuthException(
        message: loginErrorMessage,
        type: AuthErrorType.emailAlreadyInUse,
      );
    }
    _currentUser = FlashLearnUser(uid: 'mock_uid_new_${email.hashCode}', email: email);
    _controller.add(_currentUser);
    return _currentUser!;
  }

  @override
  Future<void> signOut() async {
    _currentUser = null;
    _controller.add(null);
  }

  void dispose() {
    _controller.close();
  }
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    AppDatabase.setDatabaseNameForTesting('test_auth.db');
  });

  setUp(() async {
    await AppDatabase.instance.clearAllTables();
  });

  tearDownAll(() async {
    await AppDatabase.instance.close();
  });

  Future<void> pumpUntilStoreReady(WidgetTester tester, FlashcardStore store) async {
    for (var i = 0; i < 100; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      await tester.pump();
      if (!store.isLoading && store.currentUserUid != null) {
        break;
      }
    }
    await tester.pumpAndSettle();
  }

  group('Firebase Auth – Ekrany i przepływy uwierzytelniania', () {
    testWidgets('LoginScreen wyświetla formularz i waliduje puste pola', (tester) async {
      final fakeAuth = FakeAuthService();

      await tester.pumpWidget(
        MaterialApp(
          home: LoginScreen(authService: fakeAuth),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('FlashLearn'), findsOneWidget);
      expect(find.byKey(const Key('login_email_field')), findsOneWidget);
      expect(find.byKey(const Key('login_password_field')), findsOneWidget);
      expect(find.byKey(const Key('login_button')), findsOneWidget);

      // Klikamy Zaloguj się z pustymi polami
      await tester.tap(find.byKey(const Key('login_button')));
      await tester.pumpAndSettle();

      expect(find.text('Adres e-mail jest wymagany.'), findsOneWidget);
      expect(find.text('Hasło jest wymagane.'), findsOneWidget);

      // Wpisujemy nieprawidłowy format e-mail
      await tester.enterText(find.byKey(const Key('login_email_field')), 'niepoprawny_email');
      await tester.tap(find.byKey(const Key('login_button')));
      await tester.pumpAndSettle();

      expect(find.text('Podaj prawidłowy adres e-mail.'), findsOneWidget);
    });

    testWidgets('LoginScreen wyświetla komunikat błędu przy niepoprawnym logowaniu', (tester) async {
      final fakeAuth = FakeAuthService(
        shouldFailLogin: true,
        loginErrorMessage: 'Błędne hasło użytkownika.',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: LoginScreen(authService: fakeAuth),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('login_email_field')), 'user@test.pl');
      await tester.enterText(find.byKey(const Key('login_password_field')), 'zle_haslo');

      await tester.tap(find.byKey(const Key('login_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('login_error_text')), findsOneWidget);
      expect(find.text('Błędne hasło użytkownika.'), findsOneWidget);
    });

    testWidgets('RegisterScreen waliduje zgodność i długość haseł', (tester) async {
      final fakeAuth = FakeAuthService();

      await tester.pumpWidget(
        MaterialApp(
          home: RegisterScreen(authService: fakeAuth),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Utwórz konto'), findsNWidgets(2)); // Nagłówek i przycisk

      // Zbyt krótkie hasło
      await tester.enterText(find.byKey(const Key('register_email_field')), 'test@rejestracja.pl');
      await tester.enterText(find.byKey(const Key('register_password_field')), '123');
      await tester.enterText(find.byKey(const Key('register_confirm_password_field')), '123');

      await tester.tap(find.byKey(const Key('register_button')));
      await tester.pumpAndSettle();

      expect(find.text('Hasło musi mieć co najmniej 6 znaków.'), findsOneWidget);

      // Niezgodne hasła
      await tester.enterText(find.byKey(const Key('register_password_field')), 'tajne123');
      await tester.enterText(find.byKey(const Key('register_confirm_password_field')), 'inne123');

      await tester.tap(find.byKey(const Key('register_button')));
      await tester.pumpAndSettle();

      expect(find.text('Hasła nie są identyczne.'), findsOneWidget);
    });

    testWidgets('AccountScreen wyświetla dane użytkownika i obsługuje wylogowanie', (tester) async {
      const testUser = FlashLearnUser(uid: 'uid_jan_kowalski', email: 'jan@kowalski.pl');
      final fakeAuth = FakeAuthService(initialUser: testUser);
      final store = FlashcardStore();

      await tester.pumpWidget(
        FlashcardProvider(
          store: store,
          child: MaterialApp(
            home: AccountScreen(authService: fakeAuth),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('jan@kowalski.pl'), findsOneWidget);
      expect(find.text('UID: uid_jan_kowalski'), findsOneWidget);
      expect(find.text('Lokalna baza danych SQLite'), findsOneWidget);

      // Przewijamy do przycisku wylogowania i klikamy
      await tester.ensureVisible(find.byKey(const Key('account_logout_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('account_logout_button')));
      await tester.pumpAndSettle();

      // Pojawia się dialog potwierdzenia
      expect(find.text('Wylogowanie'), findsOneWidget);
      expect(find.text('Wyloguj się'), findsNWidgets(2)); // Przycisk w dialogu i na ekranie

      // Potwierdzamy wylogowanie w dialogu
      await tester.tap(find.widgetWithText(FilledButton, 'Wyloguj się'));
      await tester.pumpAndSettle();

      expect(fakeAuth.currentFlashLearnUser, isNull);
      expect(store.currentUserUid, isNull);
    });

    testWidgets('AuthGate przełącza z LoginScreen do MainNavigationScreen po zalogowaniu', (tester) async {
      final fakeAuth = FakeAuthService(); // początkowo niezalogowany
      final store = FlashcardStore();

      await tester.pumpWidget(
        FlashcardProvider(
          store: store,
          child: MaterialApp(
            home: AuthGate(authService: fakeAuth),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Widzimy ekran logowania
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(MainNavigationScreen), findsNothing);

      // Logujemy się
      await tester.enterText(find.byKey(const Key('login_email_field')), 'student@uczelnia.pl');
      await tester.enterText(find.byKey(const Key('login_password_field')), 'bezpiecznehaslo');
      await tester.tap(find.byKey(const Key('login_button')));
      await tester.pump();
      await pumpUntilStoreReady(tester, store);

      // AuthGate powinien przełączyć na MainNavigationScreen
      expect(find.byType(MainNavigationScreen), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
    });

    testWidgets('AuthGate przy ponownym logowaniu na to samo konto przywraca zapisane zestawy po wylogowaniu', (tester) async {
      final fakeAuth = FakeAuthService();
      final store = FlashcardStore();

      await tester.pumpWidget(
        FlashcardProvider(
          store: store,
          child: MaterialApp(
            home: AuthGate(authService: fakeAuth),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Logowanie na konto użytkownika
      await tester.enterText(find.byKey(const Key('login_email_field')), 'relog_widget@test.pl');
      await tester.enterText(find.byKey(const Key('login_password_field')), 'haslo1234');
      await tester.tap(find.byKey(const Key('login_button')));
      await tester.pump();
      await pumpUntilStoreReady(tester, store);

      expect(find.byType(MainNavigationScreen), findsOneWidget);
      final initialCount = store.totalSets;

      // 2. Dodanie nowego zestawu w aplikacji
      final customSet = FlashcardSet(
        id: 'relog_widget_set',
        name: 'Zestaw Relog Widget',
        description: 'Test SQLite UI',
        color: const Color(0xFF4F46E5),
        icon: Icons.code_rounded,
        cards: [
          Flashcard(id: 'c_relog', question: 'Dart', answer: 'Język Fluttera'),
        ],
      );
      await tester.runAsync(() async {
        await store.addSet(customSet);
        await store.flush();
      });
      await tester.pumpAndSettle();

      expect(store.totalSets, equals(initialCount + 1));
      expect(store.getSetById('relog_widget_set'), isNotNull);

      // 3. Wylogowanie przez interfejs AccountScreen
      await fakeAuth.signOut();
      store.clearUserData();
      await tester.pumpAndSettle();

      // Powrót do ekranu logowania i pusta pamięć RAM
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(MainNavigationScreen), findsNothing);
      expect(store.sets, isEmpty);

      // 4. Ponowne logowanie na TO SAMO KONTO
      await tester.enterText(find.byKey(const Key('login_email_field')), 'relog_widget@test.pl');
      await tester.enterText(find.byKey(const Key('login_password_field')), 'haslo1234');
      await tester.tap(find.byKey(const Key('login_button')));
      await tester.pump();
      await pumpUntilStoreReady(tester, store);

      // 5. AuthGate wczytuje dane i przełącza do MainNavigationScreen
      expect(find.byType(MainNavigationScreen), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);

      // 6. Zestaw oraz fiszki zostały w pełni przywrócone!
      expect(store.error, isNull);
      expect(store.totalSets, equals(initialCount + 1));
      final loadedSet = store.getSetById('relog_widget_set');
      expect(loadedSet, isNotNull);
      expect(loadedSet!.name, equals('Zestaw Relog Widget'));
      expect(loadedSet.cards.first.question, equals('Dart'));
      expect(loadedSet.cards.first.answer, equals('Język Fluttera'));

      // 7. Przełączenie na drugie konto B i powrót na konto A
      await fakeAuth.signOut();
      store.clearUserData();
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('login_email_field')), 'konto_b@test.pl');
      await tester.enterText(find.byKey(const Key('login_password_field')), 'haslo5678');
      await tester.tap(find.byKey(const Key('login_button')));
      await tester.pump();
      await pumpUntilStoreReady(tester, store);

      expect(store.error, isNull);
      expect(store.totalSets, equals(5));
      expect(store.getSetById('relog_widget_set'), isNull);

      // Powrót na konto A
      await fakeAuth.signOut();
      store.clearUserData();
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('login_email_field')), 'relog_widget@test.pl');
      await tester.enterText(find.byKey(const Key('login_password_field')), 'haslo1234');
      await tester.tap(find.byKey(const Key('login_button')));
      await tester.pump();
      await pumpUntilStoreReady(tester, store);

      expect(store.error, isNull);
      expect(store.totalSets, equals(initialCount + 1));
      expect(store.getSetById('relog_widget_set'), isNotNull);
    });
  });
}
