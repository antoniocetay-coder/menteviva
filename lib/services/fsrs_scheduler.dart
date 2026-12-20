import 'dart:math' as math;

import '../models/flashcard.dart';

/// Mirrors `core/algorithms/fsrs.py` CardState from ARCE_USMLE.
enum FsrsState {
  newCard(0, 'Novo'),
  learning(1, 'Aprendendo'),
  review(2, 'Revisão'),
  relearning(3, 'Reaprendendo');

  final int code;
  final String label;
  const FsrsState(this.code, this.label);

  static FsrsState fromCode(int code) {
    return FsrsState.values.firstWhere(
      (e) => e.code == code,
      orElse: () => FsrsState.newCard,
    );
  }
}

enum FsrsGrade {
  again(1, 'Again'),
  hard(2, 'Hard'),
  good(3, 'Good'),
  easy(4, 'Easy');

  final int value;
  final String label;
  const FsrsGrade(this.value, this.label);
}

class FsrsTelemetry {
  final double retrievability; // R (0.0..1.0)
  final double stability; // S in days
  final double difficulty; // D (1.0..10.0)
  final FsrsState state;
  final int repetitions;
  final int lapses;
  final double elapsedDays;

  const FsrsTelemetry({
    required this.retrievability,
    required this.stability,
    required this.difficulty,
    required this.state,
    required this.repetitions,
    required this.lapses,
    required this.elapsedDays,
  });
}

class FsrsRatingPreview {
  final FsrsGrade grade;
  final String intervalDisplay;
  final double intervalDays;
  final double newStability;
  final double newDifficulty;
  final FsrsState newState;
  final DateTime dueDate;

  const FsrsRatingPreview({
    required this.grade,
    required this.intervalDisplay,
    required this.intervalDays,
    required this.newStability,
    required this.newDifficulty,
    required this.newState,
    required this.dueDate,
  });
}

class FsrsPreview {
  final FsrsTelemetry telemetry;
  final Map<FsrsGrade, FsrsRatingPreview> ratings;

  const FsrsPreview({
    required this.telemetry,
    required this.ratings,
  });
}

/// Faithful Dart port of ARCE_USMLE `core/algorithms/fsrs.py` (FSRS v4.5/v5).
/// Updated for v3: strictly UTC timestamps + deterministic FNV-1a seed hash.
class FsrsScheduler {
  static const List<double> weights = [
    0.40255, 1.18385, 3.173, 15.69105, // w0..w3 initial stability
    7.1949, 0.5345, // w4, w5 initial difficulty
    1.4604, 0.0046, // w6, w7 difficulty update & mean reversion
    1.54575, 0.1192, 1.01925, // w8..w10 recall stability
    1.9395, 0.11, 0.29605, 2.2698, // w11..w14 forget stability
    0.2315, 2.9898, // w15, w16 hard penalty & easy bonus
  ];

  static const double factor = 19.0 / 81.0;
  static const double decay = -0.5;

  /// Deterministic FNV-1a 32-bit hash so fuzzing stays stable across app runs & platforms.
  static int stableSeed(String cardId, int repetitions, int gradeValue) {
    var hash = 0x811c9dc5;
    for (final unit in cardId.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }
    return (hash + repetitions * 31 + gradeValue * 7) & 0x7fffffff;
  }

  static double calculateRetrievability(double elapsedDays, double stability) {
    if (stability <= 0 || stability.isNaN) return 0.0;
    if (elapsedDays <= 0 || elapsedDays.isNaN) return 1.0;
    return math.pow(1.0 + factor * (elapsedDays / stability), decay).toDouble();
  }

  static double calculateInterval(
    double stability, {
    double desiredRetention = 0.90,
  }) {
    final r = desiredRetention.clamp(0.70, 0.98);
    if (stability <= 0 || stability.isNaN) return 1.0;
    final interval = (1.0 / factor) * stability * (math.pow(r, 1.0 / decay) - 1.0);
    return math.max(0.007, interval);
  }

