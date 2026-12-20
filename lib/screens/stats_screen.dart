import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../theme/app_theme.dart';

class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key});

  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  final _keyCtrl = TextEditingController();
  bool _keyLoaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_keyLoaded) {
      _keyCtrl.text = context.read<AppProvider>().geminiApiKey;
      _keyLoaded = true;
    }
  }

  @override
  void dispose() {
    _keyCtrl.dispose();
    super.dispose();
  }

  Future<void> _exportBackup() async {
    final jsonStr = await context.read<AppProvider>().exportBackupJson();
    await Clipboard.setData(ClipboardData(text: jsonStr));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Backup JSON copiado para a área de transferência!'),
        ),
      );
    }
  }

  Future<void> _importBackup() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['json'],
      );
      if (files.isEmpty) return;
      final file = files.first;
      String raw = '';
      final bytes = await file.readAsBytes();
      if (bytes.isNotEmpty) {
        raw = utf8.decode(bytes, allowMalformed: true);
      } else if (!kIsWeb && file.path != null) {
        raw = await File(file.path!).readAsString();
      }
      if (!mounted) return;
      final count = await context.read<AppProvider>().importBackupJson(raw);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Backup importado ($count cards).')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Arquivo JSON inválido.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final theme = Theme.of(context);
    final stats = provider.globalStats();
    final activity = provider.last7DaysActivity;
    final maxCount = activity.fold<int>(1, (m, e) => e.value > m ? e.value : m);
    final accuracyPct = (provider.overallAccuracy * 100).round();

    const dayLetters = ['S', 'T', 'Q', 'Q', 'S', 'S', 'D'];

    return Scaffold(
      appBar: AppBar(title: const Text('Progresso')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        children: [
          // Top stat grid
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  icon: '🔥',
                  value: '${provider.currentStreak}',
                  label: 'Dias seguidos',
                  color: AppTheme.accentAmber,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricCard(
                  icon: '✅',
                  value: '${provider.reviewedToday}',
                  label: 'Revisões hoje',
                  color: AppTheme.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _MetricCard(
                  icon: '🎯',
                  value: '$accuracyPct%',
                  label: 'Taxa de acerto',
                  color: AppTheme.secondary,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _MetricCard(
                  icon: '🏆',
                  value: '${stats.mastered}/${stats.total}',
                  label: 'Cards dominados',
                  color: AppTheme.accentSky,
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          // 7-day bar chart
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Últimos 7 dias',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    height: 130,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: activity.map((entry) {
                        final ratio = entry.value / maxCount;
                        final weekdayIdx = entry.key.weekday - 1;
                        return Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                '${entry.value}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                width: 22,
                                height: (ratio * 84).clamp(6.0, 84.0),
                                decoration: BoxDecoration(
                                  gradient: entry.value > 0
                                      ? const LinearGradient(
                                          begin: Alignment.bottomCenter,
                                          end: Alignment.topCenter,
                                          colors: [
                                            AppTheme.primary,
                                            AppTheme.accentSky,
                                          ],
                                        )
                                      : null,
                                  color: entry.value == 0
                                      ? theme.colorScheme.surfaceContainerHighest
                                      : null,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                dayLetters[weekdayIdx],
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 14),

          // Card distribution
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Distribuição dos cards',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 14),
                  _DistRow('Novos', stats.newCards, stats.total, AppTheme.accentSky),
                  _DistRow('Aprendendo', stats.learning, stats.total, AppTheme.accentAmber),
                  _DistRow('Em revisão', stats.review, stats.total, AppTheme.primary),
                  _DistRow('Dominados', stats.mastered, stats.total, AppTheme.secondary),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),

          Text(
            'Configurações',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),

          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'Meta diária',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const Spacer(),
                      Text(
                        '${provider.dailyGoal} revisões/dia',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.primary,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: provider.dailyGoal.toDouble(),
                    min: 5,
                    max: 100,
                    divisions: 19,
                    onChanged: (v) => provider.setDailyGoal(v.round()),
                  ),
                  const Divider(),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Text(
                        'Retenção desejada (FSRS)',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const Spacer(),
                      Text(
                        '${(provider.desiredRetention * 100).round()}%',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.secondary,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: provider.desiredRetention,
                    min: 0.75,
                    max: 0.97,
                    divisions: 22,
                    onChanged: (v) => provider.setDesiredRetention(v),
                  ),
                  const Divider(),
                  const SizedBox(height: 8),
                  const Text('Tema', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(value: ThemeMode.system, label: Text('Sistema')),
                      ButtonSegment(value: ThemeMode.light, label: Text('Claro')),
                      ButtonSegment(value: ThemeMode.dark, label: Text('Escuro')),
                    ],
                    selected: {provider.themeMode},
                    onSelectionChanged: (s) => provider.setThemeMode(s.first),
                  ),
                  const Divider(height: 28),
                  const Text(
                    'Chave Gemini AI (opcional)',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Salva apenas no seu aparelho. Sem ela, o gerador usa o modo offline inteligente.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _keyCtrl,
                          obscureText: true,
                          decoration: const InputDecoration(
                            hintText: 'AIza...',
                            prefixIcon: Icon(Icons.key_rounded),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () async {
                          await provider.setGeminiApiKey(_keyCtrl.text);
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Chave salva localmente!')),
                            );
                          }
                        },
                        child: const Text('Salvar'),
                      ),
                    ],
                  ),
                  const Divider(height: 28),
                  const Text(
                    'Backup offline',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _exportBackup,
                          icon: const Icon(Icons.copy_all_rounded, size: 18),
                          label: const Text('Copiar JSON'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _importBackup,
                          icon: const Icon(Icons.download_rounded, size: 18),
                          label: const Text('Importar JSON'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String icon;
  final String value;
  final String label;
  final Color color;

  const _MetricCard({
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(icon, style: const TextStyle(fontSize: 20)),
            const SizedBox(height: 8),
            Text(
              value,
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DistRow extends StatelessWidget {
  final String label;
  final int count;
  final int total;
  final Color color;

  const _DistRow(this.label, this.count, this.total, this.color);

  @override
  Widget build(BuildContext context) {
    final ratio = total == 0 ? 0.0 : count / total;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        children: [
          Row(
            children: [
              Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              const Spacer(),
              Text('$count', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: color)),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: ratio,
              minHeight: 7,
              backgroundColor: color.withValues(alpha: 0.12),
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ],
      ),
    );
  }
}
