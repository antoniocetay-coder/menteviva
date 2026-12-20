import 'package:flutter_test/flutter_test.dart';
import 'package:menteviva/services/ai_card_generator.dart';
import 'package:menteviva/services/bkt_engine.dart';
import 'package:menteviva/services/cloze_parser.dart';
import 'package:menteviva/services/fsrs_scheduler.dart';

void main() {
  group('FsrsScheduler (ARCE_USMLE port)', () {
    final now = DateTime(2026, 12, 20, 12, 0);

    test('computes retrievability = 1 at elapsedDays = 0 and decays over time', () {
      expect(FsrsScheduler.calculateRetrievability(0, 5.0), 1.0);
      final r5 = FsrsScheduler.calculateRetrievability(5.0, 5.0);
      expect(r5, greaterThan(0.85));
      expect(r5, lessThan(0.95));
    });

    test('new card preview creates increasing stability from Again to Easy', () {
      final p = FsrsScheduler.preview(
        cardId: 'usmle_1',
        stability: 1.0,
        difficulty: 5.0,
        state: FsrsState.newCard,
        repetitions: 0,
        lapses: 0,
        now: now,
      );
      expect(p.ratings[FsrsGrade.again]!.newState, FsrsState.learning);
      expect(p.ratings[FsrsGrade.good]!.newState, FsrsState.review);
      expect(
        p.ratings[FsrsGrade.easy]!.newStability,
        greaterThan(p.ratings[FsrsGrade.good]!.newStability),
      );
      expect(
        p.ratings[FsrsGrade.good]!.newStability,
        greaterThan(p.ratings[FsrsGrade.again]!.newStability),
      );
    });

    test('lapse reduces stability and transitions to relearning', () {
      final p = FsrsScheduler.preview(
        cardId: 'usmle_2',
        stability: 12.0,
        difficulty: 5.0,
        state: FsrsState.review,
        repetitions: 4,
        lapses: 0,
        lastReviewedAt: now.subtract(const Duration(days: 10)),
        now: now,
      );
      final again = p.ratings[FsrsGrade.again]!;
      expect(again.newState, FsrsState.relearning);
      expect(again.newStability, lessThan(12.0));
    });
  });

  group('BktEngine (ARCE_USMLE port)', () {
    test('correct answer with certainty increases probability', () {
      final updated = BktEngine.updateBkt(
        probability: 0.4,
        isCorrect: true,
        confidence: StudyConfidence.certain,
        difficulty: 'Difícil',
      );
      expect(updated, greaterThan(0.7));
      expect(BktEngine.classifyMastery(updated), isNot(MasteryLevel.newTopic));
    });

    test('respects difficulty caps from ARCE_USMLE', () {
      final easyCap = BktEngine.updateBkt(
        probability: 0.9,
        isCorrect: true,
        confidence: StudyConfidence.certain,
        difficulty: 'Fácil',
      );
      expect(easyCap, lessThanOrEqualTo(0.64));

      final medCap = BktEngine.updateBkt(
        probability: 0.95,
        isCorrect: true,
        confidence: StudyConfidence.certain,
        difficulty: 'Médio',
      );
      expect(medCap, lessThanOrEqualTo(0.89));
    });
  });

  group('ClozeParser', () {
    test('parses cloze syntax with optional hint', () {
      const text = 'Dressler syndrome occurs {{c1::2–6 weeks::timing}} post-MI.';
      expect(ClozeParser.hasCloze(text), isTrue);
      expect(ClozeParser.toQuestionText(text),
          'Dressler syndrome occurs [timing] post-MI.');
      expect(ClozeParser.extractAnswers(text), ['2–6 weeks']);
    });
  });

  group('AiCardGenerator offline', () {
    test('extracts USMLE definition cards from text', () {
      final drafts = AiCardGenerator.generateOffline(
        input: 'MRSA: Resistance mediated by altered PBP2a encoded by mecA gene.',
        isTopicMode: false,
        count: 5,
        includeCloze: true,
      );
      expect(drafts.length, 1);
      expect(drafts.first.front, contains('MRSA'));
    });
  });
}
