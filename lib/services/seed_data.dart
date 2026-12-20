import '../models/deck.dart';
import '../models/discrimination_drill.dart';
import '../models/flashcard.dart';
import '../models/mnemonic.dart';
import '../models/question.dart';
import '../services/bkt_engine.dart';

class SeedData {
  static List<Deck> initialDecks() {
    final now = DateTime.now().toUtc();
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
    final now = DateTime.now().toUtc();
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

  static List<UsmleQuestion> initialQuestions() {
    final now = DateTime.now().toUtc();
    return [
      UsmleQuestion(
        id: 'q_cardio_1',
        systemId: 'Cardiovascular',
        concept: 'Cardiac Tamponade',
        vignette:
            'A 62-year-old man presents 6 days after an anterior wall STEMI with sudden hypotension (76/48 mmHg), jugular venous distension, and muffled heart sounds. Inspiratory systolic blood pressure drops by 18 mmHg. What is the underlying mechanism of his hypotension?',
        options: const [
          'Severe mitral regurgitation from papillary muscle rupture',
          'Impaired ventricular filling due to hemopericardium',
          'Left-to-right shunt across interventricular septum',
          'Acute complete heart block from AV nodal ischemia',
          'Autoimmune fibrinous pericarditis',
        ],
        correctIndex: 1,
        explanation:
            'Beck triad (hypotension, JVD, muffled heart sounds) + pulsus paradoxus (>10 mmHg drop) 5–10 days post-MI points to ventricular free wall rupture causing hemopericardium and cardiac tamponade → impaired diastolic ventricular filling.',
        optionExplanations: const {
          0: 'Papillary muscle rupture causes a new holosystolic murmur and acute pulmonary edema (2–7 days post-MI), not pulsus paradoxus.',
          2: 'Ventricular septal rupture causes a harsh holosystolic murmur at the LLSB with a step-up in RV O₂ saturation.',
          3: 'AV block causes bradycardia without JVD/muffled heart sounds.',
          4: 'Dressler syndrome occurs 2–6 weeks post-MI and rarely causes acute shock.',
        },
        difficulty: ItemDifficulty.medium,
        createdAt: now,
      ),
      UsmleQuestion(
        id: 'q_renal_1',
        systemId: 'Renal',
        concept: 'Prerenal Azotemia vs ATN',
        vignette:
            'A 70-year-old woman with sepsis develops oliguria. Labs show BUN 44 mg/dL, Cr 2.6 mg/dL, urine sodium 54 mEq/L, FENa 3.2%, and muddy brown granular casts on urinalysis. Which diagnosis is most likely?',
        options: const [
          'Prerenal azotemia',
          'Acute tubular necrosis (ATN)',
          'Acute interstitial nephritis (AIN)',
          'Minimal change disease',
          'Postrenal obstruction',
        ],
        correctIndex: 1,
        explanation:
            'FENa > 2%, UNa > 40 mEq/L, BUN:Cr < 15:1, and muddy brown granular casts are hallmark findings of intrinsic tubular injury (ATN).',
        optionExplanations: const {
          0: 'Prerenal shows FENa < 1%, UNa < 20 mEq/L, and hyaline casts.',
          2: 'AIN classically shows WBC casts, eosinophiluria, rash, and fever after drugs.',
          3: 'Minimal change disease causes nephrotic-range proteinuria without granular casts.',
          4: 'Postrenal obstruction causes hydronephrosis on ultrasound.',
        },
        difficulty: ItemDifficulty.medium,
        createdAt: now,
      ),
      UsmleQuestion(
        id: 'q_micro_1',
        systemId: 'Microbiology',
        concept: 'MRSA',
        vignette:
            'A hospitalized patient develops bacteremia with a gram-positive coccus in clusters that is catalase-positive and coagulase-positive. It is resistant to oxacillin. Which antibiotic should be AVOIDED if this patient also has ventilator-associated pneumonia?',
        options: const [
          'Vancomycin',
          'Linezolid',
          'Daptomycin',
          'Ceftaroline',
          'Trimethoprim-sulfamethoxazole',
        ],
        correctIndex: 2,
        explanation:
            'Daptomycin is inactivated by pulmonary surfactant and must NEVER be used to treat MRSA pneumonia (use vancomycin or linezolid instead).',
        optionExplanations: const {
          0: 'Vancomycin is first-line for MRSA pneumonia and bacteremia.',
          1: 'Linezolid achieves excellent lung penetration and is a preferred MRSA pneumonia option.',
          3: 'Ceftaroline is a 5th-generation cephalosporin active against MRSA.',
          4: 'TMP-SMX is commonly used for mild skin/soft-tissue MRSA.',
        },
        difficulty: ItemDifficulty.hard,
        createdAt: now,
      ),
      UsmleQuestion(
        id: 'q_neuro_1',
        systemId: 'Neurology',
        concept: 'Lateral Medullary Syndrome',
        vignette:
            'A 58-year-old man has acute vertigo, dysphagia, hoarseness, ipsilateral ptosis/miosis, ipsilateral loss of facial pain/temperature sensation, and contralateral loss of body pain/temperature sensation. Which artery is occluded?',
        options: const [
          'Anterior spinal artery (ASA)',
          'Posterior inferior cerebellar artery (PICA)',
          'Anterior inferior cerebellar artery (AICA)',
          'Superior cerebellar artery (SCA)',
          'Middle cerebral artery (MCA)',
        ],
        correctIndex: 1,
        explanation:
            'Lateral medullary (Wallenberg) syndrome = PICA occlusion. Unique clue: dysphagia and hoarseness from nucleus ambiguus involvement.',
        optionExplanations: const {
          0: 'ASA occlusion causes medial medullary syndrome (contralateral hemiparesis + tongue deviation).',
          2: 'AICA causes lateral pontine syndrome (facial paralysis + hearing loss).',
          3: 'SCA mainly affects superior cerebellar peduncle (ataxia).',
          4: 'MCA causes cortical contralateral weakness/sensory loss and aphasia.',
        },
        difficulty: ItemDifficulty.medium,
        createdAt: now,
      ),
    ];
  }

  static List<DiscriminationDrill> initialDrills() {
    return const [
      DiscriminationDrill(
        id: 'drill_renal_1',
        systemId: 'Renal',
        conceptA: 'Prerenal Azotemia',
        conceptB: 'Acute Tubular Necrosis (ATN)',
        promptClue: 'BUN:Cr = 12:1 • FENa = 3.1% • Muddy brown granular casts',
        correctConcept: 'Acute Tubular Necrosis (ATN)',
        pivotExplanation:
            'Tubular epithelium is damaged → cannot reabsorb Na⁺ (UNa > 40, FENa > 2%) or concentrate urine. Prerenal shows BUN:Cr > 20:1 and FENa < 1%.',
      ),
      DiscriminationDrill(
        id: 'drill_cardio_1',
        systemId: 'Cardiovascular',
        conceptA: 'Acute Pericarditis',
        conceptB: 'STEMI',
        promptClue: 'Diffuse concave ST elevation • PR depression • Pain better leaning forward',
        correctConcept: 'Acute Pericarditis',
        pivotExplanation:
            'STEMI shows localized convex ST elevations in a single coronary territory with reciprocal ST depressions.',
      ),
      DiscriminationDrill(
        id: 'drill_endo_1',
        systemId: 'Endocrine',
        conceptA: 'Graves Disease',
        conceptB: 'Subacute (de Quervain) Thyroiditis',
        promptClue: 'Tender thyroid after viral URI • Elevated ESR • LOW radioactive iodine uptake',
        correctConcept: 'Subacute (de Quervain) Thyroiditis',
        pivotExplanation:
            'Both cause hyperthyroidism, but Graves has painless diffuse goiter + HIGH RAIU (TSH-receptor antibodies), whereas thyroiditis leaks preformed hormone → LOW RAIU.',
      ),
      DiscriminationDrill(
        id: 'drill_neuro_1',
        systemId: 'Neurology',
        conceptA: 'Wallenberg (PICA)',
        conceptB: 'Lateral Pontine (AICA)',
        promptClue: 'Dysphagia • Hoarseness • Decreased gag reflex (nucleus ambiguus)',
        correctConcept: 'Wallenberg (PICA)',
        pivotExplanation:
            'PICA hits nucleus ambiguus (CN IX/X → dysphagia/hoarseness). AICA hits facial nucleus (CN VII → ipsilateral facial paralysis) and CN VIII (hearing loss).',
      ),
      DiscriminationDrill(
        id: 'drill_micro_1',
        systemId: 'Microbiology',
        conceptA: 'S. pneumoniae',
        conceptB: 'Viridans Streptococci',
        promptClue: 'Optochin-SENSITIVE • Bile-SOLUBLE • Capsule (Quellung +)',
        correctConcept: 'S. pneumoniae',
        pivotExplanation:
            'Both are α-hemolytic gram-positive cocci. S. pneumoniae is optochin-sensitive and bile-soluble; Viridans strep (S. mutans, S. sanguinis) is optochin-resistant.',
      ),
    ];
  }

  static List<MnemonicEntry> initialMnemonics() {
    return const [
      MnemonicEntry(
        id: 'mnem_renal_1',
        systemId: 'Renal',
        title: 'OH DANG (Loop Diuretics)',
        mechanism:
            'Bloqueia NKCC2 na alça ascendente espessa → perda de Na⁺, K⁺, Ca²⁺ e Mg²⁺ + competição com secreção tubular de ácido úrico.',
        content:
            'O – Ototoxicity\nH – Hypokalemia\nD – Dehydration\nA – Allergy (sulfa)\nN – Nephritis (interstitial)\nG – Gout',
        concept: 'Loop Diuretics',
        tags: ['pharmacology', 'high-yield'],
      ),
      MnemonicEntry(
        id: 'mnem_renal_2',
        systemId: 'Renal',
        title: 'MUDPILES (High Anion Gap Acidosis)',
        mechanism:
            'Acúmulo de ácidos orgânicos não mensurados consome HCO₃⁻ e eleva o ânion gap (>12 mEq/L).',
        content:
            'M – Methanol\nU – Uremia\nD – DKA\nP – Propylene glycol\nI – Iron / Isoniazid\nL – Lactic acidosis\nE – Ethylene glycol\nS – Salicylates',
        concept: 'Metabolic Acidosis',
        tags: ['acid-base', 'high-yield'],
      ),
      MnemonicEntry(
        id: 'mnem_cardio_1',
        systemId: 'Cardiovascular',
        title: 'Beck Triad (Cardiac Tamponade)',
        mechanism:
            'Líquido sob pressão no pericárdio comprime as câmaras cardíacas → queda do enchimento diastólico e do débito cardíaco.',
        content:
            '1. Hypotension\n2. Distended neck veins (JVD)\n3. Muffled / distant heart sounds\n+ Pulsus paradoxus (>10 mmHg)',
        concept: 'Cardiac Tamponade',
        tags: ['emergency', 'high-yield'],
      ),
      MnemonicEntry(
        id: 'mnem_micro_1',
        systemId: 'Microbiology',
        title: 'SHiN (IgA Protease Bacteria)',
        mechanism:
            'Cliva IgA secretora nas mucosas respiratória/geniturinária, facilitando colonização e invasão.',
        content:
            'S – Streptococcus pneumoniae\nH – Haemophilus influenzae type B\nN – Neisseria (gonorrhoeae & meningitidis)',
        concept: 'Virulence Factors',
        tags: ['bacteriology', 'high-yield'],
      ),
      MnemonicEntry(
        id: 'mnem_endo_1',
        systemId: 'Endocrine',
        title: '5 P\'s of Pheochromocytoma',
        mechanism:
            'Tumor de células cromafins secreta catecolaminas em surtos → ativação adrenérgica α1/β1 episódica.',
        content:
            'P – Pressure (HTN)\nP – Pain (headache)\nP – Perspiration\nP – Palpitations\nP – Pallor',
        concept: 'Pheochromocytoma',
        tags: ['adrenal', 'high-yield'],
      ),
    ];
  }
}