  static double applyFuzz(double intervalDays, {int? seed}) {
    if (intervalDays < 2.5) return intervalDays;
    final delta = intervalDays < 7.0 ? 1.0 : math.max(1.0, intervalDays * 0.05);
    final rng = seed != null ? math.Random(seed) : math.Random();
    final fuzz = (rng.nextDouble() * 2.0 - 1.0) * delta;
    return _round2(math.max(1.0, intervalDays + fuzz));
  }

  static String formatIntervalHuman(double days) {
    if (days < 0.02) return '<10m';
    if (days < 0.08) return '<1h';
    if (days < 1.0) {
      final hours = math.max(1, (days * 24).round());
      return '${hours}h';
    }
    if (days < 30.0) {
      return '${math.max(1, days.round())}d';
    }
    if (days < 365.0) {
      final months = days / 30.0;
      final rounded = (months * 10).round() / 10;
      if (rounded == rounded.roundToDouble()) return '${rounded.toInt()}m';
      return '${rounded.toStringAsFixed(1)}m';
    }
    final years = ((days / 365.0) * 10).round() / 10;
    if (years == years.roundToDouble()) return '${years.toInt()}a';
    return '${years.toStringAsFixed(1)}a';
  }

  static double _initialStability(int grade) {
    final idx = (grade - 1).clamp(0, 3);
    return math.max(0.1, weights[idx]);
  }

  static double _initialDifficulty(int grade) {
    final d0 = weights[4] - math.exp(weights[5] * (grade - 1)) + 1.0;
    return d0.clamp(1.0, 10.0);
  }

  static double _nextDifficulty(double currentD, int grade) {
    final d0Good = _initialDifficulty(3);
    final nextD = weights[7] * d0Good +
        (1.0 - weights[7]) * (currentD - weights[6] * (grade - 3));
    return nextD.clamp(1.0, 10.0);
  }

  static double _nextRecallStability(
    double currentD,
    double currentS,
    double r,
    int grade,
  ) {
    final safeS = math.max(0.1, currentS);
    final hardPenalty = grade == 2 ? weights[15] : 1.0;
    final easyBonus = grade == 4 ? weights[16] : 1.0;
    final multiplier = 1.0 +
        math.exp(weights[8]) *
            (11.0 - currentD) *
            math.pow(safeS, -weights[9]) *
            (math.exp(weights[10] * (1.0 - r)) - 1.0) *
            hardPenalty *
            easyBonus;
    return math.max(0.1, safeS * multiplier);
  }

  static double _nextForgetStability(
    double currentD,
    double currentS,
    double r,
  ) {
    final safeS = math.max(0.1, currentS);
    final safeD = currentD.clamp(1.0, 10.0);
    final stab = weights[11] *
        math.pow(safeD, -weights[12]) *
        (math.pow(safeS + 1.0, weights[13]) - 1.0) *
        math.exp(weights[14] * (1.0 - r));
    return math.max(0.1, math.min(safeS, stab));
  }

