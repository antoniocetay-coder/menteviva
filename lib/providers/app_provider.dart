import 'package:flutter/material.dart';
import 'package:uuid/uuid.dart';

import '../models/deck.dart';
import '../models/flashcard.dart';
import '../models/review_log.dart';
import '../services/ai_card_generator.dart';
import '../services/sm2_scheduler.dart';
import '../services/storage_service.dart';

class DeckStats {
  final int total;
  final int due;
  final int newCards;
  final int learning;
  final int review;
  final int mastered;

  const DeckStats({
    required this.total,
    required this.due,
    required this.newCards,
    required this.learning,
    required this.review,
    required this.mastered,
  });

  double get masteryRatio => total == 0 ? 0 : mastered / total;
}

class AppProvider extends ChangeNotifier {
  static const _prefDailyGoal = 'mv_daily_goal';
  static const _prefThemeMode = 'mv_theme_mode';
  static const _prefGeminiKey = 'mv_gemini_key';

  final StorageService _storage;
  final _uuid = const Uuid();

  List<Deck> _decks = [];
  List<Flashcard> _cards = [];
  List<ReviewLog> _logs = [];
  bool _initialized = false;

  int _dailyGoal = 20;
  ThemeMode _themeMode = ThemeMode.system;
  String _geminiApiKey = '';

  AppProvider(this._storage);

  bool get initialized => _initialized;
  List<Deck> get decks => List.unmodifiable(_decks);
  List<Flashcard> get cards => List.unmodifiable(_cards);
  List<ReviewLog> get logs => List.unmodifiable(_logs);
  int get dailyGoal => _dailyGoal;
  ThemeMode get themeMode => _themeMode;
  String get geminiApiKey => _geminiApiKey;

  Future<void> init() async {
    await _storage.init();
    _decks = await _storage.loadDecks();
    _cards = await _storage.loadCards();
    _logs = await _storage.loadReviewLogs();

    final prefs = _storage.prefs;
    _dailyGoal = prefs.getInt(_prefDailyGoal) ?? 20;
    _geminiApiKey = prefs.getString(_prefGeminiKey) ?? '';
    final themeStr = prefs.getString(_prefThemeMode) ?? 'system';
    _themeMode = ThemeMode.values.firstWhere(
      (e) => e.name == themeStr,
      orElse: () => ThemeMode.system,
    );

    _initialized = true;
    notifyListeners();
  }

  List<String> get allTags {
    final tags = <String>{};
    for (final d in _decks) {
      tags.addAll(d.tags);
    }
    for (final c in _cards) {
      tags.addAll(c.tags);
    }
    final sorted = tags.toList()..sort();
    return sorted;
  }

  List<Flashcard> cardsForDeck(String deckId) {
    return _cards.where((c) => c.deckId == deckId).toList();
  }

  List<Flashcard> dueCardsForDeck(String deckId) {
    final now = DateTime.now();
    return _cards
        .where((c) => c.deckId == deckId && c.isDue(now))
        .toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
  }

  List<Flashcard> allDueCards() {
    final now = DateTime.now();
    return _cards.where((c) => c.isDue(now)).toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
  }

  DeckStats statsForDeck(String deckId) {
    final deckCards = cardsForDeck(deckId);
    final now = DateTime.now();
    return _computeStats(deckCards, now);
  }

  DeckStats globalStats() {
    return _computeStats(_cards, DateTime.now());
  }

  DeckStats _computeStats(List<Flashcard> list, DateTime now) {
    var due = 0;
    var newCards = 0;
    var learning = 0;
    var review = 0;
    var mastered = 0;

    for (final c in list) {
      if (c.isDue(now)) due++;
      switch (c.status) {
        case CardStatus.newCard:
          newCards++;
          break;
        case CardStatus.learning:
          learning++;
          break;
        case CardStatus.review:
          review++;
          break;
        case CardStatus.mastered:
          mastered++;
          break;
      }
    }

    return DeckStats(
      total: list.length,
      due: due,
      newCards: newCards,
      learning: learning,
      review: review,
      mastered: mastered,
    );
  }

  int get reviewedToday {
    final now = DateTime.now();
    return _logs.where((l) => _isSameDay(l.reviewedAt, now)).length;
  }

  int get currentStreak {
    if (_logs.isEmpty) return 0;
    final studyDays = <DateTime>{};
    for (final log in _logs) {
      studyDays.add(
        DateTime(log.reviewedAt.year, log.reviewedAt.month, log.reviewedAt.day),
      );
    }

    final today = DateTime.now();
    var cursor = DateTime(today.year, today.month, today.day);
    if (!studyDays.contains(cursor)) {
      cursor = cursor.subtract(const Duration(days: 1));
      if (!studyDays.contains(cursor)) return 0;
    }

    var streak = 0;
    while (studyDays.contains(cursor)) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }

  /// Returns counts for the last 7 days (oldest first, today last).
  List<MapEntry<DateTime, int>> get last7DaysActivity {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final result = <MapEntry<DateTime, int>>[];

    for (var i = 6; i >= 0; i--) {
      final day = today.subtract(Duration(days: i));
      final count = _logs.where((l) => _isSameDay(l.reviewedAt, day)).length;
      result.add(MapEntry(day, count));
    }
    return result;
  }

