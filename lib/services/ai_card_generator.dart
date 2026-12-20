import 'dart:convert';
import 'package:http/http.dart' as http;

import '../models/flashcard.dart';

class GeneratedCardDraft {
  String front;
  String back;
  CardType type;
  List<String> tags;
  bool selected;

  GeneratedCardDraft({
    required this.front,
    required this.back,
    this.type = CardType.basic,
    this.tags = const [],
    this.selected = true,
  });
}

class AiGenerationResult {
  final List<GeneratedCardDraft> cards;
  final bool usedRemoteAi;
  final int duplicatesFiltered;
  final String sourceNote;

  const AiGenerationResult({
    required this.cards,
    required this.usedRemoteAi,
    this.duplicatesFiltered = 0,
    required this.sourceNote,
  });
}

/// Dual-mode clinical USMLE card generator:
/// - Online: Gemini API with micro-atomic SuperMemo/USMLE prompt + defensive JSON parser
/// - Offline: Smart extractor fallback with local redundancy filtering
class AiCardGenerator {
  static Future<AiGenerationResult> generate({
    required String input,
    required bool isTopicMode,
    required int count,
    required bool includeCloze,
    String? geminiApiKey,
    Set<String> existingFronts = const {},
  }) async {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      return const AiGenerationResult(
        cards: [],
        usedRemoteAi: false,
        sourceNote: 'Nenhum texto informado.',
      );
    }

    List<GeneratedCardDraft> raw = [];
    var usedRemote = false;

    if (geminiApiKey != null && geminiApiKey.trim().isNotEmpty) {
      try {
        raw = await _generateWithGemini(
          input: trimmed,
          isTopicMode: isTopicMode,
          count: count,
          includeCloze: includeCloze,
          apiKey: geminiApiKey.trim(),
        );
        usedRemote = raw.isNotEmpty;
      } catch (_) {
        usedRemote = false;
      }
    }

    if (raw.isEmpty) {
      raw = generateOffline(
        input: trimmed,
        isTopicMode: isTopicMode,
        count: count,
        includeCloze: includeCloze,
      );
    }

    final deduped = filterDuplicates(raw, existingFronts);
    final filteredCount = raw.length - deduped.length;
    final dupMsg =
        filteredCount > 0 ? ' ($filteredCount duplicata(s) removida(s))' : '';