  static FsrsPreview preview({
    required String cardId,
    required double stability,
    required double difficulty,
    required FsrsState state,
    required int repetitions,
    required int lapses,
    DateTime? lastReviewedAt,
    double desiredRetention = 0.90,
    DateTime? now,
  }) {
    final nowUtc = (now ?? DateTime.now()).toUtc();
    final safeStability = stability <= 0 || stability.isNaN ? 1.0 : stability;
    final safeDifficulty = difficulty.isNaN ? 5.0 : difficulty.clamp(1.0, 10.0);

    final elapsedDays = lastReviewedAt != null
        ? math.max(
            0.0,
            nowUtc.difference(lastReviewedAt.toUtc()).inSeconds / 86400.0,
          )
        : 0.0;
    final retrievability = calculateRetrievability(elapsedDays, safeStability);

    final telemetry = FsrsTelemetry(
      retrievability: retrievability,
      stability: safeStability,
      difficulty: safeDifficulty,
      state: state,
      repetitions: repetitions,
      lapses: lapses,
      elapsedDays: elapsedDays,
    );

    final ratings = <FsrsGrade, FsrsRatingPreview>{};

    for (final grade in FsrsGrade.values) {
      late double newD;
      late double newS;
      late FsrsState newState;
      late double rawInterval;

      if (repetitions == 0 || state == FsrsState.newCard) {
        newD = _initialDifficulty(grade.value);
        newS = _initialStability(grade.value);
        switch (grade) {
          case FsrsGrade.again:
            newState = FsrsState.learning;
            rawInterval = 0.007; // ~10 min
            break;
          case FsrsGrade.hard:
            newState = FsrsState.learning;
            rawInterval = 1.0;
            break;
          case FsrsGrade.good:
            newState = FsrsState.review;
            rawInterval = calculateInterval(newS, desiredRetention: desiredRetention);
            break;
          case FsrsGrade.easy:
            newState = FsrsState.review;
            rawInterval = math.max(
              3.0,
              calculateInterval(newS, desiredRetention: desiredRetention) * 1.3,
            );
            break;
        }
      } else {
        newD = _nextDifficulty(safeDifficulty, grade.value);
        switch (grade) {
          case FsrsGrade.again:
            newS = _nextForgetStability(safeDifficulty, safeStability, retrievability);
            newState = FsrsState.relearning;
            rawInterval = 0.007;
            break;
          case FsrsGrade.hard:
            newS = _nextRecallStability(safeDifficulty, safeStability, retrievability, 2);
            newState = FsrsState.review;
            rawInterval = math.max(
              1.0,
              calculateInterval(newS, desiredRetention: desiredRetention) * 0.8,
            );
            break;
          case FsrsGrade.good:
            newS = _nextRecallStability(safeDifficulty, safeStability, retrievability, 3);
            newState = FsrsState.review;
            rawInterval = calculateInterval(newS, desiredRetention: desiredRetention);
            break;
          case FsrsGrade.easy:
            newS = _nextRecallStability(safeDifficulty, safeStability, retrievability, 4);
            newState = FsrsState.review;
            rawInterval = calculateInterval(newS, desiredRetention: desiredRetention);
            break;
        }
      }

      final fuzzed = rawInterval >= 2.5
          ? applyFuzz(rawInterval, seed: stableSeed(cardId, repetitions, grade.value))
          : rawInterval;
      final dueDate = nowUtc.add(
        Duration(seconds: (fuzzed * 86400).round()),
      );

      ratings[grade] = FsrsRatingPreview(
        grade: grade,
        intervalDisplay: formatIntervalHuman(fuzzed),
        intervalDays: _round2(fuzzed),
        newStability: _round2(newS),
        newDifficulty: _round2(newD),
        newState: newState,
        dueDate: dueDate,
      );
    }

    return FsrsPreview(telemetry: telemetry, ratings: ratings);
  }

  /// Projects daily review workload over the next [days] days based on current due dates.
  static List<int> predictWorkload(
    List<Flashcard> cards, {
    int days = 30,
    DateTime? now,
  }) {
    final start = (now ?? DateTime.now()).toUtc();
    final today = DateTime.utc(start.year, start.month, start.day);
    final counts = List<int>.filled(days, 0);

    for (final c in cards) {
      final dueUtc = c.dueDate.toUtc();
      final dueDay = DateTime.utc(dueUtc.year, dueUtc.month, dueUtc.day);
      final diff = dueDay.difference(today).inDays;
      if (diff <= 0) {
        counts[0] += 1;
      } else if (diff < days) {
        counts[diff] += 1;
      }
    }
    return counts;
  }

  static double _round2(double v) => (v * 100).round() / 100;
}
