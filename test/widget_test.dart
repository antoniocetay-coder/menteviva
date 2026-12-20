import 'package:flutter_test/flutter_test.dart';
import 'package:menteviva/models/flashcard.dart';
import 'package:menteviva/services/ai_card_generator.dart';
import 'package:menteviva/services/cloze_parser.dart';
import 'package:menteviva/services/sm2_scheduler.dart';

void main() {
  group('Sm2Scheduler', () {
    final now = DateTime(2026, 12, 20, 12, 0);
    final baseCard = Flashcard(
      id: 'c1',
      deckId: 'd1',
      front: 'Pergunta',
      back: 'Resposta',
      dueDate: now,
      createdAt: now,
    );

    test('Good progression increases interval 1 -> 6 -> >10 days', () {
      final r1 = Sm2Scheduler.applyReview(baseCard, ReviewRating.good, now: now);
      expect(r1.repetitions, 1);
      expect(r1.intervalDays, 1);
      expect(r1.status, CardStatus.review);

      final r2 = Sm2Scheduler.applyReview(r1, ReviewRating.good, now: now);
      expect(r2.repetitions, 2);
      expect(r2.intervalDays, 6);

      final r3 = Sm2Scheduler.applyReview(r2, ReviewRating.good, now: now);
      expect(r3.repetitions, 3);
      expect(r3.intervalDays, greaterThanOrEqualTo(15));
    });

    test('Again resets repetitions and increments lapses', () {
      final reviewed = baseCard.copyWith(repetitions: 3, intervalDays: 14);
      final failed = Sm2Scheduler.applyReview(reviewed, ReviewRating.again, now: now);
      expect(failed.repetitions, 0);
      expect(failed.lapses, 1);
      expect(failed.intervalDays, 0);
      expect(failed.status, CardStatus.learning);
      expect(failed.easeFactor, lessThan(2.5));
    });

    test('Easy boosts ease factor and marks long intervals mastered', () {
      final mature = baseCard.copyWith(repetitions: 2, intervalDays: 10);
      final easy = Sm2Scheduler.applyReview(mature, ReviewRating.easy, now: now);
      expect(easy.easeFactor, greaterThan(2.5));
      expect(easy.status, CardStatus.mastered);
    });
  });

  group('ClozeParser', () {
    test('detects and parses cloze with optional hint', () {
      const text = 'A capital do Brasil é {{c1::Brasília::cidade}}.';
      expect(ClozeParser.hasCloze(text), isTrue);
      expect(ClozeParser.toQuestionText(text), 'A capital do Brasil é [cidade].');
      expect(ClozeParser.toAnswerText(text), 'A capital do Brasil é Brasília.');
      expect(ClozeParser.extractAnswers(text), ['Brasília']);
    });

    test('wraps text selection into cloze syntax', () {
      final result = ClozeParser.wrapSelection('Flutter usa Dart', 12, 16);
      expect(result, 'Flutter usa {{c1::Dart}}');
    });
  });

  group('AiCardGenerator offline mode', () {
    test('extracts definition pairs from summary text', () {
      final drafts = AiCardGenerator.generateOffline(
        input:
            'Mitocôndria: Organela responsável pela respiração celular.\nRibossomo: Estrutura responsável pela síntese de proteínas.',
        isTopicMode: false,
        count: 5,
        includeCloze: true,
      );
      expect(drafts.length, 2);
      expect(drafts.first.front, contains('Mitocôndria'));
      expect(drafts.first.back, contains('respiração celular'));
    });

    test('generates structured cards for a topic', () {
      final drafts = AiCardGenerator.generateOffline(
        input: 'Docker',
        isTopicMode: true,
        count: 4,
        includeCloze: true,
      );
      expect(drafts.length, 4);
      expect(drafts.first.front, contains('Docker'));
    });
  });
}
