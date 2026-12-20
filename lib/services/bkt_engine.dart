/// Mirrors `core/algorithms/mastery.py` from ARCE_USMLE.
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

class BktEngine {
  static double updateBkt({
    required double probability,
    required bool isCorrect,
    StudyConfidence confidence = StudyConfidence.unsure,
    String difficulty = 'Médio',
  }) {
    final slip = confidence == StudyConfidence.certain ? 0.10 : 0.15;
    final guess = confidence == StudyConfidence.blindGuess ? 0.20 : 0.10;
    const learning = 0.10;

    final updated = isCorrect
        ? (probability * (1 - slip)) /
            (probability * (1 - slip) + (1 - probability) * guess)
        : (probability * slip) /
            (probability * slip + (1 - probability) * (1 - guess));

    final newProb = updated + (1 - updated) * learning;

    if (difficulty == 'Fácil') {
      return newProb.clamp(0.01, 0.64);
    } else if (difficulty == 'Médio') {
      return newProb.clamp(0.01, 0.89);
    }
    return newProb.clamp(0.01, 0.99);
  }

  static MasteryLevel classifyMastery(double? probability) {
    if (probability == null || probability < 0.30) return MasteryLevel.newTopic;
    if (probability < 0.65) return MasteryLevel.learning;
    if (probability < 0.90) return MasteryLevel.consolidated;
    return MasteryLevel.mastered;
  }
}
