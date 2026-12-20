enum CardType { basic, cloze }

enum CardStatus { newCard, learning, review, mastered }

class Flashcard {
  final String id;
  final String deckId;
  final CardType type;
  final String front;
  final String back;
  final List<String> tags;
  final String? imagePath;
  final String? audioPath;
  final double easeFactor;
  final int intervalDays;
  final int repetitions;
  final int lapses;
  final DateTime dueDate;
  final CardStatus status;
  final DateTime createdAt;
  final DateTime? lastReviewedAt;

  const Flashcard({
    required this.id,
    required this.deckId,
    this.type = CardType.basic,
    required this.front,
    required this.back,
    this.tags = const [],
    this.imagePath,
    this.audioPath,
    this.easeFactor = 2.5,
    this.intervalDays = 0,
    this.repetitions = 0,
    this.lapses = 0,
    required this.dueDate,
    this.status = CardStatus.newCard,
    required this.createdAt,
    this.lastReviewedAt,
  });

  bool isDue([DateTime? now]) {
    final reference = now ?? DateTime.now();
    return !dueDate.isAfter(reference);
  }

  Flashcard copyWith({
    String? id,
    String? deckId,
    CardType? type,
    String? front,
    String? back,
    List<String>? tags,
    String? imagePath,
    String? audioPath,
    bool clearImage = false,
    bool clearAudio = false,
    double? easeFactor,
    int? intervalDays,
    int? repetitions,
    int? lapses,
    DateTime? dueDate,
    CardStatus? status,
    DateTime? createdAt,
    DateTime? lastReviewedAt,
  }) {
    return Flashcard(
      id: id ?? this.id,
      deckId: deckId ?? this.deckId,
      type: type ?? this.type,
      front: front ?? this.front,
      back: back ?? this.back,
      tags: tags ?? this.tags,
      imagePath: clearImage ? null : (imagePath ?? this.imagePath),
      audioPath: clearAudio ? null : (audioPath ?? this.audioPath),
      easeFactor: easeFactor ?? this.easeFactor,
      intervalDays: intervalDays ?? this.intervalDays,
      repetitions: repetitions ?? this.repetitions,
      lapses: lapses ?? this.lapses,
      dueDate: dueDate ?? this.dueDate,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      lastReviewedAt: lastReviewedAt ?? this.lastReviewedAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'deckId': deckId,
      'type': type.name,
      'front': front,
      'back': back,
      'tags': tags.join(','),
      'imagePath': imagePath,
      'audioPath': audioPath,
      'easeFactor': easeFactor,
      'intervalDays': intervalDays,
      'repetitions': repetitions,
      'lapses': lapses,
      'dueDate': dueDate.toIso8601String(),
      'status': status.name,
      'createdAt': createdAt.toIso8601String(),
      'lastReviewedAt': lastReviewedAt?.toIso8601String(),
    };
  }

  factory Flashcard.fromMap(Map<String, dynamic> map) {
    final rawTags = (map['tags'] as String?) ?? '';
    final typeName = (map['type'] as String?) ?? 'basic';
    final statusName = (map['status'] as String?) ?? 'newCard';

    return Flashcard(
      id: map['id'] as String,
      deckId: map['deckId'] as String,
      type: CardType.values.firstWhere(
        (e) => e.name == typeName,
        orElse: () => CardType.basic,
      ),
      front: map['front'] as String,
      back: (map['back'] as String?) ?? '',
      tags: rawTags
          .split(',')
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty)
          .toList(),
      imagePath: map['imagePath'] as String?,
      audioPath: map['audioPath'] as String?,
      easeFactor: ((map['easeFactor'] as num?) ?? 2.5).toDouble(),
      intervalDays: (map['intervalDays'] as int?) ?? 0,
      repetitions: (map['repetitions'] as int?) ?? 0,
      lapses: (map['lapses'] as int?) ?? 0,
      dueDate: DateTime.tryParse((map['dueDate'] as String?) ?? '') ??
          DateTime.now(),
      status: CardStatus.values.firstWhere(
        (e) => e.name == statusName,
        orElse: () => CardStatus.newCard,
      ),
      createdAt: DateTime.tryParse((map['createdAt'] as String?) ?? '') ??
          DateTime.now(),
      lastReviewedAt: map['lastReviewedAt'] != null
          ? DateTime.tryParse(map['lastReviewedAt'] as String)
          : null,
    );
  }
}
