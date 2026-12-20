import 'dart:convert';
import '../services/bkt_engine.dart';

class UsmleQuestion {
  final String id;
  final String systemId;
  final String concept;
  final String vignette;
  final List<String> options; // 4 or 5 options
  final int correctIndex;
  final String explanation;
  final Map<int, String> optionExplanations;
  final ItemDifficulty difficulty;
  final bool isIsomorphic;
  final DateTime createdAt;

  const UsmleQuestion({
    required this.id,
    required this.systemId,
    required this.concept,
    required this.vignette,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    this.optionExplanations = const {},
    this.difficulty = ItemDifficulty.medium,
    this.isIsomorphic = false,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    final encodedExplanations = {
      for (final entry in optionExplanations.entries)
        entry.key.toString(): entry.value,
    };
    return {
      'id': id,
      'systemId': systemId,
      'concept': concept,
      'vignette': vignette,
      'optionsJson': jsonEncode(options),
      'correctIndex': correctIndex,
      'explanation': explanation,
      'optionExplanationsJson': jsonEncode(encodedExplanations),
      'difficulty': difficulty.name,
      'isIsomorphic': isIsomorphic ? 1 : 0,
      'createdAt': createdAt.toUtc().toIso8601String(),
    };
  }

  factory UsmleQuestion.fromMap(Map<String, dynamic> map) {
    final rawOptions = map['optionsJson'] as String? ?? '[]';
    final decoded = (jsonDecode(rawOptions) as List<dynamic>)
        .map((e) => e.toString())
        .toList();

    final parsedExplanations = <int, String>{};
    final rawExp = map['optionExplanationsJson'] as String?;
    if (rawExp != null && rawExp.trim().isNotEmpty) {
      try {
        final expMap = jsonDecode(rawExp);
        if (expMap is Map) {
          expMap.forEach((k, v) {
            final idx = int.tryParse(k.toString());
            if (idx != null && v != null) {
              parsedExplanations[idx] = v.toString();
            }
          });
        }
      } catch (_) {
        // Keep empty map on malformed optional explanations
      }
    }

    final diffName = map['difficulty'] as String? ?? 'medium';

    return UsmleQuestion(
      id: map['id'] as String,
      systemId: map['systemId'] as String,
      concept: (map['concept'] as String?) ?? '',
      vignette: map['vignette'] as String,
      options: decoded,
      correctIndex: (map['correctIndex'] as num?)?.toInt() ?? 0,
      explanation: (map['explanation'] as String?) ?? '',
      optionExplanations: parsedExplanations,
      difficulty: ItemDifficulty.values.firstWhere(
        (e) => e.name == diffName,
        orElse: () => ItemDifficulty.medium,
      ),
      isIsomorphic: ((map['isIsomorphic'] as int?) ?? 0) == 1,
      createdAt:
          DateTime.tryParse((map['createdAt'] as String?) ?? '')?.toUtc() ??
              DateTime.now().toUtc(),
    );
  }
}
