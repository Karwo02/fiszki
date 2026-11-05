import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flashlearn/data/flashcard_store.dart';
import 'package:flashlearn/models/flashcard.dart';
import 'package:flashlearn/models/flashcard_set.dart';
import 'package:flashlearn/models/study_session_result.dart';

void main() {
  group('FlashcardStore & Modele – Testy jednostkowe logiki biznesowej', () {
    late FlashcardStore store;

    setUp(() {
      store = FlashcardStore();
    });

    test('Domyślny magazyn zawiera 5 zestawów demonstracyjnych', () {
      expect(store.totalSets, equals(5));
      expect(store.sets.length, equals(5));
      expect(store.totalCards, greaterThan(0));
    });

    test('Dodawanie nowego zestawu aktualizuje listę i łączną liczbę zestawów', () {
      final initialCount = store.totalSets;
      final newSet = FlashcardSet(
        id: 'test_set_1',
        name: 'Testowy Zestaw',
        description: 'Opis zestawu testowego',
        category: FlashcardCategory.it,
        color: const Color(0xFF4F46E5),
        icon: Icons.code_rounded,
      );

      store.addSet(newSet);

      expect(store.totalSets, equals(initialCount + 1));
      expect(store.getSetById('test_set_1'), isNotNull);
      expect(store.getSetById('test_set_1')!.name, equals('Testowy Zestaw'));
    });

    test('Aktualizacja zestawu modyfikuje jego dane w pamięci', () {
      final set = store.sets.first;
      final updated = set.copyWith(name: 'Zaktualizowana Nazwa');

      store.updateSet(updated);

      expect(store.getSetById(set.id)!.name, equals('Zaktualizowana Nazwa'));
    });

    test('Usuwanie zestawu usuwa go wraz z jego fiszkami z pamięci', () {
      final set = store.sets.first;
      final initialTotalSets = store.totalSets;
      final initialTotalCards = store.totalCards;
      final setCardCount = set.totalCards;

      store.deleteSet(set.id);

      expect(store.totalSets, equals(initialTotalSets - 1));
      expect(store.totalCards, equals(initialTotalCards - setCardCount));
      expect(store.getSetById(set.id), isNull);
    });

    test('Dodawanie nowej fiszki zwiększa liczbę fiszek w zestawie i w całym magazynie', () {
      final set = store.sets.first;
      final initialSetCards = set.totalCards;
      final initialTotalCards = store.totalCards;

      final newCard = Flashcard(
        id: 'new_card_99',
        question: 'Pytanie testowe?',
        answer: 'Odpowiedź testowa.',
        isMastered: false,
      );

      store.addCard(set.id, newCard);

      expect(set.totalCards, equals(initialSetCards + 1));
      expect(store.totalCards, equals(initialTotalCards + 1));
    });

    test('Przełączanie opanowania fiszki przelicza statystyki zestawu i globalne', () {
      final set = store.sets.first;
      final card = set.cards.first;
      final initialMastered = card.isMastered;
      final initialTotalMastered = store.totalMastered;

      store.toggleCardMastery(set.id, card.id);

      expect(card.isMastered, equals(!initialMastered));
      if (!initialMastered) {
        expect(store.totalMastered, equals(initialTotalMastered + 1));
      } else {
        expect(store.totalMastered, equals(initialTotalMastered - 1));
      }
    });

    test('Rejestracja wyniku sesji nauki zapisuje wynik i aktualizuje statusy fiszek', () {
      final set = store.sets.first;
      final card1 = set.cards[0];
      final card2 = set.cards[1];

      final sessionResult = StudySessionResult(
        setId: set.id,
        setName: set.name,
        totalReviewed: 2,
        masteredCount: 1,
        repeatedCount: 1,
        completedAt: DateTime.now(),
      );

      store.recordSessionResult(
        sessionResult,
        {
          card1.id: true,
          card2.id: false,
        },
      );

      expect(store.lastSessionResult, isNotNull);
      expect(store.lastSessionResult!.masteredCount, equals(1));
      expect(store.lastSessionResult!.repeatedCount, equals(1));
      expect(card1.isMastered, isTrue);
      expect(card2.isMastered, isFalse);
    });
  });
}

