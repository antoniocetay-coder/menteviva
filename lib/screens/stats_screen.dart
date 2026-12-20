import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../services/bkt_engine.dart';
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
          SnackBar(content: Text('Backup validado e importado ($count cards).')),
        );
      }
    } on FormatException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.message)),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Arquivo JSON inválido ou incompatível.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final theme = Theme.of(context);
    final stats = provider.globalStats();
    final accuracyPct = (provider.overallAccuracy * 100).round();
    final passPct = (provider.step1PassProbability * 100).round();
    final step2Score = provider.step2CkProjectedScore;
    final forecast = provider.workloadForecast30d;
    final maxForecast = forecast.fold<int>(1, (m, e) => e > m ? e : m);
    final heatmap = provider.heatmap84Days;
    final weakSystems = provider.weakSystems;

    return Scaffold(
      appBar: AppBar(title: const Text('Prontidão & Progresso')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        children: [
          // Exam countdown (Dedicated Period)
          if (provider.daysUntilExam != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.event_available_rounded,
                      color: AppTheme.primary),
                  const SizedBox(width: 10),
                  Text(
                    provider.daysUntilExam! >= 0
                        ? 'Contagem para a prova: ${provider.daysUntilExam} dia(s)'
                        : 'Data da prova já passou — atualize abaixo.',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Long-term score projections isolated to reduce daily test anxiety
          Card(
            child: ExpansionTile(
              shape: const Border(),
              leading: const Icon(Icons.trending_up_rounded,
                  color: AppTheme.secondary),
              title: const Text(
                'Projeções de longo prazo (opcional)',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
              ),
              subtitle: const Text(
                'Step 1 Pass Prob. & Step 2 CK estimado',
                style: TextStyle(fontSize: 12),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          children: [
                            const Text('STEP 1 PASS PROB.',
                                style: TextStyle(
                                    fontSize: 10, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            Text(
                              '$passPct%',
                              style: const TextStyle(
                                color: AppTheme.secondary,
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: Column(
                          children: [
                            const Text('STEP 2 CK PROJ.',
                                style: TextStyle(
                                    fontSize: 10, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 4),
                            Text(
                              '$step2Score',
                              style: const TextStyle(
                                color: AppTheme.primary,
                                fontSize: 26,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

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
                  label: 'Dominados',
                  color: AppTheme.accentSky,
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // 30-day Workload Forecast (FSRS)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Carga futura prevista (30 dias FSRS)',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 68,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: forecast.map((count) {
                        final ratio = count / maxForecast;
                        return Expanded(
                          child: Container(
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            height: (ratio * 60).clamp(4.0, 60.0),
                            decoration: BoxDecoration(
                              color: count > 0
                                  ? AppTheme.primary.withValues(alpha: 0.78)
                                  : theme.colorScheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Hoje', style: TextStyle(fontSize: 10)),
                      Text('+15d', style: TextStyle(fontSize: 10)),
                      Text('+30d', style: TextStyle(fontSize: 10)),
                    ],
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // 12-week study heatmap
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Consistência (últimas 12 semanas)',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 10),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 14,
                      crossAxisSpacing: 4,
                      mainAxisSpacing: 4,
                    ),
                    itemCount: heatmap.length,
                    itemBuilder: (_, i) {
                      final val = heatmap[i];
                      final color = val == 0
                          ? theme.colorScheme.surfaceContainerHighest
                          : (val < 5
                              ? AppTheme.secondary.withValues(alpha: 0.35)
                              : (val < 15
                                  ? AppTheme.secondary.withValues(alpha: 0.7)
                                  : AppTheme.secondary));
                      return Container(
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 12),

          // Weak systems by BKT
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Domínio BKT por sistema (prioridade)',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...weakSystems.take(6).map((deck) {
                    final p = provider.masteryForSystem(deck.id);
                    final level = BktEngine.classifyMastery(p);
                    final color = Color(deck.colorValue);
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Text('${deck.emoji} ${deck.name}',
                                  style: const TextStyle(
                                      fontSize: 13, fontWeight: FontWeight.w600)),
                              const Spacer(),
                              Text(
                                '${(p * 100).round()}% • ${level.label}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: color,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: p,
                              minHeight: 6,
                              backgroundColor: color.withValues(alpha: 0.12),
                              valueColor: AlwaysStoppedAnimation(color),
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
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
                      const Text('Meta diária',
                          style: TextStyle(fontWeight: FontWeight.w600)),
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
                      const Text('Retenção desejada (FSRS)',
                          style: TextStyle(fontWeight: FontWeight.w600)),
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
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: () => provider.setDesiredRetention(0.95),
                      icon: const Icon(Icons.bolt_rounded, size: 16),
                      label: const Text('Modo Pré-Prova (95%)'),
                    ),
                  ),
                  const Divider(),
                  Row(
                    children: [
                      const Text('Teto de cards novos/dia',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      const Spacer(),
                      Text(
                        '${provider.maxNewCardsPerDay}/dia',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.accentSky,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: provider.maxNewCardsPerDay.toDouble(),
                    min: 5,
                    max: 60,
                    divisions: 11,
                    onChanged: (v) => provider.setMaxNewCardsPerDay(v.round()),
                  ),
                  Row(
                    children: [
                      const Text('Repetições "Again" na sessão',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      const Spacer(),
                      Text(
                        '${provider.maxAgainRepeats}x',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.accentAmber,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: provider.maxAgainRepeats.toDouble(),
                    min: 1,
                    max: 3,
                    divisions: 2,
                    onChanged: (v) => provider.setMaxAgainRepeats(v.round()),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Mostrar telemetria R/S/D no estudo',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Desativado = Modo Zen (menor carga cognitiva)',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: provider.showTelemetry,
                    onChanged: (v) => provider.setShowTelemetry(v),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.event_rounded),
                    title: const Text(
                      'Data da prova (Countdown)',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text(
                      provider.examDate == null
                          ? 'Não definida'
                          : '${provider.examDate!.day}/${provider.examDate!.month}/${provider.examDate!.year}',
                    ),
                    trailing: TextButton(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: context,
                          initialDate: provider.examDate ??
                              DateTime.now().add(const Duration(days: 60)),
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 730)),
                        );
                        if (picked != null && context.mounted) {
                          await provider.setExamDate(picked);
                        }
                      },
                      child: const Text('Definir'),
                    ),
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
                  const Text('Chave Gemini AI (armazenamento seguro)',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Text(
                    'Protegida via Keystore/Encrypted Storage local. Sem ela, usa modo offline.',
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
                              const SnackBar(
                                content: Text('Chave salva com criptografia local!'),
                              ),
                            );
                          }
                        },
                        child: const Text('Salvar'),
                      ),
                    ],
                  ),
                  const Divider(height: 28),
                  const Text('Backup offline (validado)',
                      style: TextStyle(fontWeight: FontWeight.w600)),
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
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(icon, style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
