/// Mirrors `core/algorithms/discrimination_drill.py` from ARCE_USMLE.
class DiscriminationDrill {
  final String id;
  final String systemId;
  final String conceptA;
  final String conceptB;
  final String promptClue;
  final String correctConcept; // Must match conceptA or conceptB
  final String pivotExplanation;

  const DiscriminationDrill({
    required this.id,
    required this.systemId,
    required this.conceptA,
    required this.conceptB,
    required this.promptClue,
    required this.correctConcept,
    required this.pivotExplanation,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'systemId': systemId,
      'conceptA': conceptA,
      'conceptB': conceptB,
      'promptClue': promptClue,
      'correctConcept': correctConcept,
      'pivotExplanation': pivotExplanation,
    };
  }

  factory DiscriminationDrill.fromMap(Map<String, dynamic> map) {
    return DiscriminationDrill(
      id: map['id'] as String,
      systemId: map['systemId'] as String,
      conceptA: map['conceptA'] as String,
      conceptB: map['conceptB'] as String,
      promptClue: map['promptClue'] as String,
      correctConcept: map['correctConcept'] as String,
      pivotExplanation: map['pivotExplanation'] as String,
    );
  }
}
