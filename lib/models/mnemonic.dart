class MnemonicEntry {
  final String id;
  final String systemId;
  final String title;
  final String content;
  final String concept;
  final List<String> tags;

  const MnemonicEntry({
    required this.id,
    required this.systemId,
    required this.title,
    required this.content,
    required this.concept,
    this.tags = const [],
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'systemId': systemId,
      'title': title,
      'content': content,
      'concept': concept,
      'tags': tags.join(','),
    };
  }

  factory MnemonicEntry.fromMap(Map<String, dynamic> map) {
    final rawTags = (map['tags'] as String?) ?? '';
    return MnemonicEntry(
      id: map['id'] as String,
      systemId: map['systemId'] as String,
      title: map['title'] as String,
      content: map['content'] as String,
      concept: (map['concept'] as String?) ?? '',
      tags: rawTags
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(),
    );
  }
}
