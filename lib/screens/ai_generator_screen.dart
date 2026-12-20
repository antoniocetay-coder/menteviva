import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/flashcard.dart';
import '../providers/app_provider.dart';
import '../services/ai_card_generator.dart';
import '../services/cloze_parser.dart';
import '../theme/app_theme.dart';

enum _GeneratorMode { topic, text }

class AiGeneratorScreen extends StatefulWidget {
  const AiGeneratorScreen({super.key});

  @override
  State<AiGeneratorScreen> createState() => _AiGeneratorScreenState();
}

class _AiGeneratorScreenState extends State<AiGeneratorScreen> {
  final _inputCtrl = TextEditingController();
  _GeneratorMode _mode = _GeneratorMode.text;
  int _count = 5;
  bool _includeCloze = true;
  bool _loading = false;
  String? _targetDeckId;
  String? _sourceNote;
  List<GeneratedCardDraft> _drafts = [];

  @override
  void dispose() {
    _inputCtrl.dispose();
    super.dispose();
  }

  Future<void> _importTextFile() async {
    try {
      final files = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['txt', 'md'],
      );
      if (files.isEmpty) return;

      final file = files.first;
      String content = '';
      final bytes = await file.readAsBytes();
      if (bytes.isNotEmpty) {
        content = utf8.decode(bytes, allowMalformed: true);
      } else if (!kIsWeb && file.path != null) {
        content = await File(file.path!).readAsString();
      }

      if (content.trim().isNotEmpty) {
        setState(() {
          _mode = _GeneratorMode.text;
          _inputCtrl.text = content.trim();
        });
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Arquivo "${file.name}" carregado!')),
          );
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Erro ao ler arquivo (.txt ou .md).')),
        );
      }
    }
  }

  Future<void> _generate() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _mode == _GeneratorMode.topic
                ? 'Digite um tema para gerar flashcards.'
                : 'Cole um texto ou importe um arquivo.',
          ),
        ),
      );
      return;
    }

    setState(() {
      _loading = true;
      _sourceNote = null;
    });

    final provider = context.read<AppProvider>();
    final result = await AiCardGenerator.generate(
      input: text,
      isTopicMode: _mode == _GeneratorMode.topic,
      count: _count,
      includeCloze: _includeCloze,
      geminiApiKey: provider.geminiApiKey,
      existingFronts: provider.existingCardFronts,
    );

    if (!mounted) return;
    setState(() {
      _loading = false;
      _drafts = result.cards;
      _sourceNote = result.sourceNote;
    });
  }

  Future<void> _saveSelected() async {
    final provider = context.read<AppProvider>();
    final deckId = _targetDeckId ??
        (provider.decks.isNotEmpty ? provider.decks.first.id : null);
    if (deckId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Crie um baralho primeiro.')),
      );
      return;
    }

    final saved = await provider.saveGeneratedDrafts(
      deckId: deckId,
      drafts: _drafts,
    );
    if (!mounted) return;

    if (saved > 0) {
      setState(() {
        _drafts = [];
        _sourceNote = null;
        _inputCtrl.clear();
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('$saved cards adicionados ao baralho!')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final theme = Theme.of(context);
    final decks = provider.decks;
    _targetDeckId ??= decks.isNotEmpty ? decks.first.id : null;
    final hasRemoteKey = provider.geminiApiKey.trim().isNotEmpty;
    final selectedCount = _drafts.where((d) => d.selected).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Gerador com IA'),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Chip(
              avatar: Icon(
                hasRemoteKey ? Icons.cloud_done_rounded : Icons.offline_bolt_rounded,
                size: 16,
                color: hasRemoteKey ? AppTheme.secondary : AppTheme.accentAmber,
              ),
              label: Text(
                hasRemoteKey ? 'Gemini ativo' : 'Modo offline',
                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 40),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SegmentedButton<_GeneratorMode>(
                    segments: const [
                      ButtonSegment(
                        value: _GeneratorMode.text,
                        icon: Icon(Icons.notes_rounded),
                        label: Text('Texto / Resumo'),
                      ),
                      ButtonSegment(
                        value: _GeneratorMode.topic,
                        icon: Icon(Icons.lightbulb_outline_rounded),
                        label: Text('Por tema'),
                      ),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (s) => setState(() => _mode = s.first),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _inputCtrl,
                    minLines: _mode == _GeneratorMode.text ? 4 : 2,
                    maxLines: _mode == _GeneratorMode.text ? 8 : 3,
                    decoration: InputDecoration(
                      hintText: _mode == _GeneratorMode.topic
                          ? 'Ex: Fotossíntese, Revolução Francesa, React Hooks...'
                          : 'Cole suas anotações, resumo de aula ou definições...\nEx:\nMitocôndria: Organela responsável pela respiração celular.',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      if (_mode == _GeneratorMode.text)
                        OutlinedButton.icon(
                          onPressed: _importTextFile,
                          icon: const Icon(Icons.upload_file_rounded, size: 18),
                          label: const Text('Importar .txt / .md'),
                        ),
                      const Spacer(),
                      Text(
                        '$_count cards',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  Slider(
                    value: _count.toDouble(),
                    min: 3,
                    max: 12,
                    divisions: 9,
                    label: '$_count cards',
                    onChanged: (v) => setState(() => _count = v.round()),
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text(
                      'Incluir cards de lacuna (Cloze)',
                      style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                    ),
                    value: _includeCloze,
                    onChanged: (v) => setState(() => _includeCloze = v),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton.icon(
                      onPressed: _loading ? null : _generate,
                      icon: _loading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.auto_awesome_rounded),
                      label: Text(_loading ? 'Gerando cards...' : 'Gerar flashcards'),
                    ),
                  ),
                ],
              ),
            ),
          ),

          if (_sourceNote != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  const Icon(Icons.info_outline_rounded, size: 18, color: AppTheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _sourceNote!,
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.colorScheme.onSurface,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          if (_drafts.isNotEmpty) ...[
            const SizedBox(height: 20),
            Row(
              children: [
                Text(
                  'Prévia ($selectedCount selecionados)',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () {
                    final allSelected = _drafts.every((d) => d.selected);
                    setState(() {
                      for (final d in _drafts) {
                        d.selected = !allSelected;
                      }
                    });
                  },
                  child: Text(
                    _drafts.every((d) => d.selected)
                        ? 'Desmarcar todos'
                        : 'Marcar todos',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ..._drafts.asMap().entries.map((entry) {
              final draft = entry.value;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Card(
                  child: CheckboxListTile(
                    value: draft.selected,
                    onChanged: (v) => setState(() => draft.selected = v ?? false),
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Row(
                      children: [
                        if (draft.type == CardType.cloze)
                          Container(
                            margin: const EdgeInsets.only(right: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text(
                              'Cloze',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.primary,
                              ),
                            ),
                          ),
                        Expanded(
                          child: Text(
                            draft.type == CardType.cloze
                                ? ClozeParser.toQuestionText(draft.front)
                                : draft.front,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                            ),
                          ),
                        ),
                      ],
                    ),
                    subtitle: draft.back.isNotEmpty
                        ? Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(
                              draft.back,
                              style: const TextStyle(fontSize: 13),
                            ),
                          )
                        : null,
                  ),
                ),
              );
            }),
            const SizedBox(height: 12),
            if (decks.isNotEmpty)
              DropdownButtonFormField<String>(
                initialValue: _targetDeckId,
                decoration: const InputDecoration(
                  labelText: 'Salvar no baralho',
                  prefixIcon: Icon(Icons.folder_outlined),
                ),
                items: decks
                    .map(
                      (d) => DropdownMenuItem(
                        value: d.id,
                        child: Text('${d.emoji} ${d.name}'),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _targetDeckId = v),
              ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: FilledButton.icon(
                onPressed: selectedCount > 0 ? _saveSelected : null,
                style: FilledButton.styleFrom(backgroundColor: AppTheme.secondary),
                icon: const Icon(Icons.check_rounded),
                label: Text('Salvar $selectedCount cards no baralho'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
