import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../models/deck.dart';
import '../models/discrimination_drill.dart';
import '../models/flashcard.dart';
import '../models/mnemonic.dart';
import '../models/question.dart';
import '../models/review_log.dart';
import 'seed_data.dart';

class BackupValidationResult {
  final bool valid;
  final String? error;
  final List<Deck> decks;
  final List<Flashcard> cards;

  const BackupValidationResult({
    required this.valid,
    this.error,
    this.decks = const [],
    this.cards = const [],
  });
}

class StorageService {
  static const _dbName = 'arce_usmle.db';
  static const _dbVersion = 4;

  static const _webDecksKey = 'arce_web_decks_v3';
  static const _webCardsKey = 'arce_web_cards_v3';
  static const _webLogsKey = 'arce_web_logs_v3';
  static const _webMasteryKey = 'arce_web_mastery_v3';
  static const _webQuestionsKey = 'arce_web_questions_v3';
  static const _webDrillsKey = 'arce_web_drills_v3';
  static const _webMnemonicsKey = 'arce_web_mnemonics_v3';

  Database? _db;
  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();

    if (kIsWeb) {
      if (!_prefs!.containsKey(_webDecksKey)) {
        await _saveWebList(
          _webDecksKey,
          SeedData.initialDecks().map((e) => e.toMap()).toList(),
        );
        await _saveWebList(
          _webCardsKey,
          SeedData.initialCards().map((e) => e.toMap()).toList(),
        );
        await _saveWebList(
          _webQuestionsKey,
          SeedData.initialQuestions().map((e) => e.toMap()).toList(),
        );
        await _saveWebList(
          _webDrillsKey,
          SeedData.initialDrills().map((e) => e.toMap()).toList(),
        );
        await _saveWebList(
          _webMnemonicsKey,
          SeedData.initialMnemonics().map((e) => e.toMap()).toList(),
        );
        await _saveWebList(_webLogsKey, []);
      }
      return;
    }

    final dbPath = await getDatabasesPath();
    final fullPath = p.join(dbPath, _dbName);

