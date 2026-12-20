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
  final String sourceNote;

  const AiGenerationResult({
    required this.cards,
    required this.usedRemoteAi,
    required this.sourceNote,
  });
}

class AiCardGenerator {
  /// Generates flashcards either via Gemini API (if apiKey is configured)
  /// or via a smart local offline extractor (works with zero internet/API key).
  static Future<AiGenerationResult> generate({
    required String input,
    required bool isTopicMode,
    required int count,
    required bool includeCloze,
    String? geminiApiKey,
  }) async {
    final trimmed = input.trim();
    if (trimmed.isEmpty) {
      return const AiGenerationResult(
        cards: [],
        usedRemoteAi: false,
        sourceNote: 'Nenhum texto informado.',
      );
    }

    if (geminiApiKey != null && geminiApiKey.trim().isNotEmpty) {
      try {
        final remoteCards = await _generateWithGemini(
          input: trimmed,
          isTopicMode: isTopicMode,
          count: count,
          includeCloze: includeCloze,
          apiKey: geminiApiKey.trim(),
        );
        if (remoteCards.isNotEmpty) {
          return AiGenerationResult(
            cards: remoteCards,
            usedRemoteAi: true,
            sourceNote: 'Gerado com Gemini AI (${remoteCards.length} cards).',
          );
        }
      } catch (_) {
        // Gracefully fall back to offline generator if offline or key error
      }
    }

    final localCards = generateOffline(
      input: trimmed,
      isTopicMode: isTopicMode,
      count: count,
      includeCloze: includeCloze,
    );

    return AiGenerationResult(
      cards: localCards,
      usedRemoteAi: false,
      sourceNote:
          'Gerado no modo offline inteligente (${localCards.length} cards). Configure sua chave Gemini em Progresso para geração avançada.',
    );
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
          front: 'Qual é o conceito central de "$topic"?',
          back: 'Explique com suas próprias palavras a definição principal e por que "$topic" importa na prática.',
          tags: [if (tag.isNotEmpty) tag, 'conceito'],
        ),
        GeneratedCardDraft(
          front: 'Quais são os 3 pilares ou etapas fundamentais de "$topic"?',
          back: 'Liste e resuma os três elementos mais importantes para dominar $topic.',
          tags: [if (tag.isNotEmpty) tag, 'estrutura'],
        ),
        GeneratedCardDraft(
          front: 'Dê um exemplo prático do dia a dia aplicando "$topic".',
          back: 'Descreva uma situação real onde você usaria ou observaria $topic acontecendo.',
          tags: [if (tag.isNotEmpty) tag, 'prática'],
        ),
        GeneratedCardDraft(
          front: 'Qual é o erro mais comum de quem começa a estudar "$topic"?',
          back: 'Identifique a armadilha típica e como evitá-la ao aplicar $topic.',
          tags: [if (tag.isNotEmpty) tag, 'erros-comuns'],
        ),
        if (includeCloze)
          GeneratedCardDraft(
            type: CardType.cloze,
            front: 'A melhor forma de fixar {{c1::$topic}} é combinando prática ativa com revisão espaçada.',
            back: 'Complete o conceito-chave com o tema estudado.',
            tags: [if (tag.isNotEmpty) tag, 'lacuna'],
          ),
        GeneratedCardDraft(
          front: 'Como "$topic" se conecta com outro conceito que você já domina?',
          back: 'Crie uma analogia simples ligando $topic a algo familiar.',
          tags: [if (tag.isNotEmpty) tag, 'analogia'],
        ),
      ];

      return templates.take(count).toList();
    }

    // Parse pasted text / summary lines into real flashcards
    final lines = input
        .split(RegExp(r'\r?\n|(?<=[.!?])\s+'))
        .map((l) => l.replaceFirst(RegExp(r'^[-*•\d.)]+\s*'), '').trim())
        .where((l) => l.length >= 12)
        .toList();

    for (final line in lines) {
      if (drafts.length >= count) break;

      // Pattern 1: "Termo: Definição" or "Termo - Definição"
      final colonMatch = RegExp(r'^([^:–—\-]{2,45})\s*[:–—\-]\s*(.{8,})$').firstMatch(line);
      if (colonMatch != null) {
        final term = colonMatch.group(1)!.trim();
        final def = colonMatch.group(2)!.trim();
        drafts.add(
          GeneratedCardDraft(
            front: 'O que é $term?',
            back: def,
            tags: const ['ia-offline'],
          ),
        );
        continue;
      }

      // Pattern 2: "X é Y" / "X são Y"
      final isMatch = RegExp(r'^([A-ZÁÉÍÓÚÂÊÔÃÕÇ][^,.]{2,40})\s+(é|são|significa|consiste em)\s+(.{8,})$')
          .firstMatch(line);
      if (isMatch != null) {
        final subject = isMatch.group(1)!.trim();
        final verb = isMatch.group(2)!.trim();
        final rest = isMatch.group(3)!.trim();

        if (includeCloze && drafts.length % 2 == 1) {
          final cleanRest = rest.replaceAll(RegExp(r'[.]+$'), '');
          drafts.add(
            GeneratedCardDraft(
              type: CardType.cloze,
              front: '$subject $verb {{c1::$cleanRest}}.',
              back: 'Extraído automaticamente do seu resumo.',
              tags: const ['ia-offline', 'lacuna'],
            ),
          );
        } else {
          drafts.add(
            GeneratedCardDraft(
              front: 'O que $subject $verb?',
              back: rest,
              tags: const ['ia-offline'],
            ),
          );
        }
        continue;
      }

      // Pattern 3: Cloze over longest meaningful word in sentence
      final words = line.split(RegExp(r'\s+'));
      final candidates = words
          .map((w) => w.replaceAll(RegExp(r'[^a-zA-Z0-9áéíóúâêôãõçÁÉÍÓÚÂÊÔÃÕÇ\-]'), ''))
          .where((w) => w.length >= 6)
          .toList()
        ..sort((a, b) => b.length.compareTo(a.length));

      if (includeCloze && candidates.isNotEmpty) {
        final target = candidates.first;
        final clozeFront = line.replaceFirst(target, '{{c1::$target}}');
        drafts.add(
          GeneratedCardDraft(
            type: CardType.cloze,
            front: clozeFront,
            back: 'Palavra-chave: $target',
            tags: const ['ia-offline', 'lacuna'],
          ),
        );
      } else {
        drafts.add(
          GeneratedCardDraft(
            front: 'Resuma a ideia principal desta afirmação:',
            back: line,
            tags: const ['ia-offline'],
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
        ? 'Misture cards "basic" e "cloze" (no formato {{c1::resposta}}).'
        : 'Use apenas cards do tipo "basic".';

    final prompt = isTopicMode
        ? 'Crie exatamente $count flashcards em português para aprender o tema "$input" com repetição espaçada. $clozeRule Responda SOMENTE um array JSON válido no formato [{"type":"basic"|"cloze","front":"...","back":"...","tags":["tag1"]}].'
        : 'A partir do texto abaixo, extraia exatamente $count flashcards claros, diretos e memorizáveis em português. $clozeRule Responda SOMENTE um array JSON válido no formato [{"type":"basic"|"cloze","front":"...","back":"...","tags":["tag1"]}].\n\nTexto:\n$input';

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
            'generationConfig': {
              'temperature': 0.4,
            },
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

    // Strip optional markdown code fences
    final cleaned = text
        .replaceAll(RegExp(r'^```json\s*', multiLine: true), '')
        .replaceAll(RegExp(r'^```\s*', multiLine: true), '')
        .replaceAll(RegExp(r'```$'), '')
        .trim();

    final parsed = jsonDecode(cleaned) as List<dynamic>;
    return parsed.map((item) {
      final map = item as Map<String, dynamic>;
      final type = (map['type'] as String?) == 'cloze'
          ? CardType.cloze
          : CardType.basic;
      final tags = (map['tags'] as List<dynamic>? ?? [])
          .map((t) => t.toString().trim())
          .where((t) => t.isNotEmpty)
          .toList();
      return GeneratedCardDraft(
        type: type,
        front: (map['front'] as String? ?? '').trim(),
        back: (map['back'] as String? ?? '').trim(),
        tags: tags.isEmpty ? ['ia'] : tags,
      );
    }).where((c) => c.front.isNotEmpty).toList();
  }
}
