import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:flashlearn/data/database/app_database.dart';
import 'package:flashlearn/data/database/flashcard_repository.dart';
import 'package:flashlearn/data/database/study_session_repository.dart';
import 'package:flashlearn/models/flashcard.dart';
import 'package:flashlearn/models/flashcard_set.dart';
import 'package:flashlearn/models/study_session_result.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    AppDatabase.setDatabaseNameForTesting('test_app_database.db');
  });

  tearDown(() async {
    await AppDatabase.instance.close();
  });

  group('SQLite – Testy bazy danych i repozytoriów FlashLearn', () {
    late FlashcardRepository flashcardRepo;
    late StudySessionRepository sessionRepo;

    setUp(() async {
      await AppDatabase.instance.deleteDatabase();
      flashcardRepo = FlashcardRepository();
      sessionRepo = StudySessionRepository();
    });

    test('Tworzenie użytkownika i sprawdzanie flagi inicjalizacji', () async {
      const uid = 'user_test_1';
      expect(await flashcardRepo.isUserInitialized(uid), isFalse);

      await flashcardRepo.ensureUser(uid, email: 'test1@flashlearn.pl');
      expect(await flashcardRepo.isUserInitialized(uid), isFalse);

      await flashcardRepo.setUserInitialized(uid);
      expect(await flashcardRepo.isUserInitialized(uid), isTrue);
    });

    test('Operacje CRUD na zestawach fiszek', () async {
      const uid = 'user_crud_1';
      await flashcardRepo.ensureUser(uid, email: 'crud@flashlearn.pl');

      final set1 = FlashcardSet(
        id: 'set_1',
        name: 'Hiszpański A1',
        description: 'Podstawowe zwroty hiszpańskie',
        category: FlashcardCategory.languages,
        color: const Color(0xFF4F46E5),
        icon: Icons.translate_rounded,
        cards: [
          Flashcard(id: 'c1', question: 'Hola', answer: 'Cześć', isMastered: false),
          Flashcard(id: 'c2', question: 'Gracias', answer: 'Dziękuję', isMastered: true),
        ],
      );

      // Create
      await flashcardRepo.insertSet(set1, uid);

      // Read
      var userSets = await flashcardRepo.getSetsForUser(uid);
      expect(userSets.length, equals(1));
      expect(userSets.first.id, equals('set_1'));
      expect(userSets.first.name, equals('Hiszpański A1'));
      expect(userSets.first.cards.length, equals(2));
      expect(userSets.first.cards.first.question, equals('Hola'));
      expect(userSets.first.cards.last.isMastered, isTrue);

      // Update
      final updatedSet = set1.copyWith(name: 'Hiszpański A1 – Rozszerzony');
      await flashcardRepo.updateSet(updatedSet);

      final fetchedUpdated = await flashcardRepo.getSetById('set_1');
      expect(fetchedUpdated?.name, equals('Hiszpański A1 – Rozszerzony'));

      // Delete
      await flashcardRepo.deleteSet('set_1');
      userSets = await flashcardRepo.getSetsForUser(uid);
      expect(userSets.isEmpty, isTrue);
    });

    test('Kaskadowe usuwanie fiszek po usunięciu zestawu', () async {
      const uid = 'user_cascade_1';
      await flashcardRepo.ensureUser(uid);

      final set = FlashcardSet(
        id: 'cascade_set',
        name: 'Do usunięcia',
        description: '',
        color: const Color(0xFF059669),
        icon: Icons.school_rounded,
        cards: [
          Flashcard(id: 'card_to_delete_1', question: 'Q1', answer: 'A1'),
          Flashcard(id: 'card_to_delete_2', question: 'Q2', answer: 'A2'),
        ],
      );

      await flashcardRepo.insertSet(set, uid);

      final db = await AppDatabase.instance.database;
      var cardsInDb = await db.query('flashcards', where: 'set_id = ?', whereArgs: ['cascade_set']);
      expect(cardsInDb.length, equals(2));

      // Usuwamy zestaw
      await flashcardRepo.deleteSet('cascade_set');

      cardsInDb = await db.query('flashcards', where: 'set_id = ?', whereArgs: ['cascade_set']);
      expect(cardsInDb.isEmpty, isTrue, reason: 'Fiszki powinny zostać kaskadowo usunięte');
    });

    test('Operacje CRUD na pojedynczych fiszkach', () async {
      const uid = 'user_cards_1';
      await flashcardRepo.ensureUser(uid);

      final set = FlashcardSet(
        id: 'single_cards_set',
        name: 'Zestaw testowy',
        description: '',
        color: const Color(0xFFDC2626),
        icon: Icons.code_rounded,
      );
      await flashcardRepo.insertSet(set, uid);

      // Insert card
      final card1 = Flashcard(id: 'single_c1', question: 'Co to CPU?', answer: 'Procesor');
      await flashcardRepo.insertCard('single_cards_set', card1);

      var fetchedSet = await flashcardRepo.getSetById('single_cards_set');
      expect(fetchedSet?.cards.length, equals(1));
      expect(fetchedSet?.cards.first.question, equals('Co to CPU?'));

      // Update card
      final updatedCard = card1.copyWith(answer: 'Central Processing Unit');
      await flashcardRepo.updateCard(updatedCard);

      fetchedSet = await flashcardRepo.getSetById('single_cards_set');
      expect(fetchedSet?.cards.first.answer, equals('Central Processing Unit'));

      // Update mastery
      await flashcardRepo.updateCardMastery('single_c1', true);
      fetchedSet = await flashcardRepo.getSetById('single_cards_set');
      expect(fetchedSet?.cards.first.isMastered, isTrue);

      // Delete card
      await flashcardRepo.deleteCard('single_c1');
      fetchedSet = await flashcardRepo.getSetById('single_cards_set');
      expect(fetchedSet?.cards.isEmpty, isTrue);
    });

    test('Zapisywanie i odczytywanie wyników sesji nauki', () async {
      const uid = 'user_sessions_1';
      await flashcardRepo.ensureUser(uid);

      final now = DateTime.now();
      final session = StudySessionResult(
        id: 'session_1',
        setId: 'set_xyz',
        setName: 'Matematyka',
        totalReviewed: 10,
        masteredCount: 8,
        repeatedCount: 2,
        completedAt: now,
      );

      await sessionRepo.insertSession(session, uid);

      final sessions = await sessionRepo.getSessionsForUser(uid);
      expect(sessions.length, equals(1));
      expect(sessions.first.setName, equals('Matematyka'));
      expect(sessions.first.totalReviewed, equals(10));
      expect(sessions.first.masteredCount, equals(8));
      expect(sessions.first.repeatedCount, equals(2));
      expect(sessions.first.scorePercentRounded, equals(80));

      final last = await sessionRepo.getLastSessionForUser(uid);
      expect(last?.id, equals('session_1'));
    });

    test('Rozdzielenie danych użytkowników (Izolacja danych na podstawie UID)', () async {
      const userA = 'uid_alice';
      const userB = 'uid_bob';

      await flashcardRepo.ensureUser(userA, email: 'alice@test.pl');
      await flashcardRepo.ensureUser(userB, email: 'bob@test.pl');

      final setA = FlashcardSet(
        id: 'alice_set',
        name: 'Zestaw Alice',
        description: 'Poufne fiszki Alice',
        color: const Color(0xFF4F46E5),
        icon: Icons.translate_rounded,
      );

      final setB = FlashcardSet(
        id: 'bob_set',
        name: 'Zestaw Boba',
        description: 'Fiszki Boba',
        color: const Color(0xFF059669),
        icon: Icons.code_rounded,
      );

      await flashcardRepo.insertSet(setA, userA);
      await flashcardRepo.insertSet(setB, userB);

      // Alice widzi TYLKO swój zestaw
      final aliceSets = await flashcardRepo.getSetsForUser(userA);
      expect(aliceSets.length, equals(1));
      expect(aliceSets.first.id, equals('alice_set'));
      expect(aliceSets.any((s) => s.id == 'bob_set'), isFalse);

      // Bob widzi TYLKO swój zestaw
      final bobSets = await flashcardRepo.getSetsForUser(userB);
      expect(bobSets.length, equals(1));
      expect(bobSets.first.id, equals('bob_set'));
      expect(bobSets.any((s) => s.id == 'alice_set'), isFalse);
    });

    test('Zachowanie historii sesji po usunięciu zestawu (ON DELETE SET NULL)', () async {
      const uid = 'user_set_null';
      await flashcardRepo.ensureUser(uid);

      final set = FlashcardSet(
        id: 'set_to_delete_history',
        name: 'Historia sesji',
        description: '',
        color: const Color(0xFF0891B2),
        icon: Icons.history_edu_rounded,
      );
      await flashcardRepo.insertSet(set, uid);

      final session = StudySessionResult(
        id: 'session_keep_history',
        setId: 'set_to_delete_history',
        setName: 'Historia sesji',
        totalReviewed: 5,
        masteredCount: 5,
        repeatedCount: 0,
        completedAt: DateTime.now(),
      );
      await sessionRepo.insertSession(session, uid);

      // Usuwamy zestaw
      await flashcardRepo.deleteSet('set_to_delete_history');

      // Sesja nauki powinna nadal istnieć, ale set_id powinien zostać zaktualizowany na null
      final sessions = await sessionRepo.getSessionsForUser(uid);
      expect(sessions.length, equals(1));
      expect(sessions.first.setName, equals('Historia sesji'));
      expect(sessions.first.setId, isEmpty);
    });

    test('Podstawowa obsługa migracji schematu bazy danych (onUpgrade)', () async {
      final db = await AppDatabase.instance.database;
      final version = await db.getVersion();
      expect(version, equals(1));
    });
  });
}