    _db = await openDatabase(
      fullPath,
      version: _dbVersion,
      onCreate: (db, version) async {
        await db.transaction((txn) async {
          await txn.execute('''
            CREATE TABLE decks (
              id TEXT PRIMARY KEY,
              name TEXT NOT NULL,
              description TEXT,
              emoji TEXT,
              colorValue INTEGER,
              tags TEXT,
              createdAt TEXT NOT NULL
            )
          ''');

          await txn.execute('''
            CREATE TABLE flashcards (
              id TEXT PRIMARY KEY,
              deckId TEXT NOT NULL,
              type TEXT NOT NULL,
              front TEXT NOT NULL,
              back TEXT,
              tags TEXT,
              imagePath TEXT,
              audioPath TEXT,
              easeFactor REAL NOT NULL,
              stability REAL NOT NULL DEFAULT 1.0,
              difficulty REAL NOT NULL DEFAULT 5.0,
              fsrsState INTEGER NOT NULL DEFAULT 0,
              intervalDays INTEGER NOT NULL,
              repetitions INTEGER NOT NULL,
              lapses INTEGER NOT NULL,
              dueDate TEXT NOT NULL,
              status TEXT NOT NULL,
              createdAt TEXT NOT NULL,
              lastReviewedAt TEXT,
              FOREIGN KEY (deckId) REFERENCES decks (id) ON DELETE CASCADE
            )
          ''');

          await txn.execute('''
            CREATE TABLE review_logs (
              id TEXT PRIMARY KEY,
              cardId TEXT NOT NULL,
              deckId TEXT NOT NULL,
              rating INTEGER NOT NULL,
              intervalAfterDays INTEGER NOT NULL,
              reviewedAt TEXT NOT NULL
            )
          ''');

          await txn.execute('''
            CREATE TABLE system_mastery (
              systemId TEXT PRIMARY KEY,
              probability REAL NOT NULL
            )
          ''');

          await _createV3Tables(txn);

          await txn.execute('''
            CREATE TABLE schema_migrations (
              version INTEGER PRIMARY KEY,
              appliedAt TEXT NOT NULL
            )
          ''');

          await txn.execute('CREATE INDEX idx_cards_deck ON flashcards(deckId)');
          await txn.execute('CREATE INDEX idx_cards_due ON flashcards(dueDate)');
          await txn.execute('CREATE INDEX idx_logs_date ON review_logs(reviewedAt)');

          await txn.insert('schema_migrations', {
            'version': _dbVersion,
            'appliedAt': DateTime.now().toUtc().toIso8601String(),
          });

          for (final deck in SeedData.initialDecks()) {
            await txn.insert('decks', deck.toMap());
          }
          for (final card in SeedData.initialCards()) {
            await txn.insert('flashcards', card.toMap());
          }
          await _seedV3Content(txn);
        });
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        // Atomic additive migration (never drops existing user data)
        await db.transaction((txn) async {
          if (oldVersion < 2) {
            await _safeAddColumn(txn, 'flashcards', 'stability REAL NOT NULL DEFAULT 1.0');
            await _safeAddColumn(txn, 'flashcards', 'difficulty REAL NOT NULL DEFAULT 5.0');
            await _safeAddColumn(txn, 'flashcards', 'fsrsState INTEGER NOT NULL DEFAULT 0');
            await txn.execute('''
              CREATE TABLE IF NOT EXISTS system_mastery (
                systemId TEXT PRIMARY KEY,
                probability REAL NOT NULL
              )
            ''');
            await txn.execute('''
              CREATE TABLE IF NOT EXISTS schema_migrations (
                version INTEGER PRIMARY KEY,
                appliedAt TEXT NOT NULL
              )
            ''');
            await txn.insert(
              'schema_migrations',
              {'version': 2, 'appliedAt': DateTime.now().toUtc().toIso8601String()},
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
          if (oldVersion < 3) {
            await _createV3Tables(txn);
            await _seedV3Content(txn);
            await txn.insert(
              'schema_migrations',
              {'version': 3, 'appliedAt': DateTime.now().toUtc().toIso8601String()},
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
          if (oldVersion < 4) {
            await _safeAddColumn(txn, 'questions', 'optionExplanationsJson TEXT');
            // Backfill distractor explanations on built-in seed questions
            for (final q in SeedData.initialQuestions()) {
              final map = q.toMap();
              await txn.update(
                'questions',
                {'optionExplanationsJson': map['optionExplanationsJson']},
                where: 'id = ? AND (optionExplanationsJson IS NULL OR optionExplanationsJson = \'\' OR optionExplanationsJson = \'{}\')',
                whereArgs: [q.id],
              );
            }
            await txn.insert(
              'schema_migrations',
              {'version': 4, 'appliedAt': DateTime.now().toUtc().toIso8601String()},
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
          }
        });
      },
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future<void> _createV3Tables(DatabaseExecutor db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS questions (
        id TEXT PRIMARY KEY,
        systemId TEXT NOT NULL,
        concept TEXT,
        vignette TEXT NOT NULL,
        optionsJson TEXT NOT NULL,
        correctIndex INTEGER NOT NULL,
        explanation TEXT,
        optionExplanationsJson TEXT,
        difficulty TEXT NOT NULL,
        isIsomorphic INTEGER NOT NULL DEFAULT 0,
        createdAt TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS discrimination_drills (
        id TEXT PRIMARY KEY,
        systemId TEXT NOT NULL,
        conceptA TEXT NOT NULL,
        conceptB TEXT NOT NULL,
        promptClue TEXT NOT NULL,
        correctConcept TEXT NOT NULL,
        pivotExplanation TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS mnemonics (
        id TEXT PRIMARY KEY,
        systemId TEXT NOT NULL,
        title TEXT NOT NULL,
        content TEXT NOT NULL,
        concept TEXT,
        tags TEXT
      )
    ''');
  }

  Future<void> _seedV3Content(DatabaseExecutor db) async {
    for (final q in SeedData.initialQuestions()) {
      await db.insert('questions', q.toMap(), conflictAlgorithm: ConflictAlgorithm.ignore);
    }
    for (final d in SeedData.initialDrills()) {
      await db.insert(
        'discrimination_drills',
        d.toMap(),
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    for (final m in SeedData.initialMnemonics()) {
      await db.insert('mnemonics', m.toMap(), conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  Future<void> _safeAddColumn(
    DatabaseExecutor db,
    String table,
    String columnDef,
  ) async {
    try {
      await db.execute('ALTER TABLE $table ADD COLUMN $columnDef');
    } catch (_) {
      // Column already exists
    }
  }

  SharedPreferences get prefs => _prefs!;

  Future<List<Deck>> loadDecks() async {
    if (kIsWeb) return _loadWebList(_webDecksKey).map(Deck.fromMap).toList();
    final rows = await _db!.query('decks', orderBy: 'createdAt DESC');
    return rows.map(Deck.fromMap).toList();
  }

  Future<void> upsertDeck(Deck deck) async {
    if (kIsWeb) {
      final list = _loadWebList(_webDecksKey)
        ..removeWhere((e) => e['id'] == deck.id)
        ..insert(0, deck.toMap());
      await _saveWebList(_webDecksKey, list);
      return;
    }
    await _db!.insert('decks', deck.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> deleteDeck(String deckId) async {
    if (kIsWeb) {
      final decks = _loadWebList(_webDecksKey)..removeWhere((e) => e['id'] == deckId);
      final cards = _loadWebList(_webCardsKey)..removeWhere((e) => e['deckId'] == deckId);
      final logs = _loadWebList(_webLogsKey)..removeWhere((e) => e['deckId'] == deckId);
      await _saveWebList(_webDecksKey, decks);
      await _saveWebList(_webCardsKey, cards);
      await _saveWebList(_webLogsKey, logs);
      return;
    }
    await _db!.delete('decks', where: 'id = ?', whereArgs: [deckId]);
    await _db!.delete('review_logs', where: 'deckId = ?', whereArgs: [deckId]);
  }

  Future<List<Flashcard>> loadCards() async {
    if (kIsWeb) return _loadWebList(_webCardsKey).map(Flashcard.fromMap).toList();
    final rows = await _db!.query('flashcards', orderBy: 'createdAt DESC');
    return rows.map(Flashcard.fromMap).toList();
  }

  Future<List<Flashcard>> loadCardsForDeck(String deckId, {int? limit, int? offset}) async {
    if (kIsWeb) {
      return _loadWebList(_webCardsKey)
          .where((e) => e['deckId'] == deckId)
          .map(Flashcard.fromMap)
          .toList();
    }
    final rows = await _db!.query(
      'flashcards',
      where: 'deckId = ?',
      whereArgs: [deckId],
      orderBy: 'createdAt DESC',
      limit: limit,
      offset: offset,
    );
    return rows.map(Flashcard.fromMap).toList();
  }

  Future<void> upsertCard(Flashcard card) async {
    if (kIsWeb) {
      final list = _loadWebList(_webCardsKey)
        ..removeWhere((e) => e['id'] == card.id)
        ..insert(0, card.toMap());
      await _saveWebList(_webCardsKey, list);
      return;
    }
    await _db!.insert(
      'flashcards',
      card.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> insertCardsBatch(List<Flashcard> cards) async {
    if (cards.isEmpty) return;
    if (kIsWeb) {
      final list = _loadWebList(_webCardsKey);
      for (final card in cards) {
        list.removeWhere((e) => e['id'] == card.id);
        list.insert(0, card.toMap());
      }
      await _saveWebList(_webCardsKey, list);
      return;
    }
    final batch = _db!.batch();
    for (final card in cards) {
      batch.insert('flashcards', card.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  Future<void> deleteCard(String cardId) async {
    if (kIsWeb) {
      final list = _loadWebList(_webCardsKey)..removeWhere((e) => e['id'] == cardId);
      await _saveWebList(_webCardsKey, list);
      return;
    }
    await _db!.delete('flashcards', where: 'id = ?', whereArgs: [cardId]);
  }

  Future<List<ReviewLog>> loadReviewLogs({int limit = 2000}) async {
    if (kIsWeb) return _loadWebList(_webLogsKey).map(ReviewLog.fromMap).toList();
    final rows = await _db!.query('review_logs', orderBy: 'reviewedAt DESC', limit: limit);
    return rows.map(ReviewLog.fromMap).toList();
  }

  Future<void> insertReviewLog(ReviewLog log) async {
    if (kIsWeb) {
      final list = _loadWebList(_webLogsKey)..insert(0, log.toMap());
      await _saveWebList(_webLogsKey, list);
      return;
    }
    await _db!.insert('review_logs', log.toMap());
  }

  Future<Map<String, double>> loadSystemMastery() async {
    if (kIsWeb) {
      final raw = _prefs?.getString(_webMasteryKey);
      if (raw == null || raw.isEmpty) return {};
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, (v as num).toDouble()));
    }
    final rows = await _db!.query('system_mastery');
    return {
      for (final r in rows)
        r['systemId'] as String: (r['probability'] as num).toDouble(),
    };
  }

  Future<void> upsertSystemMastery(String systemId, double probability) async {
    if (kIsWeb) {
      final map = await loadSystemMastery();
      map[systemId] = probability;
      await _prefs?.setString(_webMasteryKey, jsonEncode(map));
      return;
    }
    await _db!.insert(
      'system_mastery',
      {'systemId': systemId, 'probability': probability},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<UsmleQuestion>> loadQuestions() async {
    if (kIsWeb) return _loadWebList(_webQuestionsKey).map(UsmleQuestion.fromMap).toList();
    final rows = await _db!.query('questions', orderBy: 'createdAt DESC');
    return rows.map(UsmleQuestion.fromMap).toList();
  }

  Future<void> upsertQuestion(UsmleQuestion q) async {
    if (kIsWeb) {
      final list = _loadWebList(_webQuestionsKey)
        ..removeWhere((e) => e['id'] == q.id)
        ..insert(0, q.toMap());
      await _saveWebList(_webQuestionsKey, list);
      return;
    }
    await _db!.insert('questions', q.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<List<DiscriminationDrill>> loadDrills() async {
    if (kIsWeb) return _loadWebList(_webDrillsKey).map(DiscriminationDrill.fromMap).toList();
    final rows = await _db!.query('discrimination_drills');
    return rows.map(DiscriminationDrill.fromMap).toList();
  }

  Future<List<MnemonicEntry>> loadMnemonics() async {
    if (kIsWeb) return _loadWebList(_webMnemonicsKey).map(MnemonicEntry.fromMap).toList();
    final rows = await _db!.query('mnemonics');
    return rows.map(MnemonicEntry.fromMap).toList();
  }

  Future<void> upsertMnemonic(MnemonicEntry entry) async {
    if (kIsWeb) {
      final list = _loadWebList(_webMnemonicsKey)
        ..removeWhere((e) => e['id'] == entry.id)
        ..insert(0, entry.toMap());
      await _saveWebList(_webMnemonicsKey, list);
      return;
    }
    await _db!.insert('mnemonics', entry.toMap(), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Strict schema validator to prevent crashes from malformed backup JSON.
  static BackupValidationResult validateBackupJson(String jsonString) {
    if (jsonString.trim().isEmpty) {
      return const BackupValidationResult(valid: false, error: 'JSON vazio.');
    }
    try {
      final decoded = jsonDecode(jsonString);
      if (decoded is! Map<String, dynamic>) {
        return const BackupValidationResult(
          valid: false,
          error: 'Formato inválido: objeto JSON esperado na raiz.',
        );
      }

      final rawDecks = decoded['decks'];
      final rawCards = decoded['flashcards'];
      if (rawDecks is! List || rawCards is! List) {
        return const BackupValidationResult(
          valid: false,
          error: 'Backup precisa conter as listas "decks" e "flashcards".',
        );
      }

      final decks = <Deck>[];
      for (final item in rawDecks) {
        if (item is! Map) {
          return const BackupValidationResult(valid: false, error: 'Deck inválido no JSON.');
        }
        final map = Map<String, dynamic>.from(item);
        if (map['id'] is! String || map['name'] is! String) {
          return const BackupValidationResult(
            valid: false,
            error: 'Deck sem "id" ou "name" válidos.',
          );
        }
        decks.add(Deck.fromMap(map));
      }

      final deckIds = decks.map((d) => d.id).toSet();
      final cards = <Flashcard>[];
      for (final item in rawCards) {
        if (item is! Map) {
          return const BackupValidationResult(valid: false, error: 'Card inválido no JSON.');
        }
        final map = Map<String, dynamic>.from(item);
        if (map['id'] is! String || map['deckId'] is! String || map['front'] is! String) {
          return const BackupValidationResult(
            valid: false,
            error: 'Flashcard sem "id", "deckId" ou "front" válidos.',
          );
        }
        final deckId = map['deckId'] as String;
        if (!deckIds.contains(deckId)) {
          return BackupValidationResult(
            valid: false,
            error: 'Integridade inválida: card "${map['id']}" aponta para deck inexistente "$deckId".',
          );
        }
        cards.add(Flashcard.fromMap(map));
      }

      return BackupValidationResult(valid: true, decks: decks, cards: cards);
    } catch (e) {
      return BackupValidationResult(valid: false, error: 'JSON inválido: $e');
    }
  }

  Future<String> exportBackupJson() async {
    final decks = await loadDecks();
    final cards = await loadCards();
    final logs = await loadReviewLogs();
    final mastery = await loadSystemMastery();
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'ARC-e USMLE',
      'version': _dbVersion,
      'exportedAt': DateTime.now().toUtc().toIso8601String(),
      'decks': decks.map((e) => e.toMap()).toList(),
      'flashcards': cards.map((e) => e.toMap()).toList(),
      'reviewLogs': logs.map((e) => e.toMap()).toList(),
      'systemMastery': mastery,
    });
  }

  Future<int> importBackupJson(String jsonString) async {
    final validation = validateBackupJson(jsonString);
    if (!validation.valid) {
      throw FormatException(validation.error ?? 'Backup inválido.');
    }
    for (final deck in validation.decks) {
      await upsertDeck(deck);
    }
    await insertCardsBatch(validation.cards);
    return validation.cards.length;
  }

  List<Map<String, dynamic>> _loadWebList(String key) {
    final raw = _prefs?.getString(key);
    if (raw == null || raw.isEmpty) return [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> _saveWebList(String key, List<Map<String, dynamic>> list) async {
    await _prefs?.setString(key, jsonEncode(list));
  }
}
