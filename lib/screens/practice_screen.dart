import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/discrimination_drill.dart';
import '../models/question.dart';
import '../providers/app_provider.dart';
import '../services/bkt_engine.dart';
import '../theme/app_theme.dart';

enum _PracticeTab { questions, drills, mnemonics }

class PracticeScreen extends StatefulWidget {
  const PracticeScreen({super.key});

  @override
  State<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends State<PracticeScreen> {
  _PracticeTab _tab = _PracticeTab.questions;
  int _qIdx = 0;
  int? _selectedOption;
  bool _qSubmitted = false;
  bool _onlyErrors = false;
  StudyConfidence _confidence = StudyConfidence.unsure;

  int _drillIdx = 0;
  String? _selectedConcept;

  // Tracks which mnemonics are revealed for Active Recall
  final Set<String> _revealedMnemonics = {};

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Prática USMLE'),
        actions: [
          if (_tab == _PracticeTab.mnemonics)
            IconButton(
              tooltip: 'Novo mnemônico',
              onPressed: () => _showAddMnemonicDialog(context),
              icon: const Icon(Icons.add_rounded),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: SegmentedButton<_PracticeTab>(
              segments: const [
                ButtonSegment(
                  value: _PracticeTab.questions,
                  icon: Icon(Icons.quiz_outlined, size: 17),
                  label: Text('Questões'),
                ),
                ButtonSegment(
                  value: _PracticeTab.drills,
                  icon: Icon(Icons.compare_arrows_rounded, size: 17),
                  label: Text('Drills'),
                ),
                ButtonSegment(
                  value: _PracticeTab.mnemonics,
                  icon: Icon(Icons.psychology_outlined, size: 17),
                  label: Text('Mnemônicos'),
                ),
              ],
              selected: {_tab},
              onSelectionChanged: (s) => setState(() => _tab = s.first),
            ),
          ),
          Expanded(
            child: switch (_tab) {
              _PracticeTab.questions => _buildQuestions(provider),
              _PracticeTab.drills => _buildDrills(provider),
              _PracticeTab.mnemonics => _buildMnemonics(provider),
            },
          ),
        ],
      ),
    );
  }

  Widget _buildQuestions(AppProvider provider) {
    final errorCount = provider.errorQuestions.length;
    final list = _onlyErrors ? provider.errorQuestions : provider.questions;
    final theme = Theme.of(context);
    final letters = ['A', 'B', 'C', 'D', 'E'];

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 36),
      children: [
        // Error Log toggle chips
        Row(
          children: [
            ChoiceChip(
              label: Text(
                'Todas (${provider.questions.length})',
                style: TextStyle(
                  fontSize: 12,
                  color: !_onlyErrors ? Colors.white : null,
                ),
              ),
              selected: !_onlyErrors,
              onSelected: (_) => setState(() {
                _onlyErrors = false;
                _qIdx = 0;
                _selectedOption = null;
                _qSubmitted = false;
              }),
            ),
            const SizedBox(width: 8),
            ChoiceChip(
              label: Text(
                'Caderno de Erros ($errorCount)',
                style: TextStyle(
                  fontSize: 12,
                  color: _onlyErrors ? Colors.white : null,
                ),
              ),
              selected: _onlyErrors,
              selectedColor: AppTheme.accentCoral,
              onSelected: (_) => setState(() {
                _onlyErrors = true;
                _qIdx = 0;
                _selectedOption = null;
                _qSubmitted = false;
              }),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (list.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                children: [
                  const Text('✅', style: TextStyle(fontSize: 36)),
                  const SizedBox(height: 8),
                  Text(
                    _onlyErrors
                        ? 'Nenhum erro pendente no Caderno de Erros!'
                        : 'Nenhuma questão cadastrada.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
          )
        else ...[
          (() {
            final q = list[_qIdx % list.length];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Chip(label: Text('${q.systemId} • ${q.concept}')),
                    ),
                    const SizedBox(width: 6),
                    if (provider.errorQuestionIds.contains(q.id))
                      Chip(
                        backgroundColor: AppTheme.accentAmber.withValues(alpha: 0.14),
                        label: Text(
                          '${provider.errorStreakFor(q.id)}/2 p/ sair',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.accentAmber,
                          ),
                        ),
                      ),
                    const Spacer(),
                    Text(
                      '${(_qIdx % list.length) + 1}/${list.length}',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Text(
                      q.vignette,
                      style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ...q.options.asMap().entries.map((entry) {
                  final i = entry.key;
                  final text = entry.value;
                  final isSelected = _selectedOption == i;
                  final isCorrect = i == q.correctIndex;
                  final optNote = q.optionExplanations[i];

                  Color? borderColor;
                  Color? bgColor;
                  if (_qSubmitted) {
                    if (isCorrect) {
                      borderColor = AppTheme.secondary;
                      bgColor = AppTheme.secondary.withValues(alpha: 0.12);
                    } else if (isSelected && !isCorrect) {
                      borderColor = AppTheme.accentCoral;
                      bgColor = AppTheme.accentCoral.withValues(alpha: 0.12);
                    }
                  } else if (isSelected) {
                    borderColor = AppTheme.primary;
                    bgColor = AppTheme.primary.withValues(alpha: 0.1);
                  }

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: _qSubmitted
                          ? null
                          : () => setState(() => _selectedOption = i),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: bgColor ?? theme.cardTheme.color,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: borderColor ??
                                theme.dividerColor.withValues(alpha: 0.4),
                            width: (isSelected || (_qSubmitted && isCorrect))
                                ? 1.8
                                : 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  radius: 12,
                                  backgroundColor:
                                      borderColor?.withValues(alpha: 0.2) ??
                                          theme.colorScheme
                                              .surfaceContainerHighest,
                                  child: Text(
                                    letters[i % letters.length],
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: borderColor ??
                                          theme.colorScheme.onSurface,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    text,
                                    style: const TextStyle(fontSize: 14),
                                  ),
                                ),
                              ],
                            ),
                            if (_qSubmitted && !isCorrect && optNote != null) ...[
                              const SizedBox(height: 6),
                              Padding(
                                padding: const EdgeInsets.only(left: 34),
                                child: Text(
                                  'Por que está errada: $optNote',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: theme.colorScheme.onSurfaceVariant,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 8),
                if (!_qSubmitted) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: StudyConfidence.values.map((c) {
                      final active = _confidence == c;
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: ChoiceChip(
                          label: Text(
                            c == StudyConfidence.blindGuess
                                ? 'Chute'
                                : (c == StudyConfidence.unsure
                                    ? 'Dúvida'
                                    : 'Certeza'),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: active ? Colors.white : null,
                            ),
                          ),
                          selected: active,
                          onSelected: (_) => setState(() => _confidence = c),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton(
                      onPressed: _selectedOption == null
                          ? null
                          : () => _submitQuestion(provider, q),
                      child: const Text('Confirmar resposta'),
                    ),
                  ),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: (_selectedOption == q.correctIndex
                              ? AppTheme.secondary
                              : AppTheme.accentCoral)
                          .withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _selectedOption == q.correctIndex
                              ? 'Correto! (BKT atualizado)'
                              : 'Incorreto — salvo no Caderno de Erros',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: _selectedOption == q.correctIndex
                                ? AppTheme.secondary
                                : AppTheme.accentCoral,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(q.explanation, style: const TextStyle(height: 1.45)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: () {
                        setState(() {
                          _qIdx = (_qIdx + 1) % list.length;
                          _selectedOption = null;
                          _qSubmitted = false;
                          _confidence = StudyConfidence.unsure;
                        });
                      },
                      icon: const Icon(Icons.arrow_forward_rounded),
                      label: const Text('Próxima questão'),
                    ),
                  ),
                ],
              ],
            );
          })(),
        ],
      ],
    );
  }

  Future<void> _submitQuestion(AppProvider provider, UsmleQuestion q) async {
    final isCorrect = _selectedOption == q.correctIndex;
    setState(() => _qSubmitted = true);
    await provider.recordPracticeAttempt(
      systemId: q.systemId,
      itemId: q.id,
      isCorrect: isCorrect,
      confidence: _confidence,
      difficulty: q.difficulty,
      isQuestion: true,
    );
  }

  Widget _buildDrills(AppProvider provider) {
    final drills = provider.drills;
    if (drills.isEmpty) {
      return const Center(child: Text('Nenhum Discrimination Drill disponível.'));
    }
    final d = drills[_drillIdx % drills.length];
    final answered = _selectedConcept != null;
    final isCorrect = _selectedConcept == d.correctConcept;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 36),
      children: [
        Row(
          children: [
            Chip(label: Text('${d.systemId} • Pares confusíveis')),
            const Spacer(),
            Text(
              '${(_drillIdx % drills.length) + 1}/${drills.length}',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                const Text(
                  'PISTA DISCRIMINATIVA',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  d.promptClue,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            _DrillChoiceButton(
              label: d.conceptA,
              selected: _selectedConcept == d.conceptA,
              correct: d.conceptA == d.correctConcept,
              revealed: answered,
              onTap: answered
                  ? null
                  : () => _pickDrill(provider, d, d.conceptA),
            ),
            const SizedBox(width: 10),
            _DrillChoiceButton(
              label: d.conceptB,
              selected: _selectedConcept == d.conceptB,
              correct: d.conceptB == d.correctConcept,
              revealed: answered,
              onTap: answered
                  ? null
                  : () => _pickDrill(provider, d, d.conceptB),
            ),
          ],
        ),
        if (answered) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: (isCorrect ? AppTheme.secondary : AppTheme.accentCoral)
                  .withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isCorrect ? 'Acertou o pivô!' : 'Pivô correto: ${d.correctConcept}',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: isCorrect ? AppTheme.secondary : AppTheme.accentCoral,
                  ),
                ),
                const SizedBox(height: 6),
                Text(d.pivotExplanation, style: const TextStyle(height: 1.45)),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: (d.conceptA == d.correctConcept
                                  ? AppTheme.secondary
                                  : Colors.grey)
                              .withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${d.conceptA == d.correctConcept ? '✅' : '⚖️'} ${d.conceptA}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: (d.conceptB == d.correctConcept
                                  ? AppTheme.secondary
                                  : Colors.grey)
                              .withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '${d.conceptB == d.correctConcept ? '✅' : '⚖️'} ${d.conceptB}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: FilledButton.icon(
              onPressed: () => setState(() {
                _drillIdx = (_drillIdx + 1) % drills.length;
                _selectedConcept = null;
              }),
              icon: const Icon(Icons.arrow_forward_rounded),
              label: const Text('Próximo par'),
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _pickDrill(
    AppProvider provider,
    DiscriminationDrill d,
    String chosen,
  ) async {
    setState(() => _selectedConcept = chosen);
    await provider.recordPracticeAttempt(
      systemId: d.systemId,
      itemId: d.id,
      isCorrect: chosen == d.correctConcept,
      confidence: StudyConfidence.unsure,
      difficulty: ItemDifficulty.medium,
    );
  }

  Widget _buildMnemonics(AppProvider provider) {
    final list = provider.mnemonics;
    if (list.isEmpty) {
      return const Center(child: Text('Nenhum mnemônico cadastrado.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 36),
      itemCount: list.length,
      itemBuilder: (context, idx) {
        final m = list[idx];
        final revealed = _revealedMnemonics.contains(m.id);

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: () {
                setState(() {
                  if (revealed) {
                    _revealedMnemonics.remove(m.id);
                  } else {
                    _revealedMnemonics.add(m.id);
                  }
                });
              },
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            m.title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        Chip(
                          label: Text(
                            m.systemId,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (!revealed)
                      Text(
                        'Active Recall — tente lembrar o mecanismo e a sigla, depois toque para revelar.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          fontStyle: FontStyle.italic,
                        ),
                      )
                    else ...[
                      if (m.mechanism.isNotEmpty) ...[
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppTheme.primary.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Mecanismo: ${m.mechanism}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              height: 1.4,
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      Text(
                        m.content,
                        style: const TextStyle(fontSize: 14, height: 1.5),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _showAddMnemonicDialog(BuildContext context) async {
    final titleCtrl = TextEditingController();
    final mechCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    final conceptCtrl = TextEditingController();
    const systemId = 'Cardiovascular';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          MediaQuery.of(ctx).viewInsets.bottom + 24,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Novo mnemônico ativo',
                style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(labelText: 'Título / Acrônimo'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: mechCtrl,
                minLines: 2,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Mecanismo fisiopatológico (âncora causal)',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: conceptCtrl,
                decoration: const InputDecoration(labelText: 'Conceito (opcional)'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: contentCtrl,
                minLines: 3,
                maxLines: 6,
                decoration: const InputDecoration(labelText: 'Sigla expandida'),
              ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: () async {
                    if (titleCtrl.text.trim().isEmpty ||
                        contentCtrl.text.trim().isEmpty) {
                      return;
                    }
                    await context.read<AppProvider>().addMnemonic(
                          systemId: systemId,
                          title: titleCtrl.text,
                          mechanism: mechCtrl.text,
                          content: contentCtrl.text,
                          concept: conceptCtrl.text,
                        );
                    if (ctx.mounted) Navigator.pop(ctx);
                  },
                  child: const Text('Salvar mnemônico'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DrillChoiceButton extends StatelessWidget {
  final String label;
  final bool selected;
  final bool correct;
  final bool revealed;
  final VoidCallback? onTap;

  const _DrillChoiceButton({
    required this.label,
    required this.selected,
    required this.correct,
    required this.revealed,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Color color = AppTheme.primary;
    if (revealed) {
      if (correct) {
        color = AppTheme.secondary;
      } else if (selected) {
        color = AppTheme.accentCoral;
      } else {
        color = Colors.grey;
      }
    }

    return Expanded(
      child: Material(
        color: color.withValues(alpha: revealed ? 0.14 : 0.10),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            height: 88,
            padding: const EdgeInsets.all(12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: color.withValues(
                  alpha: selected || (revealed && correct) ? 0.9 : 0.3,
                ),
                width: selected || (revealed && correct) ? 2 : 1,
              ),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.w800,
                fontSize: 13,
                color: color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
