/// Mirrors `core/algorithms/mastery.py` from ARCE_USMLE with strongly-typed enums
/// (eliminating fragile localized string matching).
enum MasteryLevel {
  newTopic('Novo'),
  learning('Aprendendo'),
  consolidated('Consolidado'),
  mastered('Dominado');

  final String label;
  const MasteryLevel(this.label);
}

enum StudyConfidence {
  blindGuess('Chute Cego'),
  unsure('Em Dúvida'),
  certain('Certeza Absoluta');

  final String label;
  const StudyConfidence(this.label);
}

enum ItemDifficulty {
  easy('Fácil', 0.64),
  medium('Médio', 0.89),
  hard('Difícil', 0.99);

  final String label;
  final double masteryCap;
  const ItemDifficulty(this.label, this.masteryCap);
}

class BktEngine {
  static double updateBkt({
    required double probability,
    required bool isCorrect,
    StudyConfidence confidence = StudyConfidence.unsure,
    ItemDifficulty difficulty = ItemDifficulty.medium,
  }) {
    final safeProb = probability.clamp(0.001, 0.999);
    final slip = confidence == StudyConfidence.certain ? 0.10 : 0.15;
    final guess = confidence == StudyConfidence.blindGuess ? 0.20 : 0.10;
    const learning = 0.10;

    final updated = isCorrect
        ? (safeProb * (1 - slip)) /
            (safeProb * (1 - slip) + (1 - safeProb) * guess)
        : (safeProb * slip) /
            (safeProb * slip + (1 - safeProb) * (1 - guess));

    final newProb = updated + (1 - updated) * learning;
    return newProb.clamp(0.001, difficulty.masteryCap);
  }

  static MasteryLevel classifyMastery(double? probability) {
    if (probability == null || probability < 0.30) return MasteryLevel.newTopic;
    if (probability < 0.65) return MasteryLevel.learning;
    if (probability < 0.90) return MasteryLevel.consolidated;
    return MasteryLevel.mastered;
  }

  /// Estimates Step 1 pass probability (0..1) from mean BKT mastery and accuracy.
  static double estimateStep1PassProbability({
    required double meanMastery,
    required double recentAccuracy,
  }) {
    final blended = (meanMastery * 0.65) + (recentAccuracy * 0.35);
    // Logistic-like smooth curve centered near 0.55 mastery
    final score = ((blended - 0.15) / 0.72).clamp(0.05, 0.99);
    return double.parse(score.toStringAsFixed(2));
  }

  /// Estimates Step 2 CK projected score (190..275) for trend tracking.
  static int estimateStep2CkScore({
    required double meanMastery,
    required double recentAccuracy,
  }) {
    final blended = (meanMastery * 0.60) + (recentAccuracy * 0.40);
    return (195 + (blended * 75)).round().clamp(195, 275);
  }
}
