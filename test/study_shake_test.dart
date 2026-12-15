import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flashlearn/data/flashcard_provider.dart';
import 'package:flashlearn/data/flashcard_store.dart';
import 'package:flashlearn/features/study/presentation/study_screen.dart';
import 'package:flashlearn/features/study/presentation/study_summary_screen.dart';
import 'package:flashlearn/models/flashcard.dart';
import 'package:flashlearn/models/flashcard_set.dart';
import 'package:flashlearn/services/shake_detector.dart';

void main() {
  group('StudyScreen – Akcelerometr, potrząśnięcie i tasowanie fiszek (Etap 5)', () {
    late FlashcardSet testSet;
    late FlashcardStore store;

    setUp(() {
      testSet = FlashcardSet(
        id: 'shake_set_1',
        name: 'Zestaw do tasowania',
        description: 'Test sensora',
        color: const Color(0xFF4F46E5),
        icon: Icons.school_rounded,
        cards: [
          Flashcard(id: 'c1', question: 'Pytanie 1', answer: 'Odpowiedź 1', isMastered: true),
          Flashcard(id: 'c2', question: 'Pytanie 2', answer: 'Odpowiedź 2', isMastered: false),
          Flashcard(id: 'c3', question: 'Pytanie 3', answer: 'Odpowiedź 3', isMastered: false),
          Flashcard(id: 'c4', question: 'Pytanie 4', answer: 'Odpowiedź 4', isMastered: true),
          Flashcard(id: 'c5', question: 'Pytanie 5', answer: 'Odpowiedź 5', isMastered: false),
        ],
      );
      store = FlashcardStore(initialSets: [testSet]);
    });

    Widget buildStudyWidget({
      Stream<AccelerationSample> Function()? streamFactory,
      bool initialShakeEnabled = true,
    }) {
      return FlashcardProvider(
        store: store,
        child: MaterialApp(
          home: StudyScreen(
            setId: testSet.id,
            sensorStreamFactory: streamFactory,
            initialShakeEnabled: initialShakeEnabled,
          ),
        ),
      );
    }

    Future<void> emitShake(StreamController<AccelerationSample> controller, DateTime t) async {
      controller.add(AccelerationSample(x: 14.0, y: 2.0, z: 0.0, timestamp: t));
      controller.add(
        AccelerationSample(
          x: -14.0,
          y: 2.0,
          z: 0.0,
          timestamp: t.add(const Duration(milliseconds: 160)),
        ),
      );
    }

    testWidgets('Wyświetla podpowiedź o potrząśnięciu, ikonę i przycisk ręcznego tasowania', (tester) async {
      final controller = StreamController<AccelerationSample>.broadcast();
      addTearDown(controller.close);

      await tester.pumpWidget(buildStudyWidget(streamFactory: () => controller.stream));
      await tester.pumpAndSettle();

      expect(find.text('Potrząśnij telefonem, aby przetasować fiszki'), findsOneWidget);
      expect(find.byIcon(Icons.shuffle_rounded), findsWidgets);
      expect(find.byKey(const Key('manual_shuffle_button')), findsOneWidget);
      expect(find.text('Przetasuj fiszki'), findsOneWidget);
    });

    testWidgets('Potrząśnięcie tasuje wyłącznie pozostałe fiszki bez zmiany bieżącej, postępu i magazynu', (tester) async {
      final controller = StreamController<AccelerationSample>.broadcast();
      addTearDown(controller.close);

      await tester.pumpWidget(buildStudyWidget(streamFactory: () => controller.stream));
      await tester.pumpAndSettle();

      // Oceniamy 1. fiszkę („Pytanie 1”) jako „Umiem”
      await tester.tap(find.text('Pokaż odpowiedź'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Umiem'));
      await tester.pumpAndSettle();

      // Aktualna fiszka to „Pytanie 2” (indeks 1, postęp 2 / 5)
      expect(find.text('2 / 5'), findsOneWidget);
      expect(find.text('Pytanie 2'), findsOneWidget);

      // Symulujemy potrząśnięcie urządzeniem.
      // Pierwsze pump() dostarcza asynchroniczne zdarzenia strumienia;
      // kolejne klatki pozwalają wyświetlić i zakończyć animację wejścia SnackBara.
      expect(controller.hasListener, isTrue);
      await emitShake(controller, DateTime(2026, 12, 15, 14, 0, 0));
      await tester.pump();
      await tester.pumpAndSettle();

      // Komunikat odróżniający potrząśnięcie od przycisku ręcznego
      expect(
        find.text('Wykryto potrząśnięcie – fiszki zostały przetasowane'),
        findsOneWidget,
      );

      // Bieżąca fiszka i licznik postępu pozostały bez zmian
      expect(find.text('2 / 5'), findsOneWidget);
      expect(find.text('Pytanie 2'), findsOneWidget);

      // Oryginalna lista fiszek w FlashcardStore pozostała nienaruszona
      expect(
        store.getSetById(testSet.id)!.cards.map((c) => c.id).toList(),
        equals(['c1', 'c2', 'c3', 'c4', 'c5']),
      );

      // SnackBar jest pływający i może zasłaniać przycisk „Pokaż odpowiedź”.
      // W teście czas jest wirtualny: pump przesuwa go o 3 s, a pumpAndSettle
      // kończy animację znikania komunikatu (w aplikacji trwa on 2 s).
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(
        find.text('Wykryto potrząśnięcie – fiszki zostały przetasowane'),
        findsNothing,
      );

      // Przechodzimy przez wszystkie 4 pozostałe fiszki, bez nieograniczonej pętli.
      final seenAfterShake = <String>[];
      for (var i = 0; i < 4; i++) {
        expect(find.byType(StudyScreen), findsOneWidget);
        expect(find.text('${i + 2} / 5'), findsOneWidget);
        final questionFinder = find.textContaining('Pytanie ');
        expect(questionFinder, findsOneWidget);
        final textWidget = tester.widget<Text>(questionFinder);
        seenAfterShake.add(textWidget.data!);

        final showAnswer = find.text('Pokaż odpowiedź').hitTestable();
        expect(showAnswer, findsOneWidget);
        await tester.tap(showAnswer);
        await tester.pumpAndSettle();
        final mastered = find.text('Umiem').hitTestable();
        expect(mastered, findsOneWidget);
        await tester.tap(mastered);
        await tester.pumpAndSettle();
      }

      // Oceniono dokładnie pozostałe 4 fiszki (c2 pierwsza, c3/c4/c5 przetasowane bez duplikacji i pominięć)
      expect(seenAfterShake.length, equals(4));
      expect(seenAfterShake.first, equals('Pytanie 2'));
      expect(seenAfterShake, isNot(contains('Pytanie 1')));
      expect(
        seenAfterShake.toSet(),
        equals({'Pytanie 2', 'Pytanie 3', 'Pytanie 4', 'Pytanie 5'}),
      );

      // Tasowanie musi rzeczywiście zmienić kolejność, a nie tylko wyświetlić komunikat.
      expect(
        seenAfterShake.sublist(1),
        isNot(equals(['Pytanie 3', 'Pytanie 4', 'Pytanie 5'])),
        reason: 'Kolejność pozostałych fiszek musi się zmienić po potrząśnięciu.',
      );

      // Podsumowanie pokazuje poprawny wynik dla wszystkich 5 fiszek
      expect(find.byType(StudySummaryScreen), findsOneWidget);
      expect(find.text('5'), findsWidgets);
    });

    testWidgets('Ręczne tasowanie pokazuje odrębny komunikat i nie gubi fiszek', (tester) async {
      final controller = StreamController<AccelerationSample>.broadcast();
      addTearDown(controller.close);

      await tester.pumpWidget(buildStudyWidget(streamFactory: () => controller.stream));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('manual_shuffle_button')));
      await tester.pump();

      expect(find.text('Fiszki zostały przetasowane ręcznie'), findsOneWidget);
      expect(find.text('Pytanie 1'), findsOneWidget);
      expect(find.text('1 / 5'), findsOneWidget);
    });

    testWidgets('Nie tasuje gdy pozostała najwyżej 1 nieprzejrzana fiszka', (tester) async {
      final twoCardsSet = FlashcardSet(
        id: 'two_cards',
        name: 'Mały zestaw',
        description: '',
        color: const Color(0xFF059669),
        icon: Icons.code_rounded,
        cards: [
          Flashcard(id: 'a1', question: 'Q1', answer: 'A1'),
          Flashcard(id: 'a2', question: 'Q2', answer: 'A2'),
        ],
      );
      store = FlashcardStore(initialSets: [twoCardsSet]);

      final controller = StreamController<AccelerationSample>.broadcast();
      addTearDown(controller.close);

      await tester.pumpWidget(
        FlashcardProvider(
          store: store,
          child: MaterialApp(
            home: StudyScreen(
              setId: twoCardsSet.id,
              sensorStreamFactory: () => controller.stream,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Przy 2 fiszkach (1 bieżąca + 1 pozostała) przycisk jest wyłączony
      final button = tester.widget<TextButton>(find.byKey(const Key('manual_shuffle_button')));
      expect(button.onPressed, isNull);

      // Potrząśnięcie nie wykonuje niepotrzebnej operacji ani nie pokazuje komunikatu
      await emitShake(controller, DateTime(2026, 12, 15, 14, 5, 0));
      await tester.pump();

      expect(
        find.text('Wykryto potrząśnięcie – fiszki zostały przetasowane'),
        findsNothing,
      );
    });

    testWidgets('Wyłączenie funkcji potrząśnięcia w menu blokuje reakcję na akcelerometr', (tester) async {
      final controller = StreamController<AccelerationSample>.broadcast();
      addTearDown(controller.close);

      await tester.pumpWidget(buildStudyWidget(streamFactory: () => controller.stream));
      await tester.pumpAndSettle();

      // Otwieramy menu opcji i wyłączamy wykrywanie potrząśnięcia
      await tester.tap(find.byKey(const Key('study_options_menu_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu_toggle_shake')));
      await tester.pumpAndSettle();

      expect(find.text('Wykrywanie potrząśnięcia jest wyłączone'), findsOneWidget);

      // Wysyłamy potrząśnięcie – nie powinno reagować
      await emitShake(controller, DateTime(2026, 12, 15, 14, 10, 0));
      await tester.pump();

      expect(
        find.text('Wykryto potrząśnięcie – fiszki zostały przetasowane'),
        findsNothing,
      );

      // Ręczne tasowanie nadal działa
      await tester.tap(find.byKey(const Key('manual_shuffle_button')));
      await tester.pump();
      expect(find.text('Fiszki zostały przetasowane ręcznie'), findsOneWidget);
    });

    testWidgets('Zatrzymuje nasłuchiwanie sensora w tle (paused) i wznawia po powrocie (resumed)', (tester) async {
      var activeSubscriptions = 0;
      final controller = StreamController<AccelerationSample>.broadcast(
        onListen: () => activeSubscriptions++,
        onCancel: () => activeSubscriptions--,
      );
      addTearDown(controller.close);

      await tester.pumpWidget(buildStudyWidget(streamFactory: () => controller.stream));
      await tester.pumpAndSettle();

      expect(activeSubscriptions, equals(1));

      // Przejście aplikacji do tła
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(activeSubscriptions, equals(0));

      // Powrót aplikacji na pierwszy plan
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(activeSubscriptions, equals(1));

      // Opuszczenie ekranu nauki anuluje subskrypcję
      await tester.pumpWidget(const MaterialApp(home: SizedBox.shrink()));
      await tester.pumpAndSettle();
      expect(activeSubscriptions, equals(0));
    });

    testWidgets('Bezpieczna obsługa niedostępnego sensora bez awarii i z zachowaniem tasowania ręcznego', (tester) async {
      final controller = StreamController<AccelerationSample>.broadcast();
      addTearDown(controller.close);

      await tester.pumpWidget(buildStudyWidget(streamFactory: () => controller.stream));
      await tester.pumpAndSettle();

      controller.addError(Exception('NO_SENSOR'));
      await tester.pumpAndSettle();

      expect(
        find.text('Sensor niedostępny – możesz przetasować ręcznie'),
        findsOneWidget,
      );

      await tester.tap(find.byKey(const Key('manual_shuffle_button')));
      await tester.pump();
      expect(find.text('Fiszki zostały przetasowane ręcznie'), findsOneWidget);
    });
  });
}
