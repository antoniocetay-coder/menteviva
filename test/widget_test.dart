import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:menteviva/models/flashcard.dart';
import 'package:menteviva/models/mnemonic.dart';
import 'package:menteviva/models/question.dart';
import 'package:menteviva/services/ai_card_generator.dart';
import 'package:menteviva/services/bkt_engine.dart';
import 'package:menteviva/services/cloze_parser.dart';
import 'package:menteviva/services/fsrs_scheduler.dart';
import 'package:menteviva/services/storage_service.dart';

void main() {
  group('FsrsScheduler (v3 UTC + FNV-1a)', () {
    final now = DateTime.utc(2026, 12, 20, 12, 0);

    test('FNV-1a seed is deterministic for same inputs', () {
      expect(
        FsrsScheduler.stableSeed('usmle_cardio_1', 2, 3),
        FsrsScheduler.stableSeed('usmle_cardio_1', 2, 3),
      );
      expect(
        FsrsScheduler.stableSeed('usmle_cardio_1', 2, 3),
        isNot(FsrsScheduler.stableSeed('usmle_cardio_2', 2, 3)),
      );
    });

    test('computes retrievability = 1 at elapsedDays = 0 and handles NaN safely', () {
      expect(FsrsScheduler.calculateRetrievability(0, 5.0), 1.0);
      expect(FsrsScheduler.calculateRetrievability(5.0, double.nan), 0.0);
      final r5 = FsrsScheduler.calculateRetrievability(5.0, 5.0);
      expect(r5, greaterThan(0.85));
      expect(r5, lessThan(0.95));
    });

    test('predictWorkload buckets due dates over 30 days', () {
      final cards = [
        Flashcard(
          id: 'c1',
          deckId: 'd1',
          front: 'Q1',
          back: 'A1',
          dueDate: now.subtract(const Duration(hours: 2)),
          createdAt: now,
        ),
        Flashcard(
          id: 'c2',
          deckId: 'd1',
          front: 'Q2',
          back: 'A2',
          dueDate: now.add(const Duration(days: 3)),
          createdAt: now,
        ),
      ];
      final forecast = FsrsScheduler.predictWorkload(cards, days: 30, now: now);
      expect(forecast.length, 30);
      expect(forecast[0], 1);
      expect(forecast[3], 1);
    });
  });

  group('BktEngine (typed ItemDifficulty)', () {
    test('respects ItemDifficulty caps', () {
      final easyCap = BktEngine.updateBkt(
        probability: 0.9,
        isCorrect: true,
        confidence: StudyConfidence.certain,
        difficulty: ItemDifficulty.easy,
      );
      expect(easyCap, lessThanOrEqualTo(0.64));

      final medCap = BktEngine.updateBkt(
        probability: 0.95,
        isCorrect: true,
        confidence: StudyConfidence.certain,
        difficulty: ItemDifficulty.medium,
      );
      expect(medCap, lessThanOrEqualTo(0.89));
    });

    test('estimates Step 1 pass probability and Step 2 CK score in valid bounds', () {
      final p = BktEngine.estimateStep1PassProbability(
        meanMastery: 0.6,
        recentAccuracy: 0.75,
      );
      expect(p, greaterThan(0.5));
      expect(p, lessThanOrEqualTo(0.99));

      final s = BktEngine.estimateStep2CkScore(
        meanMastery: 0.7,
        recentAccuracy: 0.8,
      );
      expect(s, greaterThanOrEqualTo(220));
      expect(s, lessThanOrEqualTo(275));
    });
  });

  group('AiCardGenerator (defensive JSON + anti-redundancy)', () {
    test('extracts valid cards even with surrounding markdown/noise', () {
      const messy = '''
Here are your cards:
```json
[{"type":"cloze","front":"Loop diuretics block {{c1::Na-K-2Cl}}.","back":"TAL","tags":["renal"]}]
```
Hope this helps!
''';
      final parsed = AiCardGenerator.parseGeneratedJson(messy);
      expect(parsed.length, 1);
      expect(parsed.first.type, CardType.cloze);
    });

    test('filters duplicate cards against existing fronts', () {
      final drafts = [
        GeneratedCardDraft(front: 'What is MRSA?', back: 'PBP2a'),
        GeneratedCardDraft(front: 'What is VRE?', back: 'D-ala-D-lac'),
      ];
      final unique = AiCardGenerator.filterDuplicates(
        drafts,
        {'what is mrsa'},
      );
      expect(unique.length, 1);
      expect(unique.first.front, contains('VRE'));
    });

    test('falls back safely to offline mode with invalid API key', () async {
      final result = await AiCardGenerator.generate(
        input: 'MRSA: Altered PBP2a encoded by mecA gene.',
        isTopicMode: false,
        count: 3,
        includeCloze: true,
        geminiApiKey: '',
      );
      expect(result.usedRemoteAi, isFalse);
      expect(result.cards, isNotEmpty);
    });
  });

  group('StorageService backup schema validator', () {
    test('rejects malformed, incomplete, or orphan-card JSON without throwing', () {
      expect(StorageService.validateBackupJson('').valid, isFalse);
      expect(StorageService.validateBackupJson('not json').valid, isFalse);
      expect(StorageService.validateBackupJson('{}').valid, isFalse);
      expect(
        StorageService.validateBackupJson(
          jsonEncode({'decks': [{'id': 123}], 'flashcards': []}),
        ).valid,
        isFalse,
      );
      expect(
        StorageService.validateBackupJson(
          jsonEncode({
            'decks': [{'id': 'Cardiovascular', 'name': 'Cardiovascular'}],
            'flashcards': [
              {'id': 'c1', 'deckId': 'MissingDeck', 'front': 'Q', 'back': 'A'}
            ],
          }),
        ).valid,
        isFalse,
      );
    });

    test('accepts valid backup schema', () {
      final validJson = jsonEncode({
        'decks': [
          {'id': 'Cardiovascular', 'name': 'Cardiovascular'}
        ],
        'flashcards': [
          {'id': 'c1', 'deckId': 'Cardiovascular', 'front': 'Q', 'back': 'A'}
        ],
      });
      final res = StorageService.validateBackupJson(validJson);
      expect(res.valid, isTrue);
      expect(res.decks.length, 1);
      expect(res.cards.length, 1);
    });
  });

  group('ClozeParser', () {
    test('parses cloze syntax with optional hint', () {
      const text = 'Dressler syndrome occurs {{c1::2–6 weeks::timing}} post-MI.';
      expect(ClozeParser.hasCloze(text), isTrue);
      expect(ClozeParser.toQuestionText(text),
          'Dressler syndrome occurs [timing] post-MI.');
    });

    test('sanitizeForTts strips cloze markup and symbolic punctuation', () {
      const raw = 'Loop diuretics block {{c1::Na-K-2Cl::transporter}} → ↑K⁺ • [test]';
      final cleaned = ClozeParser.sanitizeForTts(raw);
      expect(cleaned, isNot(contains('{{')));
      expect(cleaned, isNot(contains('→')));
      expect(cleaned, contains('Na-K-2Cl'));
    });
  });

  group('v3.1.1 serialization round-trips', () {
    test('MnemonicEntry preserves MECH:: prefix across toMap/fromMap', () {
      final entry = MnemonicEntry(
        id: 'm1',
        systemId: 'Renal',
        title: 'OH DANG',
        mechanism: 'Blocks NKCC2 in TAL',
        content: 'O - Ototoxicity',
        concept: 'Loop Diuretics',
        tags: const ['pharma'],
      );
      final restored = MnemonicEntry.fromMap(entry.toMap());
      expect(restored.mechanism, 'Blocks NKCC2 in TAL');
      expect(restored.content, 'O - Ototoxicity');
    });

    test('UsmleQuestion preserves optionExplanationsJson across toMap/fromMap', () {
      final q = UsmleQuestion(
        id: 'q1',
        systemId: 'Renal',
        concept: 'ATN',
        vignette: 'Sepsis + muddy brown casts',
        options: const ['Prerenal', 'ATN'],
        correctIndex: 1,
        explanation: 'Intrinsic tubular injury.',
        optionExplanations: const {0: 'Prerenal has FENa < 1%.'},
        createdAt: DateTime.utc(2026, 12, 20),
      );
      final restored = UsmleQuestion.fromMap(q.toMap());
      expect(restored.optionExplanations[0], 'Prerenal has FENa < 1%.');
    });
  });
}
