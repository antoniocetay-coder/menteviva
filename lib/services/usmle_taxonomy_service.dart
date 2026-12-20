import 'dart:convert';
import 'package:flutter/services.dart';

class UsmleSystemInfo {
  final String key;
  final String displayName;
  final String emoji;
  final int colorValue;
  final Map<String, List<String>> subgroups;

  const UsmleSystemInfo({
    required this.key,
    required this.displayName,
    required this.emoji,
    required this.colorValue,
    required this.subgroups,
  });

  int get totalConcepts =>
      subgroups.values.fold<int>(0, (sum, list) => sum + list.length);
}

class UsmleTaxonomyService {
  List<UsmleSystemInfo> _systems = [];
  Map<String, List<String>> _prerequisites = {};
  bool _loaded = false;

  bool get loaded => _loaded;
  List<UsmleSystemInfo> get systems => List.unmodifiable(_systems);
  Map<String, List<String>> get prerequisites =>
      Map.unmodifiable(_prerequisites);

  Future<void> load() async {
    if (_loaded) return;
    try {
      final taxRaw = await rootBundle.loadString('assets/usmle/taxonomy.json');
      final preRaw =
          await rootBundle.loadString('assets/usmle/prerequisite.json');

      final taxJson = jsonDecode(taxRaw) as Map<String, dynamic>;
      final preJson = jsonDecode(preRaw) as Map<String, dynamic>;

      _prerequisites = preJson.map((k, v) {
        final list = (v as List<dynamic>).map((e) => e.toString()).toList();
        return MapEntry(k, list);
      });

      final systems = <UsmleSystemInfo>[];
      taxJson.forEach((key, value) {
        final subgroups = <String, List<String>>{};
        if (value is Map<String, dynamic>) {
          value.forEach((subKey, topics) {
            if (topics is List<dynamic>) {
              subgroups[subKey] = topics.map((t) => t.toString()).toList();
            }
          });
        }
        final meta = _systemMeta(key);
        systems.add(
          UsmleSystemInfo(
            key: key,
            displayName: meta.$1,
            emoji: meta.$2,
            colorValue: meta.$3,
            subgroups: subgroups,
          ),
        );
      });

      _systems = systems;
      _loaded = true;
    } catch (_) {
      _loaded = true;
    }
  }

  List<String> prerequisitesFor(String concept) {
    return _prerequisites[concept] ?? const [];
  }

  UsmleSystemInfo? systemByKey(String key) {
    try {
      return _systems.firstWhere((s) => s.key == key);
    } catch (_) {
      return null;
    }
  }

  static (String, String, int) _systemMeta(String key) {
    return switch (key) {
      'General_Principles' => ('General Principles', '🧬', 0xFF6366F1),
      'Microbiology' => ('Microbiology', '🦠', 0xFF10B981),
      'Cardiovascular' => ('Cardiovascular', '❤️', 0xFFEF4444),
      'Renal' => ('Renal', '🫘', 0xFF0EA5E9),
      'Endocrine' => ('Endocrine', '🦋', 0xFFF59E0B),
      'Neurology' => ('Neurology', '🧠', 0xFF8B5CF6),
      'Psychiatry' => ('Psychiatry', '💭', 0xFFEC4899),
      'Pulmonology' => ('Pulmonology', '🫁', 0xFF14B8A6),
      'Gastroenterology' => ('Gastroenterology', '🩺', 0xFFF97316),
      'Hematology' => ('Hematology', '🩸', 0xFFDC2626),
      'Musculoskeletal' => ('Musculoskeletal', '🦴', 0xFF64748B),
      'Reproductive_OB_GYN' => ('Reproductive / OB-GYN', '👶', 0xFFD946EF),
      'Dermatology' => ('Dermatology', '🧴', 0xFFEAB308),
      'Ophthalmology' => ('Ophthalmology', '👁️', 0xFF06B6D4),
      'ENT' => ('ENT', '👂', 0xFF3B82F6),
      'Public_Health_Sciences' => ('Public Health', '📊', 0xFF22C55E),
      _ => (key.replaceAll('_', ' '), '📚', 0xFF5B5CF6),
    };
  }
}
