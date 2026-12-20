import '../models/deck.dart';
import '../models/flashcard.dart';

class SeedData {
  static List<Deck> initialDecks() {
    final now = DateTime.now();
    return [
      Deck(
        id: 'Cardiovascular',
        name: 'Cardiovascular',
        description: 'Coronary anatomy, ACS, heart failure, arrhythmias & murmurs.',
        emoji: '❤️',
        colorValue: 0xFFEF4444,
        tags: const ['usmle', 'step1', 'cardio'],
        createdAt: now.subtract(const Duration(days: 6)),
      ),
      Deck(
        id: 'Microbiology',
        name: 'Microbiology',
        description: 'High-yield bacteriology, virology, mycology & parasitology.',
        emoji: '🦠',
        colorValue: 0xFF10B981,
        tags: const ['usmle', 'step1', 'micro'],
        createdAt: now.subtract(const Duration(days: 5)),
      ),
      Deck(
        id: 'Renal',
        name: 'Renal',
        description: 'Acid-base, nephritic/nephrotic syndromes & diuretics.',
        emoji: '🫘',
        colorValue: 0xFF0EA5E9,
        tags: const ['usmle', 'step1', 'renal'],
        createdAt: now.subtract(const Duration(days: 4)),
      ),
      Deck(
        id: 'Endocrine',
        name: 'Endocrine',
        description: 'Thyroid, adrenal, pituitary & calcium homeostasis.',
        emoji: '🦋',
        colorValue: 0xFFF59E0B,
        tags: const ['usmle', 'step1', 'endocrine'],
        createdAt: now.subtract(const Duration(days: 3)),
      ),
      Deck(
        id: 'Neurology',
        name: 'Neurology',
        description: 'Brainstem syndromes, stroke localization & cranial nerves.',
        emoji: '🧠',
        colorValue: 0xFF8B5CF6,
        tags: const ['usmle', 'step1', 'neuro'],
        createdAt: now.subtract(const Duration(days: 2)),
      ),
    ];
  }

  static List<Flashcard> initialCards() {
    final now = DateTime.now();
    final past = now.subtract(const Duration(hours: 2));

    return [
      Flashcard(
        id: 'usmle_cardio_1',
        deckId: 'Cardiovascular',
        type: CardType.basic,
        front: 'Patient 5–10 days post-MI presents with acute shock, distant heart sounds, and pulsus paradoxus. Most likely complication?',
        back: 'Ventricular Free Wall Rupture → hemopericardium / cardiac tamponade.\n\nHigh-yield: Most commonly occurs 5–14 days after transmural MI (macrophage phase).',
        tags: const ['STEMI', 'complications', 'high-yield'],
        dueDate: past,
        createdAt: now.subtract(const Duration(days: 6)),
      ),
      Flashcard(
        id: 'usmle_cardio_2',
        deckId: 'Cardiovascular',
        type: CardType.cloze,
        front: 'Dressler syndrome is an autoimmune pericarditis occurring {{c1::2–6 weeks}} post-MI and is treated with {{c1::NSAIDs/aspirin + colchicine}}.',
        back: 'Fibrinous pericarditis with diffuse ST elevations and PR depression.',
        tags: const ['Dressler Syndrome', 'pericarditis'],
        dueDate: past,
        createdAt: now.subtract(const Duration(days: 5)),
      ),
      Flashcard(
        id: 'usmle_cardio_3',
        deckId: 'Cardiovascular',
        type: CardType.basic,
        front: 'Which coronary artery most commonly supplies the AV node in right-dominant hearts?',
        back: 'Right Coronary Artery (RCA) via the posterior descending artery (PDA).\n\nClinical pearl: Inferior MI → AV block.',
        tags: const ['Coronary Circulation', 'anatomy'],
        dueDate: past,
        createdAt: now.subtract(const Duration(days: 4)),
      ),
      Flashcard(
        id: 'usmle_micro_1',
        deckId: 'Microbiology',
        type: CardType.cloze,
        front: 'Staphylococcus aureus causes MRSA resistance via an altered {{c1::PBP2a}} encoded by the {{c1::mecA}} gene.',
        back: 'Treat serious MRSA infections with vancomycin, daptomycin (not pneumonia!), or linezolid.',
        tags: const ['MRSA', 'bacteriology', 'high-yield'],
        dueDate: past,
        createdAt: now.subtract(const Duration(days: 5)),
      ),
      Flashcard(
        id: 'usmle_micro_2',
        deckId: 'Microbiology',
        type: CardType.basic,
        front: 'Gram-positive coccus in pairs/chains, catalase (-), α-hemolytic, optochin-sensitive, bile-soluble. Organism?',
        back: 'Streptococcus pneumoniae.\n\nVirulence factor: polysaccharide capsule (IgA protease). Classic "rusty" sputum.',
        tags: const ['bacteriology', 'pneumonia'],
        dueDate: past,
        createdAt: now.subtract(const Duration(days: 4)),
      ),
      Flashcard(
        id: 'usmle_renal_1',
        deckId: 'Renal',
        type: CardType.cloze,
        front: 'Loop diuretics inhibit the {{c1::Na-K-2Cl}} cotransporter in the {{c1::thick ascending limb}} of the loop of Henle.',
        back: 'Adverse effects ("OH DANG"): Ototoxicity, Hypokalemia, Dehydration, Allergy (sulfa), Nephritis, Gout.',
        tags: const ['diuretics', 'pharmacology'],
        dueDate: past,
        createdAt: now.subtract(const Duration(days: 4)),
      ),
      Flashcard(
        id: 'usmle_renal_2',
        deckId: 'Renal',
        type: CardType.basic,
        front: 'What is Winter\'s formula for expected compensation in metabolic acidosis?',
        back: 'Expected PaCO₂ = 1.5 × [HCO₃⁻] + 8 ± 2.\n\nIf measured PaCO₂ > expected → concomitant respiratory acidosis.',
        tags: const ['acid-base', 'high-yield'],
        dueDate: past,
        createdAt: now.subtract(const Duration(days: 3)),
      ),
      Flashcard(
        id: 'usmle_endo_1',
        deckId: 'Endocrine',
        type: CardType.basic,
        front: 'Hypertension, hypokalemia, metabolic alkalosis, high aldosterone, LOW renin. Diagnosis?',
        back: 'Primary hyperaldosteronism (Conn syndrome).\n\nMost commonly caused by a unilateral adrenal adenoma or bilateral hyperplasia.',
        tags: const ['adrenal', 'endocrine'],
        dueDate: past,
        createdAt: now.subtract(const Duration(days: 3)),
      ),
      Flashcard(
        id: 'usmle_neuro_1',
        deckId: 'Neurology',
        type: CardType.cloze,
        front: 'Lateral medullary (Wallenberg) syndrome is caused by occlusion of the {{c1::PICA}} and classically presents with {{c1::dysphagia/hoarseness}} (nucleus ambiguus).',
        back: 'Also causes ipsilateral Horner syndrome, ipsilateral facial pain/temp loss, contralateral body pain/temp loss, and vertigo.',
        tags: const ['stroke', 'brainstem', 'high-yield'],
        dueDate: past,
        createdAt: now.subtract(const Duration(days: 2)),
      ),
    ];
  }
}
