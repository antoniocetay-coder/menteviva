class ReviewLog {
  final String id;
  final String cardId;
  final String deckId;
  final int rating; // 1 = Again, 2 = Hard, 3 = Good, 4 = Easy
  final int intervalAfterDays;
  final DateTime reviewedAt;

  const ReviewLog({
    required this.id,
    required this.cardId,
    required this.deckId,
    required this.rating,
    required this.intervalAfterDays,
    required this.reviewedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'cardId': cardId,
      'deckId': deckId,
      'rating': rating,
      'intervalAfterDays': intervalAfterDays,
      'reviewedAt': reviewedAt.toIso8601String(),
    };
  }

  factory ReviewLog.fromMap(Map<String, dynamic> map) {
    return ReviewLog(
      id: map['id'] as String,
      cardId: map['cardId'] as String,
      deckId: map['deckId'] as String,
      rating: (map['rating'] as int?) ?? 3,
      intervalAfterDays: (map['intervalAfterDays'] as int?) ?? 0,
      reviewedAt: DateTime.tryParse((map['reviewedAt'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
