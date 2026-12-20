import '../services/usmle_taxonomy_service.dart';

class ConceptHeat {
  final String concept;
  final double heat; // 0.0 (calm) .. 1.0 (critical gap)
  final List<String> prerequisites;

  const ConceptHeat({
    required this.concept,
    required this.heat,
    required this.prerequisites,
  });
}

/// Lightweight Dart port of ARCE_USMLE `diffusion_engine.py` / `ontology_brain.py`.
/// Propagates deficit "heat" from weak systems onto prerequisite concepts.
class OntologyEngine {
  static Map<String, double> computeConceptHeat({
    required UsmleTaxonomyService taxonomy,
    required Map<String, double> systemMastery,
  }) {
    final heat = <String, double>{};

    // Seed initial heat from system mastery gaps
    for (final sys in taxonomy.systems) {
      final prob = systemMastery[sys.key] ?? 0.25;
      final gap = (1.0 - prob).clamp(0.0, 1.0);
      for (final list in sys.subgroups.values) {
        for (final concept in list) {
          final hasPrereqs = taxonomy.prerequisitesFor(concept).isNotEmpty;
          // Prioritize mapped high-yield concepts slightly higher
          heat[concept] = (gap * (hasPrereqs ? 1.0 : 0.65)).clamp(0.0, 1.0);
        }
      }
    }

    // One-pass prerequisite diffusion: weak target heats up its foundations
    taxonomy.prerequisites.forEach((concept, prereqs) {
      final sourceHeat = heat[concept] ?? 0.5;
      final propagated = sourceHeat * 0.55;
      for (final p in prereqs) {
        final prev = heat[p] ?? 0.25;
        heat[p] = (prev + propagated * 0.45).clamp(0.0, 1.0);
      }
    });

    return heat;
  }

  static List<ConceptHeat> topPriorityConcepts({
    required UsmleTaxonomyService taxonomy,
    required Map<String, double> systemMastery,
    int limit = 8,
  }) {
    final heatMap = computeConceptHeat(
      taxonomy: taxonomy,
      systemMastery: systemMastery,
    );

    final items = taxonomy.prerequisites.entries.map((entry) {
      return ConceptHeat(
        concept: entry.key,
        heat: heatMap[entry.key] ?? 0.5,
        prerequisites: entry.value,
      );
    }).toList()
      ..sort((a, b) => b.heat.compareTo(a.heat));

    return items.take(limit).toList();
  }
}
