import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:flashlearn/data/database/app_database.dart';
import 'package:flashlearn/data/database/flashcard_repository.dart';
import 'package:flashlearn/data/database/study_session_repository.dart';
import 'package:flashlearn/data/flashcard_store.dart';
import 'package:flashlearn/models/flashcard.dart';
import 'package:flashlearn/models/flashcard_set.dart';
import 'package:flashlearn/models/study_session_result.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  tearDown(() async {
    await AppDatabase.instance.close();
  });

  group('FlashcardStore & SQLite – Globalny stan i synchronizacja danych', () {
    late FlashcardRepository flashcardRepo;
    late StudySessionRepository sessionRepo;
    late FlashcardStore store;

    setUp(() async {
      await AppDatabase.instance.deleteDatabase();
      flashcardRepo = FlashcardRepository();
      sessionRepo = StudySessionRepository();
      store = FlashcardStore(
        flashcardRepository: flashcardRepo,
        studySessionRepository: sessionRepo,
      );
    });

    test('loadUserData zasiewa zestawy demonstracyjne w SQLite tylko raz dla nowego konta', () async {
      const uid = 'user_new_store';

      expect(store.currentUserUid, isNull);

      await store.loadUserData(uid, email: 'new@flashlearn.pl');

      expect(store.currentUserUid, equals(uid));
      expect(store.sets.length, equals(5));
      expect(store.totalCards, greaterThan(0));

      // Sprawdzamy czy w SQLite rzeczywiście są zapisane
      final setsInDb = await flashcardRepo.getSetsForUser(uid);
      expect(setsInDb.length, equals(5));

      // Usuwamy jeden zestaw przez store
      final removedSetId = store.sets.first.id;
      await store.deleteSet(removedSetId);
      expect(store.sets.length, equals(4));

      // Ponowne załadowanie danych tego samego konta NIE przywraca usuniętego zestawu
      await store.loadUserData(uid, email: 'new@flashlearn.pl');
      expect(store.sets.length, equals(4));
      expect(store.getSetById(removedSetId), isNull);
    });

    test('Dodawanie, edycja i usuwanie zestawu aktualizuje SQLite i pamięć', () async {
      const uid = 'user_store_crud';
      await store.loadUserData(uid);

      final initialSets = store.totalSets;
      final newSet = FlashcardSet(
        id: 'store_new_set',
        name: 'Własny zestaw',
        description: 'Opis',
        color: const Color(0xFF4F46E5),
        icon: Icons.code_rounded,
        cards: [
          Flashcard(id: 'c1', question: 'P1', answer: 'O1'),
        ],
      );

      // Add
      await store.addSet(newSet);
      expect(store.totalSets, equals(initialSets + 1));
      expect(store.getSetById('store_new_set'), isNotNull);

      // Verify in SQLite
      var inDb = await flashcardRepo.getSetById('store_new_set');
      expect(inDb, isNotNull);
      expect(inDb?.cards.length, equals(1));

      // Update
      final updated = newSet.copyWith(name: 'Zmieniona nazwa');
      await store.updateSet(updated);
      expect(store.getSetById('store_new_set')?.name, equals('Zmieniona nazwa'));

      inDb = await flashcardRepo.getSetById('store_new_set');
      expect(inDb?.name, equals('Zmieniona nazwa'));

      // Delete
      await store.deleteSet('store_new_set');
      expect(store.getSetById('store_new_set'), isNull);

      inDb = await flashcardRepo.getSetById('store_new_set');
      expect(inDb, isNull);
    });

    test('Dodawanie i przełączanie opanowania fiszki aktualizuje SQLite', () async {
      const uid = 'user_cards_store';
      await store.loadUserData(uid);

      final set = store.sets.first;
      final initialCount = set.totalCards;

      final card = Flashcard(
        id: 'new_card_store',
        question: 'Pytanie store?',
        answer: 'Odpowiedź store',
        isMastered: false,
      );

      await store.addCard(set.id, card);
      expect(set.totalCards, equals(initialCount + 1));

      // Toggle mastery
      await store.toggleCardMastery(set.id, 'new_card_store');
      expect(set.cards.firstWhere((c) => c.id == 'new_card_store').isMastered, isTrue);

      // Verify in SQLite
      final inDb = await flashcardRepo.getSetById(set.id);
      final cardInDb = inDb?.cards.firstWhere((c) => c.id == 'new_card_store');
      expect(cardInDb?.isMastered, isTrue);
    });

    test('Rejestracja sesji nauki utrwala wynik i stan opanowania w SQLite', () async {
      const uid = 'user_session_store';
      await store.loadUserData(uid);

      final set = store.sets.first;
      final card1 = set.cards[0];
      final card2 = set.cards[1];

      final session = StudySessionResult(
        id: 'store_sess_1',
        setId: set.id,
        setName: set.name,
        totalReviewed: 2,
        masteredCount: 2,
        repeatedCount: 0,
        completedAt: DateTime.now(),
      );

      await store.recordSessionResult(session, {
        card1.id: true,
        card2.id: true,
      });

      expect(store.lastSessionResult?.id, equals('store_sess_1'));
      expect(card1.isMastered, isTrue);
      expect(card2.isMastered, isTrue);

      // Verify in SQLite
      final lastInDb = await sessionRepo.getLastSessionForUser(uid);
      expect(lastInDb?.id, equals('store_sess_1'));
      expect(lastInDb?.scorePercentRounded, equals(100));
    });

    test('Wylogowanie czyści dane z pamięci, a przełączenie kont izoluje dane', () async {
      const userA = 'user_alpha';
      const userB = 'user_beta';

      // User A tworzy zestaw
      await store.loadUserData(userA, email: 'alpha@test.pl');
      await store.addSet(FlashcardSet(
        id: 'alpha_unique_set',
        name: 'Zestaw Alpha',
        description: '',
        color: const Color(0xFF4F46E5),
        icon: Icons.school_rounded,
      ));
      expect(store.getSetById('alpha_unique_set'), isNotNull);

      // Wylogowanie User A
      store.clearUserData();
      expect(store.sets.isEmpty, isTrue);
      expect(store.currentUserUid, isNull);
      expect(store.totalSets, equals(0));

      // User B loguje się
      await store.loadUserData(userB, email: 'beta@test.pl');
      // User B nie może widzieć zestawu Alpha!
      expect(store.getSetById('alpha_unique_set'), isNull);

      // User B wylogowuje się i User A loguje się ponownie
      store.clearUserData();
      await store.loadUserData(userA, email: 'alpha@test.pl');
      // User A znów widzi swój zestaw
      expect(store.getSetById('alpha_unique_set'), isNotNull);
      expect(store.getSetById('alpha_unique_set')!.name, equals('Zestaw Alpha'));
    });
  });
}
