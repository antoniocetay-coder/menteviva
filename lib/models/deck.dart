class Deck {
  final String id;
  final String name;
  final String description;
  final String emoji;
  final int colorValue;
  final List<String> tags;
  final DateTime createdAt;

  const Deck({
    required this.id,
    required this.name,
    this.description = '',
    this.emoji = '🧠',
    required this.colorValue,
    this.tags = const [],
    required this.createdAt,
  });

  Deck copyWith({
    String? id,
    String? name,
    String? description,
    String? emoji,
    int? colorValue,
    List<String>? tags,
    DateTime? createdAt,
  }) {
    return Deck(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      emoji: emoji ?? this.emoji,
      colorValue: colorValue ?? this.colorValue,
      tags: tags ?? this.tags,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'emoji': emoji,
      'colorValue': colorValue,
      'tags': tags.join(','),
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory Deck.fromMap(Map<String, dynamic> map) {
    final rawTags = (map['tags'] as String?) ?? '';
    return Deck(
      id: map['id'] as String,
      name: map['name'] as String,
      description: (map['description'] as String?) ?? '',
      emoji: (map['emoji'] as String?) ?? '🧠',
      colorValue: (map['colorValue'] as int?) ?? 0xFF5B5CF6,
      tags: rawTags
          .split(',')
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty)
          .toList(),
      createdAt: DateTime.tryParse((map['createdAt'] as String?) ?? '') ??
          DateTime.now(),
    );
  }
}
