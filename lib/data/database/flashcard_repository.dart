import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../../models/flashcard.dart';
import '../../models/flashcard_set.dart';
import 'app_database.dart';

/// Mapowanie ikon zestawów fiszek.
class IconMapper {
  IconMapper._();

  static const List<IconData> supportedIcons = [
    Icons.translate_rounded,
    Icons.functions_rounded,
    Icons.history_edu_rounded,
    Icons.code_rounded,
    Icons.public_rounded,
    Icons.school_rounded,
    Icons.lightbulb_rounded,
    Icons.collections_bookmark_rounded,
  ];

  static int iconToCode(IconData icon) => icon.codePoint;

  static IconData codeToIcon(int code) {
    for (final icon in supportedIcons) {
      if (icon.codePoint == code) return icon;
    }
    return Icons.collections_bookmark_rounded;
  }
}

/// Repozytorium operacji CRUD na zestawach fiszek i fiszkach w SQLite.
class FlashcardRepository {
  FlashcardRepository({AppDatabase? database})
      : _appDb = database ?? AppDatabase.instance;

  final AppDatabase _appDb;

  // ── Operacje na użytkownikach ─────────────────────────────────────────

  /// Tworzy lub aktualizuje wpis użytkownika lokalnego.
  Future<void> ensureUser(String uid, {String? email}) async {
    final db = await _appDb.database;
    await db.insert(
      'users',
      {
        'uid': uid,
        'email': email,
        'created_at': DateTime.now().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// Sprawdza, czy dla danego użytkownika zainicjalizowano już dane początkowe.
  Future<bool> isUserInitialized(String uid) async {
    final db = await _appDb.database;
    final res = await db.query(
      'users',
      columns: ['is_initialized'],
      where: 'uid = ?',
      whereArgs: [uid],
    );
    if (res.isEmpty) return false;
    return (res.first['is_initialized'] as int? ?? 0) == 1;
  }

  /// Oznacza dane użytkownika jako zainicjalizowane.
  Future<void> setUserInitialized(String uid) async {
    final db = await _appDb.database;
    await db.update(
      'users',
      {'is_initialized': 1},
      where: 'uid = ?',
      whereArgs: [uid],
    );
  }

  // ── Operacje na zestawach ─────────────────────────────────────────────

  /// Pobiera wszystkie zestawy fiszek danego użytkownika z ich fiszkami.
  Future<List<FlashcardSet>> getSetsForUser(String uid) async {
    final db = await _appDb.database;

    final setMaps = await db.query(
      'flashcard_sets',
      where: 'owner_uid = ?',
      whereArgs: [uid],
      orderBy: 'created_at DESC',
    );

    final sets = <FlashcardSet>[];
    for (final setMap in setMaps) {
      final cards = await _getCardsForSet(db, setMap['id'] as String);
      sets.add(_mapToFlashcardSet(setMap, cards));
    }

    return sets;
  }

  /// Pobiera pojedynczy zestaw z fiszkami.
  Future<FlashcardSet?> getSetById(String setId) async {
    final db = await _appDb.database;

    final maps = await db.query(
      'flashcard_sets',
      where: 'id = ?',
      whereArgs: [setId],
      limit: 1,
    );

    if (maps.isEmpty) return null;

    final cards = await _getCardsForSet(db, setId);
    return _mapToFlashcardSet(maps.first, cards);
  }

  /// Dodaje nowy zestaw fiszek.
  Future<void> insertSet(FlashcardSet set, String ownerUid) async {
    final db = await _appDb.database;

    await db.transaction((txn) async {
      await txn.insert('flashcard_sets', {
        'id': set.id,
        'owner_uid': ownerUid,
        'name': set.name,
        'description': set.description,
        'category': set.category,
        'color': set.color.toARGB32(),
        'icon': IconMapper.iconToCode(set.icon),
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
        'last_studied': set.lastStudied?.toIso8601String(),
      });

      for (final card in set.cards) {
        await txn.insert('flashcards', {
          'id': card.id,
          'set_id': set.id,
          'question': card.question,
          'answer': card.answer,
          'is_mastered': card.isMastered ? 1 : 0,
          'created_at': DateTime.now().toIso8601String(),
          'updated_at': DateTime.now().toIso8601String(),
        });
      }
    });
  }

  /// Aktualizuje istniejący zestaw (bez modyfikacji fiszek).
  Future<void> updateSet(FlashcardSet set, {String? ownerUid}) async {
    final db = await _appDb.database;

    await db.update(
      'flashcard_sets',
      {
        'name': set.name,
        'description': set.description,
        'category': set.category,
        'color': set.color.toARGB32(),
        'icon': IconMapper.iconToCode(set.icon),
        'updated_at': DateTime.now().toIso8601String(),
        'last_studied': set.lastStudied?.toIso8601String(),
      },
      where: ownerUid != null ? 'id = ? AND owner_uid = ?' : 'id = ?',
      whereArgs: ownerUid != null ? [set.id, ownerUid] : [set.id],
    );
  }

  /// Usuwa zestaw fiszek (kaskadowo usunie też fiszki dzięki FK).
  Future<void> deleteSet(String setId, {String? ownerUid}) async {
    final db = await _appDb.database;

    await db.delete(
      'flashcard_sets',
      where: ownerUid != null ? 'id = ? AND owner_uid = ?' : 'id = ?',
      whereArgs: ownerUid != null ? [setId, ownerUid] : [setId],
    );
  }

  /// Aktualizuje datę ostatniej sesji nauki zestawu.
  Future<void> updateSetLastStudied(
    String setId,
    DateTime dateTime, {
    String? ownerUid,
  }) async {
    final db = await _appDb.database;

    await db.update(
      'flashcard_sets',
      {
        'last_studied': dateTime.toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: ownerUid != null ? 'id = ? AND owner_uid = ?' : 'id = ?',
      whereArgs: ownerUid != null ? [setId, ownerUid] : [setId],
    );
  }

  // ── Operacje na fiszkach ──────────────────────────────────────────────

  /// Dodaje fiszkę do zestawu.
  Future<void> insertCard(
    String setId,
    Flashcard card, {
    String? ownerUid,
  }) async {
    final db = await _appDb.database;

    if (ownerUid != null) {
      final owned = await db.query(
        'flashcard_sets',
        columns: ['id'],
        where: 'id = ? AND owner_uid = ?',
        whereArgs: [setId, ownerUid],
        limit: 1,
      );
      if (owned.isEmpty) {
        throw StateError('Zestaw nie należy do aktualnego użytkownika.');
      }
    }

    await db.insert('flashcards', {
      'id': card.id,
      'set_id': setId,
      'question': card.question,
      'answer': card.answer,
      'is_mastered': card.isMastered ? 1 : 0,
      'created_at': DateTime.now().toIso8601String(),
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  /// Aktualizuje fiszkę.
  Future<void> updateCard(Flashcard card, {String? ownerUid}) async {
    final db = await _appDb.database;

    await db.update(
      'flashcards',
      {
        'question': card.question,
        'answer': card.answer,
        'is_mastered': card.isMastered ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: ownerUid != null
          ? 'id = ? AND set_id IN (SELECT id FROM flashcard_sets WHERE owner_uid = ?)'
          : 'id = ?',
      whereArgs: ownerUid != null ? [card.id, ownerUid] : [card.id],
    );
  }

  /// Usuwa fiszkę.
  Future<void> deleteCard(String cardId, {String? ownerUid}) async {
    final db = await _appDb.database;

    await db.delete(
      'flashcards',
      where: ownerUid != null
          ? 'id = ? AND set_id IN (SELECT id FROM flashcard_sets WHERE owner_uid = ?)'
          : 'id = ?',
      whereArgs: ownerUid != null ? [cardId, ownerUid] : [cardId],
    );
  }

  /// Aktualizuje stan opanowania fiszki.
  Future<void> updateCardMastery(
    String cardId,
    bool isMastered, {
    String? ownerUid,
  }) async {
    final db = await _appDb.database;

    await db.update(
      'flashcards',
      {
        'is_mastered': isMastered ? 1 : 0,
        'updated_at': DateTime.now().toIso8601String(),
      },
      where: ownerUid != null
          ? 'id = ? AND set_id IN (SELECT id FROM flashcard_sets WHERE owner_uid = ?)'
          : 'id = ?',
      whereArgs: ownerUid != null ? [cardId, ownerUid] : [cardId],
    );
  }

  /// Aktualizuje stan opanowania wielu fiszek w transakcji.
  Future<void> updateCardsMastery(
    Map<String, bool> cardMasteryUpdates, {
    String? ownerUid,
  }) async {
    final db = await _appDb.database;

    await db.transaction((txn) async {
      for (final entry in cardMasteryUpdates.entries) {
        await txn.update(
          'flashcards',
          {
            'is_mastered': entry.value ? 1 : 0,
            'updated_at': DateTime.now().toIso8601String(),
          },
          where: ownerUid != null
              ? 'id = ? AND set_id IN (SELECT id FROM flashcard_sets WHERE owner_uid = ?)'
              : 'id = ?',
          whereArgs: ownerUid != null ? [entry.key, ownerUid] : [entry.key],
        );
      }
    });
  }

  // ── Metody pomocnicze ─────────────────────────────────────────────────

  Future<List<Flashcard>> _getCardsForSet(Database db, String setId) async {
    final cardMaps = await db.query(
      'flashcards',
      where: 'set_id = ?',
      whereArgs: [setId],
      orderBy: 'created_at ASC',
    );

    return cardMaps.map(_mapToFlashcard).toList();
  }

  FlashcardSet _mapToFlashcardSet(
    Map<String, dynamic> map,
    List<Flashcard> cards,
  ) {
    return FlashcardSet(
      id: map['id'] as String,
      name: map['name'] as String,
      description: map['description'] as String? ?? '',
      category: map['category'] as String? ?? 'Inne',
      color: Color(map['color'] as int),
      icon: IconMapper.codeToIcon(map['icon'] as int),
      cards: cards,
      lastStudied: map['last_studied'] != null
          ? DateTime.tryParse(map['last_studied'] as String)
          : null,
    );
  }

  Flashcard _mapToFlashcard(Map<String, dynamic> map) {
    return Flashcard(
      id: map['id'] as String,
      question: map['question'] as String,
      answer: map['answer'] as String,
      isMastered: (map['is_mastered'] as int) == 1,
    );
  }
}