    return AiGenerationResult(
      cards: deduped,
      usedRemoteAi: usedRemote,
      duplicatesFiltered: filteredCount,
      sourceNote: usedRemote
          ? 'Gerado com Gemini AI — padrão micro-atômico USMLE (${deduped.length} cards)$dupMsg.'
          : 'Gerado no modo offline inteligente (${deduped.length} cards)$dupMsg. Configure sua chave Gemini em Progresso para geração avançada.',
    );
  }

  /// Removes generated cards whose normalized front closely matches existing cards.
  static List<GeneratedCardDraft> filterDuplicates(
    List<GeneratedCardDraft> drafts,
    Set<String> existingFronts,
  ) {
    if (existingFronts.isEmpty) return drafts;
    final seen = existingFronts.map(_normalize).toSet();
    final unique = <GeneratedCardDraft>[];

    for (final d in drafts) {
      final norm = _normalize(d.front);
      if (norm.isEmpty || seen.contains(norm)) continue;
      seen.add(norm);
      unique.add(d);
    }
    return unique;
  }

  static String _normalize(String s) {
    return s
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9áéíóúâêôãõç]'), '')
        .trim();
  }

  /// Defensive JSON array extractor ported from ARCE_USMLE `validators.py`.
  static List<GeneratedCardDraft> parseGeneratedJson(String rawText) {
    var cleaned = rawText
        .replaceAll(RegExp(r'^```(?:json)?\s*', multiLine: true), '')
        .replaceAll(RegExp(r'```\s*$', multiLine: true), '')
        .trim();

    final start = cleaned.indexOf('[');
    final end = cleaned.lastIndexOf(']');
    if (start == -1 || end <= start) return [];
    cleaned = cleaned.substring(start, end + 1);

    final decoded = jsonDecode(cleaned);
    if (decoded is! List) return [];

    final cards = <GeneratedCardDraft>[];
    for (final item in decoded) {
      if (item is! Map) continue;
      final front = (item['front'] ?? '').toString().trim();
      final back = (item['back'] ?? '').toString().trim();
      if (front.isEmpty) continue;

      final type = item['type']?.toString().toLowerCase() == 'cloze'
          ? CardType.cloze
          : CardType.basic;
      final rawTags = item['tags'];
      final tags = rawTags is List
          ? rawTags
              .map((t) => t.toString().trim().toLowerCase())
              .where((t) => t.isNotEmpty)
              .toList()
          : <String>['usmle', 'ia'];

      cards.add(
        GeneratedCardDraft(
          type: type,
          front: front,
          back: back,
          tags: tags.isEmpty ? ['usmle', 'ia'] : tags,
        ),
      );
    }
    return cards;
  }

  static List<GeneratedCardDraft> generateOffline({
    required String input,
    required bool isTopicMode,
    required int count,
    required bool includeCloze,
  }) {
    final drafts = <GeneratedCardDraft>[];

    if (isTopicMode) {
      final topic = input.trim();
      final tag = topic
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9áéíóúâêôãõç ]'), '')
          .split(' ')
          .where((w) => w.length > 2)
          .take(2)
          .join('-');

      final templates = [
        GeneratedCardDraft(
          front: 'Classic vignette / presentation of $topic?',
          back: 'Key triad, age group, and pathognomonic finding of $topic.',
          tags: [if (tag.isNotEmpty) tag, 'high-yield'],
        ),
        GeneratedCardDraft(
          front: 'Primary pathophysiology / mechanism of $topic?',
          back: 'Core cellular or anatomical defect driving $topic.',
          tags: [if (tag.isNotEmpty) tag, 'mechanism'],
        ),
        GeneratedCardDraft(
          front: 'Gold-standard diagnostic test for $topic?',
          back: 'First-line initial test vs most accurate confirmatory test.',
          tags: [if (tag.isNotEmpty) tag, 'diagnosis'],
        ),
        GeneratedCardDraft(
          front: 'First-line management / drug of choice for $topic?',
          back: 'Treatment + mechanism of action + top adverse effect.',
          tags: [if (tag.isNotEmpty) tag, 'treatment'],
        ),
        if (includeCloze)
          GeneratedCardDraft(
            type: CardType.cloze,
            front: 'Classic board trap differentiating {{c1::$topic}} from its look-alike is its unique lab/histology clue.',
            back: 'Add the exact discriminating feature (e.g., antibody, cast, enzyme).',
            tags: [if (tag.isNotEmpty) tag, 'cloze'],
          ),
        GeneratedCardDraft(
          front: 'Most common lethal complication of $topic?',
          back: 'Timing and acute clinical sign that requires immediate intervention.',
          tags: [if (tag.isNotEmpty) tag, 'complication'],
        ),
      ];

      return templates.take(count).toList();
    }

    final lines = input
        .split(RegExp(r'\r?\n|(?<=[.!?])\s+'))
        .map((l) => l.replaceFirst(RegExp(r'^[-*•\d.)]+\s*'), '').trim())
        .where((l) => l.length >= 12)
        .toList();

    for (final line in lines) {
      if (drafts.length >= count) break;

      final colonMatch = RegExp(r'^([^:–—\-]{2,45})\s*[:–—\-]\s*(.{8,})$').firstMatch(line);
      if (colonMatch != null) {
        final term = colonMatch.group(1)!.trim();
        final def = colonMatch.group(2)!.trim();
        drafts.add(
          GeneratedCardDraft(
            front: 'High-yield: What is $term?',
            back: def,
            tags: const ['usmle', 'ia-offline'],
          ),
        );
        continue;
      }

      final words = line.split(RegExp(r'\s+'));
      final candidates = words
          .map((w) => w.replaceAll(RegExp(r'[^a-zA-Z0-9áéíóúâêôãõçÁÉÍÓÚÂÊÔÃÕÇ\-]'), ''))
          .where((w) => w.length >= 6)
          .toList()
        ..sort((a, b) => b.length.compareTo(a.length));

      if (includeCloze && candidates.isNotEmpty) {
        final target = candidates.first;
        drafts.add(
          GeneratedCardDraft(
            type: CardType.cloze,
            front: line.replaceFirst(target, '{{c1::$target}}'),
            back: 'Key term: $target',
            tags: const ['usmle', 'cloze'],
          ),
        );
      } else {
        drafts.add(
          GeneratedCardDraft(
            front: 'Recall the key USMLE fact:',
            back: line,
            tags: const ['usmle', 'ia-offline'],
          ),
        );
      }
    }

    return drafts;
  }

  static Future<List<GeneratedCardDraft>> _generateWithGemini({
    required String input,
    required bool isTopicMode,
    required int count,
    required bool includeCloze,
    required String apiKey,
  }) async {
    final clozeRule = includeCloze
        ? 'Mix "basic" and "cloze" cards using {{c1::answer}} format.'
        : 'Use only "basic" cards.';

    // SuperMemo minimum information principle + USMLE 3-second rule
    final systemRules = '''
You are an expert USMLE Step 1 / Step 2 CK tutor.
Follow SuperMemo Minimum Information Principle (3-second recall rule):
- Strictly ONE atomic fact per card. NEVER write multi-part questions ("X and Y").
- Front: concise (<= 15 words), no accidental clues giving away the answer.
- Back: short primary answer (1-5 words) + 1 brief high-yield pearl line.
- $clozeRule
- Return ONLY a valid JSON array: [{"type":"basic"|"cloze","front":"...","back":"...","tags":["tag1"]}].
''';

    final prompt = isTopicMode
        ? '$systemRules\nCreate exactly $count high-yield USMLE flashcards for the topic: "$input".'
        : '$systemRules\nExtract exactly $count high-yield USMLE flashcards from this text:\n$input';

    final uri = Uri.parse(
      'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.0-flash:generateContent?key=$apiKey',
    );

    final response = await http
        .post(
          uri,
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'contents': [
              {
                'parts': [
                  {'text': prompt}
                ]
              }
            ],
            'generationConfig': {'temperature': 0.3},
          }),
        )
        .timeout(const Duration(seconds: 25));

    if (response.statusCode != 200) {
      throw Exception('Gemini HTTP ${response.statusCode}');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final candidates = data['candidates'] as List<dynamic>? ?? [];
    if (candidates.isEmpty) return [];
    final text = candidates.first['content']['parts'][0]['text'] as String;
    return parseGeneratedJson(text);
  }
}
