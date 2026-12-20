class MnemonicEntry {
  final String id;
  final String systemId;
  final String title;
  final String mechanism;
  final String content;
  final String concept;
  final List<String> tags;

  const MnemonicEntry({
    required this.id,
    required this.systemId,
    required this.title,
    this.mechanism = '',
    required this.content,
    required this.concept,
    this.tags = const [],
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'systemId': systemId,
      'title': title,
      'content': mechanism.isNotEmpty ? 'MECH::$mechanism\n$content' : content,
      'concept': concept,
      'tags': tags.join(','),
    };
  }

  factory MnemonicEntry.fromMap(Map<String, dynamic> map) {
    final rawTags = (map['tags'] as String?) ?? '';
    var rawContent = (map['content'] as String?) ?? '';
    var mechanism = '';
    if (rawContent.startsWith('MECH::')) {
      final splitIdx = rawContent.indexOf('\n');
      if (splitIdx > 6) {
        mechanism = rawContent.substring(6, splitIdx).trim();
        rawContent = rawContent.substring(splitIdx + 1).trim();
      }
    }
    return MnemonicEntry(
      id: map['id'] as String,
      systemId: map['systemId'] as String,
      title: map['title'] as String,
      mechanism: mechanism,
      content: rawContent,
      concept: (map['concept'] as String?) ?? '',
      tags: rawTags
          .split(',')
          .map((e) => e.trim())
          .where((e) => e.isNotEmpty)
          .toList(),
    );
  }
}
