import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';

import '../models/deck.dart';
import '../models/flashcard.dart';
import '../models/review_log.dart';
import 'seed_data.dart';

class StorageService {
  static const _dbName = 'arce_usmle.db';
  static const _dbVersion = 2;

  static const _webDecksKey = 'arce_web_decks_v2';
  static const _webCardsKey = 'arce_web_cards_v2';
  static const _webLogsKey = 'arce_web_logs_v2';
  static const _webMasteryKey = 'arce_web_mastery_v2';

  Database? _db;
  SharedPreferences? _prefs;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();

    if (kIsWeb) {
      if (!_prefs!.containsKey(_webDecksKey)) {
        final decks = SeedData.initialDecks();
        final cards = SeedData.initialCards();
        await _saveWebList(_webDecksKey, decks.map((e) => e.toMap()).toList());
        await _saveWebList(_webCardsKey, cards.map((e) => e.toMap()).toList());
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
        await db.execute('''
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

        await db.execute('''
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

        await db.execute('''
          CREATE TABLE review_logs (
            id TEXT PRIMARY KEY,
            cardId TEXT NOT NULL,
            deckId TEXT NOT NULL,
            rating INTEGER NOT NULL,
            intervalAfterDays INTEGER NOT NULL,
            reviewedAt TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE system_mastery (
            systemId TEXT PRIMARY KEY,
            probability REAL NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE schema_migrations (
            version INTEGER PRIMARY KEY,
            appliedAt TEXT NOT NULL
          )
        ''');

        await db.execute('CREATE INDEX idx_cards_deck ON flashcards(deckId)');
        await db.execute('CREATE INDEX idx_cards_due ON flashcards(dueDate)');
        await db.execute('CREATE INDEX idx_logs_date ON review_logs(reviewedAt)');

        await db.insert('schema_migrations', {
          'version': _dbVersion,
          'appliedAt': DateTime.now().toIso8601String(),
        });

        for (final deck in SeedData.initialDecks()) {
          await db.insert('decks', deck.toMap());
        }
        for (final card in SeedData.initialCards()) {
          await db.insert('flashcards', card.toMap());
        }
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        // Additive migration following ARCE_USMLE convention (never recreate data)
        if (oldVersion < 2) {
          await _safeAddColumn(db, 'flashcards', 'stability REAL NOT NULL DEFAULT 1.0');
          await _safeAddColumn(db, 'flashcards', 'difficulty REAL NOT NULL DEFAULT 5.0');
          await _safeAddColumn(db, 'flashcards', 'fsrsState INTEGER NOT NULL DEFAULT 0');
          await db.execute('''
            CREATE TABLE IF NOT EXISTS system_mastery (
              systemId TEXT PRIMARY KEY,
              probability REAL NOT NULL
            )
          ''');
          await db.execute('''
            CREATE TABLE IF NOT EXISTS schema_migrations (
              version INTEGER PRIMARY KEY,
              appliedAt TEXT NOT NULL
            )
          ''');
          await db.insert(
            'schema_migrations',
            {'version': 2, 'appliedAt': DateTime.now().toIso8601String()},
            conflictAlgorithm: ConflictAlgorithm.ignore,
          );
        }
      },
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future<void> _safeAddColumn(Database db, String table, String columnDef) async {
    try {
      await db.execute('ALTER TABLE $table ADD COLUMN $columnDef');
    } catch (_) {
      // Column already exists
    }
  }

  SharedPreferences get prefs => _prefs!;

  Future<List<Deck>> loadDecks() async {
    if (kIsWeb) {
      final list = _loadWebList(_webDecksKey);
      return list.map(Deck.fromMap).toList();
    }
    final rows = await _db!.query('decks', orderBy: 'createdAt DESC');
    return rows.map(Deck.fromMap).toList();
  }

  Future<void> upsertDeck(Deck deck) async {
    if (kIsWeb) {
      final list = _loadWebList(_webDecksKey);
      list.removeWhere((e) => e['id'] == deck.id);
      list.insert(0, deck.toMap());
      await _saveWebList(_webDecksKey, list);
      return;
    }
    await _db!.insert(
      'decks',
      deck.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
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
    if (kIsWeb) {
      final list = _loadWebList(_webCardsKey);
      return list.map(Flashcard.fromMap).toList();
    }
    final rows = await _db!.query('flashcards', orderBy: 'createdAt DESC');
    return rows.map(Flashcard.fromMap).toList();
  }

  Future<void> upsertCard(Flashcard card) async {
    if (kIsWeb) {
      final list = _loadWebList(_webCardsKey);
      list.removeWhere((e) => e['id'] == card.id);
      list.insert(0, card.toMap());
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
      batch.insert(
        'flashcards',
        card.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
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

  Future<List<ReviewLog>> loadReviewLogs() async {
    if (kIsWeb) {
      final list = _loadWebList(_webLogsKey);
      return list.map(ReviewLog.fromMap).toList();
    }
    final rows = await _db!.query('review_logs', orderBy: 'reviewedAt DESC');
    return rows.map(ReviewLog.fromMap).toList();
  }

  Future<void> insertReviewLog(ReviewLog log) async {
    if (kIsWeb) {
      final list = _loadWebList(_webLogsKey);
      list.insert(0, log.toMap());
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

  Future<String> exportBackupJson() async {
    final decks = await loadDecks();
    final cards = await loadCards();
    final logs = await loadReviewLogs();
    final mastery = await loadSystemMastery();
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'ARC-e USMLE',
      'version': 2,
      'exportedAt': DateTime.now().toIso8601String(),
      'decks': decks.map((e) => e.toMap()).toList(),
      'flashcards': cards.map((e) => e.toMap()).toList(),
      'reviewLogs': logs.map((e) => e.toMap()).toList(),
      'systemMastery': mastery,
    });
  }

  Future<int> importBackupJson(String jsonString) async {
    final decoded = jsonDecode(jsonString) as Map<String, dynamic>;
    final decks = (decoded['decks'] as List<dynamic>? ?? [])
        .map((e) => Deck.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
    final cards = (decoded['flashcards'] as List<dynamic>? ?? [])
        .map((e) => Flashcard.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();

    for (final deck in decks) {
      await upsertDeck(deck);
    }
    await insertCardsBatch(cards);
    return cards.length;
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
