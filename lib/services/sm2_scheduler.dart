import '../models/flashcard.dart';

enum ReviewRating {
  again(1, 'De novo'),
  hard(2, 'Difícil'),
  good(3, 'Bom'),
  easy(4, 'Fácil');

  final int value;
  final String label;
  const ReviewRating(this.value, this.label);
}

class Sm2Result {
  final double easeFactor;
  final int intervalDays;
  final int repetitions;
  final int lapses;
  final DateTime dueDate;
  final CardStatus status;
  final String previewLabel;

  const Sm2Result({
    required this.easeFactor,
    required this.intervalDays,
    required this.repetitions,
    required this.lapses,
    required this.dueDate,
    required this.status,
    required this.previewLabel,
  });
}

class Sm2Scheduler {
  static const double minEaseFactor = 1.3;
  static const int masteredThresholdDays = 21;

  static Sm2Result review(
    Flashcard card,
    ReviewRating rating, {
    DateTime? now,
  }) {
    final timestamp = now ?? DateTime.now();
    var ease = card.easeFactor;
    var reps = card.repetitions;
    var interval = card.intervalDays;
    var lapses = card.lapses;
    late DateTime due;
    late CardStatus status;
    late String label;

    switch (rating) {
      case ReviewRating.again:
        reps = 0;
        lapses += 1;
        interval = 0;
        ease = (ease - 0.2).clamp(minEaseFactor, 4.0);
        due = timestamp.add(const Duration(minutes: 1));
        status = CardStatus.learning;
        label = '1 min';
        break;

      case ReviewRating.hard:
        ease = (ease - 0.15).clamp(minEaseFactor, 4.0);
        if (reps == 0) {
          interval = 0;
          due = timestamp.add(const Duration(minutes: 10));
          status = CardStatus.learning;
          label = '10 min';
        } else {
          interval = (interval * 1.2).round().clamp(1, 3650);
          due = timestamp.add(Duration(days: interval));
          status = interval >= masteredThresholdDays
              ? CardStatus.mastered
              : CardStatus.review;
          label = formatInterval(interval);
        }
        break;

      case ReviewRating.good:
        if (reps == 0) {
          interval = 1;
        } else if (reps == 1) {
          interval = 6;
        } else {
          interval = (interval * ease).round().clamp(1, 3650);
        }
        reps += 1;
        due = timestamp.add(Duration(days: interval));
        status = interval >= masteredThresholdDays
            ? CardStatus.mastered
            : CardStatus.review;
        label = formatInterval(interval);
        break;

      case ReviewRating.easy:
        ease = (ease + 0.15).clamp(minEaseFactor, 4.0);
        if (reps == 0) {
          interval = 4;
        } else if (reps == 1) {
          interval = 10;
        } else {
          interval = (interval * ease * 1.3).round().clamp(4, 3650);
        }
        reps += 1;
        due = timestamp.add(Duration(days: interval));
        status = interval >= masteredThresholdDays
            ? CardStatus.mastered
            : CardStatus.review;
        label = formatInterval(interval);
        break;
    }

    return Sm2Result(
      easeFactor: double.parse(ease.toStringAsFixed(2)),
      intervalDays: interval,
      repetitions: reps,
      lapses: lapses,
      dueDate: due,
      status: status,
      previewLabel: label,
    );
  }

  static Flashcard applyReview(
    Flashcard card,
    ReviewRating rating, {
    DateTime? now,
  }) {
    final timestamp = now ?? DateTime.now();
    final result = review(card, rating, now: timestamp);
    return card.copyWith(
      easeFactor: result.easeFactor,
      intervalDays: result.intervalDays,
      repetitions: result.repetitions,
      lapses: result.lapses,
      dueDate: result.dueDate,
      status: result.status,
      lastReviewedAt: timestamp,
    );
  }

  static String formatInterval(int days) {
    if (days <= 0) return 'Hoje';
    if (days == 1) return '1 dia';
    if (days < 30) return '$days dias';
    if (days < 60) return '1 mês';
    if (days < 365) {
      final months = (days / 30).round();
      return '$months meses';
    }
    final years = (days / 365).toStringAsFixed(1).replaceAll('.0', '');
    return years == '1' ? '1 ano' : '$years anos';
  }
}
