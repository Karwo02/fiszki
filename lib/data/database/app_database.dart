import 'dart:async';

import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

/// Singleton zarządzający bazą danych SQLite aplikacji FlashLearn.
///
/// Obsługuje tworzenie tabel, klucze obce, indeksy, wersjonowanie schematu
/// oraz przygotowanie do przyszłych migracji.
class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  static Database? _database;
  static Completer<Database>? _openCompleter;

  /// Aktualna wersja schematu bazy danych.
  static const int _version = 1;

  /// Nazwa pliku bazy danych (może być nadpisana w testach równoległych).
  static String _dbName = 'flashlearn.db';

  /// Ustawia własną nazwę pliku bazy danych na potrzeby izolacji testów.
  static void setDatabaseNameForTesting(String name) {
    _dbName = name;
  }

  /// Zwraca instancję bazy (tworząc ją, jeśli jeszcze nie istnieje).
  Future<Database> get database async {
    if (_database != null && _database!.isOpen) return _database!;
    if (_openCompleter != null) return _openCompleter!.future;

    final completer = Completer<Database>();
    _openCompleter = completer;

    try {
      _database = await _initDatabase();
      completer.complete(_database!);
      return _database!;
    } catch (e, st) {
      completer.completeError(e, st);
      rethrow;
    } finally {
      _openCompleter = null;
    }
  }

  /// Zamyka bazę danych i czyści referencję.
  Future<void> close() async {
    final db = _database;
    if (db != null && db.isOpen) {
      await db.close();
    }
    _database = null;
    _openCompleter = null;
  }

  /// Inicjalizuje bazę danych.
  Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);

    return await openDatabase(
      path,
      version: _version,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      onConfigure: _onConfigure,
    );
  }

  /// Włącza obsługę kluczy obcych w SQLite.
  Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  /// Tworzy tabele bazy danych.
  Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();

    // Tabela użytkowników lokalnych
    batch.execute('''
      CREATE TABLE users (
        uid TEXT PRIMARY KEY NOT NULL,
        email TEXT,
        is_initialized INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL DEFAULT (datetime('now'))
      )
    ''');

    // Tabela zestawów fiszek
    batch.execute('''
      CREATE TABLE flashcard_sets (
        id TEXT PRIMARY KEY NOT NULL,
        owner_uid TEXT NOT NULL,
        name TEXT NOT NULL,
        description TEXT NOT NULL DEFAULT '',
        category TEXT NOT NULL DEFAULT 'Inne',
        color INTEGER NOT NULL DEFAULT 4283326181,
        icon INTEGER NOT NULL DEFAULT 58766,
        created_at TEXT NOT NULL DEFAULT (datetime('now')),
        updated_at TEXT NOT NULL DEFAULT (datetime('now')),
        last_studied TEXT,
        FOREIGN KEY (owner_uid) REFERENCES users (uid) ON DELETE CASCADE
      )
    ''');

    // Tabela fiszek
    batch.execute('''
      CREATE TABLE flashcards (
        id TEXT PRIMARY KEY NOT NULL,
        set_id TEXT NOT NULL,
        question TEXT NOT NULL,
        answer TEXT NOT NULL,
        is_mastered INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL DEFAULT (datetime('now')),
        updated_at TEXT NOT NULL DEFAULT (datetime('now')),
        FOREIGN KEY (set_id) REFERENCES flashcard_sets (id) ON DELETE CASCADE
      )
    ''');

    // Tabela wyników sesji nauki
    batch.execute('''
      CREATE TABLE study_sessions (
        id TEXT PRIMARY KEY NOT NULL,
        owner_uid TEXT NOT NULL,
        set_id TEXT,
        set_name TEXT NOT NULL,
        total_reviewed INTEGER NOT NULL DEFAULT 0,
        mastered_count INTEGER NOT NULL DEFAULT 0,
        repeated_count INTEGER NOT NULL DEFAULT 0,
        score_percent REAL NOT NULL DEFAULT 0.0,
        completed_at TEXT NOT NULL,
        FOREIGN KEY (owner_uid) REFERENCES users (uid) ON DELETE CASCADE,
        FOREIGN KEY (set_id) REFERENCES flashcard_sets (id) ON DELETE SET NULL
      )
    ''');

    // Indeksy dla często używanych zapytań
    batch.execute('''
      CREATE INDEX idx_flashcard_sets_owner
      ON flashcard_sets (owner_uid)
    ''');

    batch.execute('''
      CREATE INDEX idx_flashcards_set_id
      ON flashcards (set_id)
    ''');

    batch.execute('''
      CREATE INDEX idx_study_sessions_owner
      ON study_sessions (owner_uid)
    ''');

    batch.execute('''
      CREATE INDEX idx_study_sessions_set_id
      ON study_sessions (set_id)
    ''');

    await batch.commit(noResult: true);
  }

  /// Obsługuje migracje schematu bazy danych.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Przygotowanie pod przyszłe migracje
    // Przykład:
    // if (oldVersion < 2) {
    //   await db.execute('ALTER TABLE ...');
    // }
  }

  /// Usuwa i odtwarza bazę danych (tylko do testów).
  Future<void> deleteDatabase() async {
    await close();
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, _dbName);
    await databaseFactory.deleteDatabase(path);
  }

  /// Czyści zawartość wszystkich tabel (używane w testach zamiast usuwania pliku).
  Future<void> clearAllTables() async {
    final db = await database;
    await db.delete('study_sessions');
    await db.delete('flashcards');
    await db.delete('flashcard_sets');
    await db.delete('users');
  }
}
