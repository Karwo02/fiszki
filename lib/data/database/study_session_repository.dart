import 'package:sqflite/sqflite.dart';

import '../../models/study_session_result.dart';
import 'app_database.dart';

/// Repozytorium operacji CRUD na wynikach sesji nauki w SQLite.
class StudySessionRepository {
  StudySessionRepository({AppDatabase? database})
      : _appDb = database ?? AppDatabase.instance;

  final AppDatabase _appDb;

  /// Zapisuje wynik ukończonej sesji nauki.
  Future<void> insertSession(StudySessionResult result, String ownerUid) async {
    final db = await _appDb.database;

    // Sprawdzamy istnienie zestawu – jeśli nie istnieje lub jest pusty, wstawiamy NULL
    String? validSetId;
    if (result.setId.isNotEmpty) {
      final setCheck = await db.query(
        'flashcard_sets',
        columns: ['id'],
        where: 'id = ?',
        whereArgs: [result.setId],
        limit: 1,
      );
      if (setCheck.isNotEmpty) {
        validSetId = result.setId;
      }
    }

    final id = result.id.isNotEmpty
        ? result.id
        : DateTime.now().millisecondsSinceEpoch.toString();

    await db.insert(
      'study_sessions',
      {
        'id': id,
        'owner_uid': ownerUid,
        'set_id': validSetId,
        'set_name': result.setName,
        'total_reviewed': result.totalReviewed,
        'mastered_count': result.masteredCount,
        'repeated_count': result.repeatedCount,
        'score_percent': result.scorePercent,
        'completed_at': result.completedAt.toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Pobiera wszystkie sesje nauki danego użytkownika.
  Future<List<StudySessionResult>> getSessionsForUser(String uid) async {
    final db = await _appDb.database;

    final maps = await db.query(
      'study_sessions',
      where: 'owner_uid = ?',
      whereArgs: [uid],
      orderBy: 'completed_at DESC',
    );

    return maps.map(_mapToResult).toList();
  }

  /// Pobiera ostatnią sesję nauki użytkownika.
  Future<StudySessionResult?> getLastSessionForUser(String uid) async {
    final db = await _appDb.database;

    final maps = await db.query(
      'study_sessions',
      where: 'owner_uid = ?',
      whereArgs: [uid],
      orderBy: 'completed_at DESC',
      limit: 1,
    );

    if (maps.isEmpty) return null;
    return _mapToResult(maps.first);
  }

  StudySessionResult _mapToResult(Map<String, dynamic> map) {
    return StudySessionResult(
      id: map['id'] as String,
      setId: map['set_id'] as String? ?? '',
      setName: map['set_name'] as String,
      totalReviewed: map['total_reviewed'] as int,
      masteredCount: map['mastered_count'] as int,
      repeatedCount: map['repeated_count'] as int,
      completedAt: DateTime.parse(map['completed_at'] as String),
    );
  }
}
