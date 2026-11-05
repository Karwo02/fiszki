import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flashlearn/app/app.dart';
import 'package:flashlearn/data/flashcard_store.dart';
import 'package:flashlearn/features/navigation/presentation/main_navigation_screen.dart';
import 'package:flashlearn/features/sets/presentation/set_detail_screen.dart';
import 'package:flashlearn/features/sets/presentation/set_form_screen.dart';
import 'package:flashlearn/features/study/presentation/study_screen.dart';
import 'package:flashlearn/features/study/presentation/study_summary_screen.dart';
import 'package:flashlearn/models/study_session_result.dart';

void main() {
  group('FlashLearn – Testy Etapu 2 (Interfejs i Przepływy Użytkownika)', () {
    late FlashcardStore store;

    setUp(() {
      store = FlashcardStore();
    });

    testWidgets('1. Aplikacja uruchamia się poprawnie z 3 zakładkami dolnej nawigacji',
        (WidgetTester tester) async {
      await tester.pumpWidget(FlashLearnApp(store: store));
      await tester.pumpAndSettle();

      expect(find.byType(MaterialApp), findsOneWidget);
      expect(find.byType(MainNavigationScreen), findsOneWidget);

      final navBar = find.byType(NavigationBar);
      expect(navBar, findsOneWidget);
      expect(find.descendant(of: navBar, matching: find.text('Start')), findsOneWidget);
      expect(find.descendant(of: navBar, matching: find.text('Zestawy')), findsOneWidget);
      expect(find.descendant(of: navBar, matching: find.text('Statystyki')), findsOneWidget);
    });

    testWidgets('2. Ekran główny wyświetla powitanie, statystyki i sekcje',
        (WidgetTester tester) async {
      await tester.pumpWidget(FlashLearnApp(store: store));
      await tester.pumpAndSettle();

      expect(find.text('FlashLearn'), findsAtLeast(1));
      expect(find.text('Witaj w FlashLearn!'), findsOneWidget);
      expect(find.text('Ucz się skuteczniej dzięki własnym fiszkom.'), findsOneWidget);
      expect(find.text('Fiszki'), findsAtLeast(1));
      expect(find.text('Opanowane'), findsAtLeast(1));
      expect(find.text('Kontynuuj naukę'), findsOneWidget);
      expect(find.text('Rozpocznij naukę'), findsAtLeast(1));
    });

    testWidgets('3. Przełączanie między zakładkami w dolnej nawigacji',
        (WidgetTester tester) async {
      await tester.pumpWidget(FlashLearnApp(store: store));
      await tester.pumpAndSettle();

      // Przejdź do zakładki Zestawy
      final setsTab = find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Zestawy'),
      );
      await tester.tap(setsTab);
      await tester.pumpAndSettle();

      expect(find.text('Moje zestawy'), findsAtLeast(1));
      expect(find.text('Nowy zestaw'), findsOneWidget);

      // Przejdź do zakładki Statystyki
      final statsTab = find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Statystyki'),
      );
      await tester.tap(statsTab);
      await tester.pumpAndSettle();

      expect(find.text('Twój postęp'), findsOneWidget);
      expect(find.text('Postęp wg zestawów'), findsOneWidget);
    });

    testWidgets('4. Wyszukiwarka na ekranie Zestawy filtruje elementy w czasie rzeczywistym',
        (WidgetTester tester) async {
      await tester.pumpWidget(FlashLearnApp(store: store));
      await tester.pumpAndSettle();

      // Otwórz zakładkę Zestawy
      final setsTab = find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Zestawy'),
      );
      await tester.tap(setsTab);
      await tester.pumpAndSettle();

      // Wpisz w wyszukiwarkę frazę „Historia”
      final searchField = find.byType(TextField);
      expect(searchField, findsOneWidget);
      await tester.enterText(searchField, 'Historia');
      await tester.pumpAndSettle();

      expect(find.text('Historia Polski'), findsOneWidget);
      expect(find.text('Matematyka – Wzory'), findsNothing);

      // Wpisz frazę nieistniejącą, aby sprawdzić stan pusty
      await tester.enterText(searchField, 'NieistniejącyZestawXYZ');
      await tester.pumpAndSettle();

      expect(find.text('Brak wyników wyszukiwania'), findsOneWidget);
      expect(find.text('Wyczyść filtry'), findsOneWidget);
    });

    testWidgets('5. Formularz tworzenia zestawu waliduje puste pole nazwy',
        (WidgetTester tester) async {
      await tester.pumpWidget(FlashLearnApp(store: store));
      await tester.pumpAndSettle();

      // Otwórz formularz dodawania zestawu z ekranu głównego
      final addSetButton = find.text('Dodaj nowy zestaw');
      await tester.scrollUntilVisible(
        addSetButton,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(addSetButton);
      await tester.pumpAndSettle();

      expect(find.byType(SetFormScreen), findsOneWidget);
      expect(find.text('Nowy zestaw'), findsOneWidget);

      // Kliknij „Utwórz zestaw” bez wpisania nazwy
      await tester.tap(find.widgetWithText(ElevatedButton, 'Utwórz zestaw'));
      await tester.pumpAndSettle();

      expect(find.text('Nazwa zestawu jest wymagana.'), findsOneWidget);
    });

    testWidgets('6. Dodanie nowego zestawu powiększa listę i statystyki',
        (WidgetTester tester) async {
      await tester.pumpWidget(FlashLearnApp(store: store));
      await tester.pumpAndSettle();

      final initialSetsCount = store.totalSets;

      // Otwórz formularz zestawu
      final addSetButton = find.text('Dodaj nowy zestaw');
      await tester.scrollUntilVisible(
        addSetButton,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(addSetButton);
      await tester.pumpAndSettle();

      // Wypełnij formularz
      final nameField = find.byType(TextFormField).first;
      await tester.enterText(nameField, 'Biologia Molekularna');

      await tester.tap(find.widgetWithText(ElevatedButton, 'Utwórz zestaw'));
      await tester.pumpAndSettle();

      expect(store.totalSets, equals(initialSetsCount + 1));
      expect(find.text('Biologia Molekularna'), findsAtLeast(1));
    });

    testWidgets('7. Kliknięcie zestawu otwiera ekran jego szczegółów',
        (WidgetTester tester) async {
      await tester.pumpWidget(FlashLearnApp(store: store));
      await tester.pumpAndSettle();

      // Otwórz pierwszy zestaw z listy
      final firstSetTitle = find.text('Angielski – Poziom B2');
      await tester.tap(firstSetTitle);
      await tester.pumpAndSettle();

      expect(find.byType(SetDetailScreen), findsOneWidget);
      expect(find.text('Fiszki w zestawie (6)'), findsOneWidget);
      expect(find.text('Dodaj fiszkę'), findsOneWidget);
    });

    testWidgets('8. Rozwinięcie odpowiedzi na liście fiszek',
        (WidgetTester tester) async {
      await tester.pumpWidget(FlashLearnApp(store: store));
      await tester.pumpAndSettle();

      // Wejdź do szczegółów zestawu
      await tester.tap(find.text('Angielski – Poziom B2'));
      await tester.pumpAndSettle();

      // Kliknij „Pokaż odpowiedź” na pierwszej fiszce
      final showAnswerBtn = find.text('Pokaż odpowiedź').first;
      await tester.tap(showAnswerBtn);
      await tester.pumpAndSettle();

      expect(find.textContaining('Trafić w samo sedno'), findsOneWidget);
      expect(find.text('Ukryj'), findsOneWidget);
    });

    testWidgets('9. Pełny przebieg sesji nauki i wyświetlenie podsumowania',
        (WidgetTester tester) async {
      final testSet = store.sets.first;
      
      await tester.pumpWidget(FlashLearnApp(store: store));
      await tester.pumpAndSettle();

      // Otwórz szczegóły zestawu
      await tester.tap(find.text(testSet.name));
      await tester.pumpAndSettle();

      // Kliknij „Rozpocznij naukę”
      await tester.tap(find.widgetWithText(ElevatedButton, 'Rozpocznij naukę'));
      await tester.pumpAndSettle();

      expect(find.byType(StudyScreen), findsOneWidget);
      expect(find.text('PYTANIE'), findsOneWidget);

      // Krok 1: Odsłoń odpowiedź pierwszej fiszki
      await tester.tap(find.text('Pokaż odpowiedź'));
      await tester.pumpAndSettle();

      expect(find.text('ODPOWIEDŹ'), findsOneWidget);
      expect(find.text('Umiem'), findsOneWidget);
      expect(find.text('Powtórz'), findsOneWidget);

      // Oceń pierwszą fiszkę jako „Umiem”
      await tester.tap(find.text('Umiem'));
      await tester.pumpAndSettle();

      // Krok 2: Druga fiszka
      await tester.tap(find.text('Pokaż odpowiedź'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Powtórz'));
      await tester.pumpAndSettle();

      // Dokończ pozostałe fiszki z zestawu
      while (find.byType(StudyScreen).evaluate().isNotEmpty) {
        await tester.tap(find.text('Pokaż odpowiedź'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Umiem'));
        await tester.pumpAndSettle();
      }

      // Po zakończeniu powinien pojawić się ekran podsumowania sesji
      expect(find.byType(StudySummaryScreen), findsOneWidget);
      expect(find.text('Podsumowanie sesji'), findsOneWidget);
      expect(find.text('Powtórz sesję'), findsOneWidget);
      expect(find.text('Wróć do zestawu'), findsOneWidget);
    });

    testWidgets('10. Ekran Statystyki odzwierciedla wynik ostatniej sesji nauki',
        (WidgetTester tester) async {
      // Rejestrujemy ukończoną sesję nauki w magazynie
      final set = store.sets.first;
      store.recordSessionResult(
        StudySessionResult(
          setId: set.id,
          setName: set.name,
          totalReviewed: 6,
          masteredCount: 5,
          repeatedCount: 1,
          completedAt: DateTime.now(),
        ),
        {},
      );

      await tester.pumpWidget(FlashLearnApp(store: store));
      await tester.pumpAndSettle();

      // Otwórz zakładkę Statystyki
      final statsTab = find.descendant(
        of: find.byType(NavigationBar),
        matching: find.text('Statystyki'),
      );
      await tester.tap(statsTab);
      await tester.pumpAndSettle();

      expect(find.text('Ostatnia sesja nauki'), findsOneWidget);
      expect(find.text(set.name), findsAtLeast(1));
      expect(find.text('Umiem: 5'), findsOneWidget);
      expect(find.text('Do powtórzenia: 1'), findsOneWidget);
    });
  });
}