  double get overallAccuracy {
    if (_logs.isEmpty) return 0;
    final ok = _logs.where((l) => l.rating >= 3).length;
    return ok / _logs.length;
  }

  Deck? deckById(String id) {
    try {
      return _decks.firstWhere((d) => d.id == id);
    } catch (_) {
      return null;
    }
  }

  Future<Deck> saveDeck({
    String? existingId,
    required String name,
    String description = '',
    String emoji = '🧠',
    required int colorValue,
    List<String> tags = const [],
  }) async {
    final deck = Deck(
      id: existingId ?? _uuid.v4(),
      name: name.trim(),
      description: description.trim(),
      emoji: emoji,
      colorValue: colorValue,
      tags: tags,
      createdAt: existingId != null
          ? (deckById(existingId)?.createdAt ?? DateTime.now())
          : DateTime.now(),
    );
    await _storage.upsertDeck(deck);
    final idx = _decks.indexWhere((d) => d.id == deck.id);
    if (idx >= 0) {
      _decks[idx] = deck;
    } else {
      _decks.insert(0, deck);
    }
    notifyListeners();
    return deck;
  }

  Future<void> deleteDeck(String deckId) async {
    await _storage.deleteDeck(deckId);
    _decks.removeWhere((d) => d.id == deckId);
    _cards.removeWhere((c) => c.deckId == deckId);
    _logs.removeWhere((l) => l.deckId == deckId);
    notifyListeners();
  }

  Future<Flashcard> saveCard({
    String? existingId,
    required String deckId,
    required CardType type,
    required String front,
    required String back,
    List<String> tags = const [],
    String? imagePath,
    String? audioPath,
  }) async {
    final existing = existingId != null
        ? _cards.where((c) => c.id == existingId).firstOrNull
        : null;

    final card = existing != null
        ? existing.copyWith(
            deckId: deckId,
            type: type,
            front: front.trim(),
            back: back.trim(),
            tags: tags,
            imagePath: imagePath,
            audioPath: audioPath,
            clearImage: imagePath == null,
            clearAudio: audioPath == null,
          )
        : Flashcard(
            id: _uuid.v4(),
            deckId: deckId,
            type: type,
            front: front.trim(),
            back: back.trim(),
            tags: tags,
            imagePath: imagePath,
            audioPath: audioPath,
            dueDate: DateTime.now(),
            createdAt: DateTime.now(),
          );

    await _storage.upsertCard(card);
    final idx = _cards.indexWhere((c) => c.id == card.id);
    if (idx >= 0) {
      _cards[idx] = card;
    } else {
      _cards.insert(0, card);
    }
    notifyListeners();
    return card;
  }

  Future<int> saveGeneratedDrafts({
    required String deckId,
    required List<GeneratedCardDraft> drafts,
  }) async {
    final now = DateTime.now();
    final newCards = drafts
        .where((d) => d.selected && d.front.trim().isNotEmpty)
        .map(
          (d) => Flashcard(
            id: _uuid.v4(),
            deckId: deckId,
            type: d.type,
            front: d.front.trim(),
            back: d.back.trim(),
            tags: d.tags,
            dueDate: now,
            createdAt: now,
          ),
        )
        .toList();

    if (newCards.isEmpty) return 0;
    await _storage.insertCardsBatch(newCards);
    _cards.insertAll(0, newCards);
    notifyListeners();
    return newCards.length;
  }

  Future<void> deleteCard(String cardId) async {
    await _storage.deleteCard(cardId);
    _cards.removeWhere((c) => c.id == cardId);
    notifyListeners();
  }

  Future<Flashcard> reviewCard(Flashcard card, ReviewRating rating) async {
    final now = DateTime.now();
    final updated = Sm2Scheduler.applyReview(card, rating, now: now);
    await _storage.upsertCard(updated);

    final log = ReviewLog(
      id: _uuid.v4(),
      cardId: card.id,
      deckId: card.deckId,
      rating: rating.value,
      intervalAfterDays: updated.intervalDays,
      reviewedAt: now,
    );
    await _storage.insertReviewLog(log);

    final idx = _cards.indexWhere((c) => c.id == card.id);
    if (idx >= 0) {
      _cards[idx] = updated;
    }
    _logs.insert(0, log);
    notifyListeners();
    return updated;
  }

  Future<void> setDailyGoal(int goal) async {
    _dailyGoal = goal.clamp(5, 200);
    await _storage.prefs.setInt(_prefDailyGoal, _dailyGoal);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await _storage.prefs.setString(_prefThemeMode, mode.name);
    notifyListeners();
  }

  Future<void> setGeminiApiKey(String key) async {
    _geminiApiKey = key.trim();
    await _storage.prefs.setString(_prefGeminiKey, _geminiApiKey);
    notifyListeners();
  }

  Future<String> exportBackupJson() => _storage.exportBackupJson();

  Future<int> importBackupJson(String jsonString) async {
    final count = await _storage.importBackupJson(jsonString);
    _decks = await _storage.loadDecks();
    _cards = await _storage.loadCards();
    notifyListeners();
    return count;
  }

  bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }
}
