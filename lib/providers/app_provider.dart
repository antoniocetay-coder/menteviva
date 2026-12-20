import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

import '../models/deck.dart';
import '../models/discrimination_drill.dart';
import '../models/flashcard.dart';
import '../models/mnemonic.dart';
import '../models/question.dart';
import '../models/review_log.dart';
import '../services/ai_card_generator.dart';
import '../services/bkt_engine.dart';
import '../services/fsrs_scheduler.dart';
import '../services/ontology_engine.dart';
import '../services/storage_service.dart';
import '../services/usmle_taxonomy_service.dart';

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
  static const _prefDailyGoal = 'arce_daily_goal';
  static const _prefThemeMode = 'arce_theme_mode';
  static const _legacyGeminiKey = 'arce_gemini_key';
  static const _secureGeminiKey = 'arce_secure_gemini_key';
  static const _prefDesiredRetention = 'arce_desired_retention';
  static const _prefShowTelemetry = 'arce_show_telemetry';
  static const _prefMaxNewCards = 'arce_max_new_cards';
  static const _prefMaxAgainRepeats = 'arce_max_again_repeats';
  static const _prefExamDate = 'arce_exam_date';
  static const _prefErrorQuestionIds = 'arce_error_question_ids';
  static const _prefErrorStreaks = 'arce_error_streaks';

  final StorageService _storage;
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  final UsmleTaxonomyService taxonomy = UsmleTaxonomyService();
  final _uuid = const Uuid();

  List<Deck> _decks = [];
  List<Flashcard> _cards = [];
  List<ReviewLog> _logs = [];
  List<UsmleQuestion> _questions = [];
  List<DiscriminationDrill> _drills = [];
  List<MnemonicEntry> _mnemonics = [];
  Map<String, double> _systemMastery = {};
  Set<String> _errorQuestionIds = {};
  Map<String, int> _errorStreaks = {};
  bool _initialized = false;

  int _dailyGoal = 25;
  int _maxNewCardsPerDay = 20;
  int _maxAgainRepeats = 2;
  bool _showTelemetry = false; // Zen mode default (reduces extraneous cognitive load)
  double _desiredRetention = 0.90;
  DateTime? _examDate;
  ThemeMode _themeMode = ThemeMode.system;
  String _geminiApiKey = '';

  AppProvider(this._storage);

  bool get initialized => _initialized;
  List<Deck> get decks => List.unmodifiable(_decks);
  List<Flashcard> get cards => List.unmodifiable(_cards);
  List<ReviewLog> get logs => List.unmodifiable(_logs);
  List<UsmleQuestion> get questions => List.unmodifiable(_questions);
  List<UsmleQuestion> get errorQuestions =>
      _questions.where((q) => _errorQuestionIds.contains(q.id)).toList();
  Set<String> get errorQuestionIds => Set.unmodifiable(_errorQuestionIds);
  int errorStreakFor(String questionId) => _errorStreaks[questionId] ?? 0;
  List<DiscriminationDrill> get drills => List.unmodifiable(_drills);
  List<MnemonicEntry> get mnemonics => List.unmodifiable(_mnemonics);
  Map<String, double> get systemMastery => Map.unmodifiable(_systemMastery);
  int get dailyGoal => _dailyGoal;
  int get maxNewCardsPerDay => _maxNewCardsPerDay;
  int get maxAgainRepeats => _maxAgainRepeats;
  bool get showTelemetry => _showTelemetry;
  double get desiredRetention => _desiredRetention;
  DateTime? get examDate => _examDate;
  int? get daysUntilExam {
    if (_examDate == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final target = DateTime(_examDate!.year, _examDate!.month, _examDate!.day);
    return target.difference(today).inDays;
  }

  ThemeMode get themeMode => _themeMode;
  String get geminiApiKey => _geminiApiKey;

  Future<void> init() async {
    await _storage.init();
    await taxonomy.load();

    _decks = await _storage.loadDecks();
    _cards = await _storage.loadCards();
    _logs = await _storage.loadReviewLogs();
    _questions = await _storage.loadQuestions();
    _drills = await _storage.loadDrills();
    _mnemonics = await _storage.loadMnemonics();
    _systemMastery = await _storage.loadSystemMastery();

    final prefs = _storage.prefs;
    _dailyGoal = prefs.getInt(_prefDailyGoal) ?? 25;
    _maxNewCardsPerDay = (prefs.getInt(_prefMaxNewCards) ?? 20).clamp(5, 80);
    _maxAgainRepeats = (prefs.getInt(_prefMaxAgainRepeats) ?? 2).clamp(1, 3);
    _showTelemetry = prefs.getBool(_prefShowTelemetry) ?? false;
    _desiredRetention =
        (prefs.getDouble(_prefDesiredRetention) ?? 0.90).clamp(0.75, 0.97);
    final rawExam = prefs.getString(_prefExamDate);
    _examDate = rawExam != null ? DateTime.tryParse(rawExam) : null;

    // Load Error Log and automatically prune orphan IDs
    final validQuestionIds = _questions.map((q) => q.id).toSet();
    _errorQuestionIds = (prefs.getStringList(_prefErrorQuestionIds) ?? [])
        .where(validQuestionIds.contains)
        .toSet();
    final rawStreaks = prefs.getStringList(_prefErrorStreaks) ?? [];
    _errorStreaks = {};
    for (final entry in rawStreaks) {
      final parts = entry.split(':');
      if (parts.length == 2 && validQuestionIds.contains(parts[0])) {
        _errorStreaks[parts[0]] = int.tryParse(parts[1]) ?? 0;
      }
    }

    // Load Gemini key securely (migrate legacy plaintext key if present)
    try {
      _geminiApiKey = (await _secureStorage.read(key: _secureGeminiKey)) ?? '';
      if (_geminiApiKey.isEmpty) {
        final legacy = prefs.getString(_legacyGeminiKey) ?? '';
        if (legacy.isNotEmpty) {
          _geminiApiKey = legacy;
          await _secureStorage.write(key: _secureGeminiKey, value: legacy);
          await prefs.remove(_legacyGeminiKey);
        }
      }
    } catch (_) {
      _geminiApiKey = prefs.getString(_legacyGeminiKey) ?? '';
    }

    final themeStr = prefs.getString(_prefThemeMode) ?? 'system';
    _themeMode = ThemeMode.values.firstWhere(
      (e) => e.name == themeStr,
      orElse: () => ThemeMode.system,
    );

    _initialized = true;
    notifyListeners();
  }

  double masteryForSystem(String deckId) {
    return _systemMastery[deckId] ?? 0.25;
  }

  double get averageMastery {
    if (_decks.isEmpty) return 0;
    final sum = _decks.fold<double>(0, (acc, d) => acc + masteryForSystem(d.id));
    return sum / _decks.length;
  }

  double get step1PassProbability => BktEngine.estimateStep1PassProbability(
        meanMastery: averageMastery,
        recentAccuracy: _logs.isEmpty ? 0.5 : overallAccuracy,
      );

  int get step2CkProjectedScore => BktEngine.estimateStep2CkScore(
        meanMastery: averageMastery,
        recentAccuracy: _logs.isEmpty ? 0.5 : overallAccuracy,
      );

  List<Deck> get weakSystems {
    final sorted = List<Deck>.from(_decks)
      ..sort((a, b) => masteryForSystem(a.id).compareTo(masteryForSystem(b.id)));
    return sorted;
  }

  List<int> get workloadForecast30d =>
      FsrsScheduler.predictWorkload(_cards, days: 30);

  List<ConceptHeat> get priorityConcepts => OntologyEngine.topPriorityConcepts(
        taxonomy: taxonomy,
        systemMastery: _systemMastery,
        limit: 8,
      );

  Set<String> get existingCardFronts => _cards.map((c) => c.front).toSet();

  List<String> get allTags {
    final tags = <String>{};
    for (final d in _decks) {
      tags.addAll(d.tags);
    }
    for (final c in _cards) {
      tags.addAll(c.tags);
    }
    return tags.toList()..sort();
  }

  List<Flashcard> cardsForDeck(String deckId) {
    return _cards.where((c) => c.deckId == deckId).toList();
  }

  List<Flashcard> dueCardsForDeck(String deckId) {
    final now = DateTime.now().toUtc();
    return _cards.where((c) => c.deckId == deckId && c.isDue(now)).toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
  }

  List<Flashcard> allDueCards() {
    final now = DateTime.now().toUtc();
    final reviews = _cards
        .where((c) => c.status != CardStatus.newCard && c.isDue(now))
        .toList()
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));

    final byDeck = <String, List<Flashcard>>{};
    for (final c in _cards) {
      if (c.status == CardStatus.newCard && c.isDue(now)) {
        byDeck.putIfAbsent(c.deckId, () => []).add(c);
      }
    }

    // Order decks from weakest BKT mastery to strongest
    final orderedDeckIds = byDeck.keys.toList()
      ..sort((a, b) => masteryForSystem(a).compareTo(masteryForSystem(b)));

    final selectedNew = <Flashcard>[];
    var round = 0;
    while (selectedNew.length < _maxNewCardsPerDay) {
      var addedInRound = false;
      for (final deckId in orderedDeckIds) {
        final bucket = byDeck[deckId]!;
        if (round < bucket.length) {
          selectedNew.add(bucket[round]);
          addedInRound = true;
          if (selectedNew.length >= _maxNewCardsPerDay) break;
        }
      }
      if (!addedInRound) break;
      round++;
    }

    return [...reviews, ...selectedNew];
  }

  DeckStats statsForDeck(String deckId) {
    return _computeStats(cardsForDeck(deckId), DateTime.now().toUtc());
  }

  DeckStats globalStats() {
    return _computeStats(_cards, DateTime.now().toUtc());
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
    return _logs.where((l) => _isSameDay(l.reviewedAt.toLocal(), now)).length;
  }

  int get currentStreak {
    if (_logs.isEmpty) return 0;
    final studyDays = <DateTime>{};
    for (final log in _logs) {
      final local = log.reviewedAt.toLocal();
      studyDays.add(DateTime(local.year, local.month, local.day));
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

  List<MapEntry<DateTime, int>> get last7DaysActivity {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return List.generate(7, (i) {
      final day = today.subtract(Duration(days: 6 - i));
      final count =
          _logs.where((l) => _isSameDay(l.reviewedAt.toLocal(), day)).length;
      return MapEntry(day, count);
    });
  }

  /// Returns counts for the last 84 days (12 weeks) for the study heatmap.
  List<int> get heatmap84Days {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return List.generate(84, (i) {
      final day = today.subtract(Duration(days: 83 - i));
      return _logs.where((l) => _isSameDay(l.reviewedAt.toLocal(), day)).length;
    });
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

  FsrsPreview previewCard(Flashcard card, {DateTime? now}) {
    return FsrsScheduler.preview(
      cardId: card.id,
      stability: card.stability,
      difficulty: card.difficulty,
      state: FsrsState.fromCode(card.fsrsState),
      repetitions: card.repetitions,
      lapses: card.lapses,
      lastReviewedAt: card.lastReviewedAt,
      desiredRetention: _desiredRetention,
      now: now,
    );
  }

  Future<Deck> ensureDeckForSystem(UsmleSystemInfo info) async {
    final existing = deckById(info.key);
    if (existing != null) return existing;
    return saveDeck(
      existingId: info.key,
      name: info.displayName,
      description: '${info.totalConcepts} conceitos na taxonomia USMLE.',
      emoji: info.emoji,
      colorValue: info.colorValue,
      tags: ['usmle', info.key.toLowerCase()],
    );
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
          ? (deckById(existingId)?.createdAt ?? DateTime.now().toUtc())
          : DateTime.now().toUtc(),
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
    _systemMastery.remove(deckId);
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
            dueDate: DateTime.now().toUtc(),
            createdAt: DateTime.now().toUtc(),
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
    final now = DateTime.now().toUtc();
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

  Future<Flashcard> reviewCardFsrs(
    Flashcard card,
    FsrsGrade grade, {
    StudyConfidence confidence = StudyConfidence.unsure,
  }) async {
    final now = DateTime.now().toUtc();
    final preview = previewCard(card, now: now);
    final chosen = preview.ratings[grade]!;

    final intervalInt = chosen.intervalDays < 1.0 ? 0 : chosen.intervalDays.round();
    final newStatus = switch (chosen.newState) {
      FsrsState.newCard => CardStatus.newCard,
      FsrsState.learning => CardStatus.learning,
      FsrsState.relearning => CardStatus.learning,
      FsrsState.review =>
        chosen.newStability >= 21.0 ? CardStatus.mastered : CardStatus.review,
    };

    final updated = card.copyWith(
      stability: chosen.newStability,
      difficulty: chosen.newDifficulty,
      fsrsState: chosen.newState.code,
      intervalDays: intervalInt,
      repetitions: card.repetitions + 1,
      lapses: card.lapses + (grade == FsrsGrade.again ? 1 : 0),
      dueDate: chosen.dueDate,
      status: newStatus,
      lastReviewedAt: now,
    );

    await _storage.upsertCard(updated);

    final log = ReviewLog(
      id: _uuid.v4(),
      cardId: card.id,
      deckId: card.deckId,
      rating: grade.value,
      intervalAfterDays: intervalInt,
      reviewedAt: now,
    );
    await _storage.insertReviewLog(log);

    final currentProb = masteryForSystem(card.deckId);
    final isCorrect = grade == FsrsGrade.good || grade == FsrsGrade.easy;
    final bktDiff = grade == FsrsGrade.easy
        ? ItemDifficulty.hard
        : (grade == FsrsGrade.hard ? ItemDifficulty.easy : ItemDifficulty.medium);
    final nextProb = BktEngine.updateBkt(
      probability: currentProb,
      isCorrect: isCorrect,
      confidence: confidence,
      difficulty: bktDiff,
    );
    _systemMastery[card.deckId] = nextProb;
    await _storage.upsertSystemMastery(card.deckId, nextProb);

    final idx = _cards.indexWhere((c) => c.id == card.id);
    if (idx >= 0) _cards[idx] = updated;
    _logs.insert(0, log);
    notifyListeners();
    return updated;
  }

  /// Updates BKT mastery, review logs, and Error Log when answering a vignette or drill.
  Future<void> recordPracticeAttempt({
    required String systemId,
    required String itemId,
    required bool isCorrect,
    StudyConfidence confidence = StudyConfidence.unsure,
    ItemDifficulty difficulty = ItemDifficulty.medium,
    bool isQuestion = false,
  }) async {
    final now = DateTime.now().toUtc();
    final nextProb = BktEngine.updateBkt(
      probability: masteryForSystem(systemId),
      isCorrect: isCorrect,
      confidence: confidence,
      difficulty: difficulty,
    );
    _systemMastery[systemId] = nextProb;
    await _storage.upsertSystemMastery(systemId, nextProb);

    if (isQuestion) {
      if (isCorrect) {
        if (_errorQuestionIds.contains(itemId)) {
          final nextStreak = (_errorStreaks[itemId] ?? 0) + 1;
          if (nextStreak >= 2) {
            _errorQuestionIds.remove(itemId);
            _errorStreaks.remove(itemId);
          } else {
            _errorStreaks[itemId] = nextStreak;
          }
        }
      } else {
        _errorQuestionIds.add(itemId);
        _errorStreaks[itemId] = 0;
      }
      await _storage.prefs
          .setStringList(_prefErrorQuestionIds, _errorQuestionIds.toList());
      await _storage.prefs.setStringList(
        _prefErrorStreaks,
        _errorStreaks.entries.map((e) => '${e.key}:${e.value}').toList(),
      );
    }

    final log = ReviewLog(
      id: _uuid.v4(),
      cardId: itemId,
      deckId: systemId,
      rating: isCorrect ? 3 : 1,
      intervalAfterDays: 0,
      reviewedAt: now,
    );
    await _storage.insertReviewLog(log);
    _logs.insert(0, log);
    notifyListeners();
  }

  Future<void> addMnemonic({
    required String systemId,
    required String title,
    String mechanism = '',
    required String content,
    required String concept,
  }) async {
    final entry = MnemonicEntry(
      id: _uuid.v4(),
      systemId: systemId,
      title: title.trim(),
      mechanism: mechanism.trim(),
      content: content.trim(),
      concept: concept.trim(),
      tags: const ['custom'],
    );
    await _storage.upsertMnemonic(entry);
    _mnemonics.insert(0, entry);
    notifyListeners();
  }

  Future<void> setDailyGoal(int goal) async {
    _dailyGoal = goal.clamp(5, 200);
    await _storage.prefs.setInt(_prefDailyGoal, _dailyGoal);
    notifyListeners();
  }

  Future<void> setMaxNewCardsPerDay(int cap) async {
    _maxNewCardsPerDay = cap.clamp(5, 80);
    await _storage.prefs.setInt(_prefMaxNewCards, _maxNewCardsPerDay);
    notifyListeners();
  }

  Future<void> setMaxAgainRepeats(int value) async {
    _maxAgainRepeats = value.clamp(1, 3);
    await _storage.prefs.setInt(_prefMaxAgainRepeats, _maxAgainRepeats);
    notifyListeners();
  }

  Future<void> setShowTelemetry(bool value) async {
    _showTelemetry = value;
    await _storage.prefs.setBool(_prefShowTelemetry, _showTelemetry);
    notifyListeners();
  }

  Future<void> setExamDate(DateTime? date) async {
    _examDate = date;
    if (date == null) {
      await _storage.prefs.remove(_prefExamDate);
    } else {
      await _storage.prefs.setString(_prefExamDate, date.toIso8601String());
    }
    notifyListeners();
  }

  Future<void> setDesiredRetention(double value) async {
    _desiredRetention = value.clamp(0.75, 0.97);
    await _storage.prefs.setDouble(_prefDesiredRetention, _desiredRetention);
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    await _storage.prefs.setString(_prefThemeMode, mode.name);
    notifyListeners();
  }

  Future<void> setGeminiApiKey(String key) async {
    _geminiApiKey = key.trim();
    try {
      await _secureStorage.write(key: _secureGeminiKey, value: _geminiApiKey);
      await _storage.prefs.remove(_legacyGeminiKey);
    } catch (_) {
      await _storage.prefs.setString(_legacyGeminiKey, _geminiApiKey);
    }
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
