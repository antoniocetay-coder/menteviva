import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../models/flashcard.dart';
import '../providers/app_provider.dart';
import '../services/cloze_parser.dart';
import '../theme/app_theme.dart';
import '../widgets/cloze_text.dart';

class CardEditorScreen extends StatefulWidget {
  final String? initialDeckId;
  final Flashcard? existingCard;

  const CardEditorScreen({
    super.key,
    this.initialDeckId,
    this.existingCard,
  });

  @override
  State<CardEditorScreen> createState() => _CardEditorScreenState();
}

class _CardEditorScreenState extends State<CardEditorScreen> {
  final _frontCtrl = TextEditingController();
  final _backCtrl = TextEditingController();
  final _tagsCtrl = TextEditingController();
  final _imagePicker = ImagePicker();

  CardType _type = CardType.basic;
  String? _deckId;
  String? _imagePath;
  String? _audioPath;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final card = widget.existingCard;
    if (card != null) {
      _frontCtrl.text = card.front;
      _backCtrl.text = card.back;
      _tagsCtrl.text = card.tags.join(', ');
      _type = card.type;
      _deckId = card.deckId;
      _imagePath = card.imagePath;
      _audioPath = card.audioPath;
    } else {
      _deckId = widget.initialDeckId;
    }
    _frontCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _frontCtrl.dispose();
    _backCtrl.dispose();
    _tagsCtrl.dispose();
    super.dispose();
  }

  void _wrapSelectionAsCloze() {
    final sel = _frontCtrl.selection;
    final text = _frontCtrl.text;
    if (sel.isValid && !sel.isCollapsed) {
      final wrapped = ClozeParser.wrapSelection(text, sel.start, sel.end);
      _frontCtrl.value = TextEditingValue(
        text: wrapped,
        selection: TextSelection.collapsed(offset: wrapped.length),
      );
      setState(() => _type = CardType.cloze);
    } else {
      final insertion = '{{c1::resposta}}';
      final pos = sel.isValid ? sel.start : text.length;
      final updated = '${text.substring(0, pos)}$insertion${text.substring(pos)}';
      _frontCtrl.value = TextEditingValue(
        text: updated,
        selection: TextSelection(
          baseOffset: pos + 6,
          extentOffset: pos + 14,
        ),
      );
      setState(() => _type = CardType.cloze);
    }
  }

  Future<void> _pickImage() async {
    try {
      final file = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 80,
      );
      if (file != null) {
        setState(() => _imagePath = file.path);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível selecionar imagem.')),
        );
      }
    }
  }

  Future<void> _pickAudio() async {
    try {
      final files = await FilePicker.pickFiles(type: FileType.audio);
      if (files.isNotEmpty) {
        final path = files.first.path;
        if (path != null) {
          setState(() => _audioPath = path);
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível selecionar áudio.')),
        );
      }
    }
  }

  Future<void> _save({bool createAnother = false}) async {
    final front = _frontCtrl.text.trim();
    if (front.isEmpty || _deckId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Preencha a frente do card e escolha um baralho.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    final tags = _tagsCtrl.text
        .split(',')
        .map((t) => t.trim().toLowerCase())
        .where((t) => t.isNotEmpty)
        .toList();

    await context.read<AppProvider>().saveCard(
          existingId: widget.existingCard?.id,
          deckId: _deckId!,
          type: _type,
          front: front,
          back: _backCtrl.text,
          tags: tags,
          imagePath: _imagePath,
          audioPath: _audioPath,
        );

    if (!mounted) return;
    setState(() => _saving = false);

    if (createAnother) {
      _frontCtrl.clear();
      _backCtrl.clear();
      setState(() {
        _imagePath = null;
        _audioPath = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Card salvo! Pronto para o próximo.')),
      );
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final decks = provider.decks;
    _deckId ??= decks.isNotEmpty ? decks.first.id : null;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.existingCard == null ? 'Novo flashcard' : 'Editar card'),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => _save(),
            child: const Text('Salvar', style: TextStyle(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          // Card type selector
          SegmentedButton<CardType>(
            segments: const [
              ButtonSegment(
                value: CardType.basic,
                icon: Icon(Icons.flip_rounded),
                label: Text('Básico'),
              ),
              ButtonSegment(
                value: CardType.cloze,
                icon: Icon(Icons.space_bar_rounded),
                label: Text('Lacunas (Cloze)'),
              ),
            ],
            selected: {_type},
            onSelectionChanged: (set) => setState(() => _type = set.first),
          ),

          const SizedBox(height: 16),

          // Deck dropdown
          if (decks.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Text('Crie um baralho primeiro antes de adicionar cards.'),
              ),
            )
          else
            DropdownButtonFormField<String>(
              initialValue: _deckId,
              decoration: const InputDecoration(
                labelText: 'Baralho',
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
              onChanged: (v) => setState(() => _deckId = v),
            ),

          const SizedBox(height: 16),

          // Front text
          Row(
            children: [
              Text(
                _type == CardType.cloze ? 'Frase com lacuna' : 'Frente (Pergunta)',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _wrapSelectionAsCloze,
                icon: const Icon(Icons.auto_fix_high_rounded, size: 16),
                label: const Text('Ocultar seleção'),
              ),
            ],
          ),
          TextField(
            controller: _frontCtrl,
            minLines: 3,
            maxLines: 6,
            decoration: InputDecoration(
              hintText: _type == CardType.cloze
                  ? 'Ex: A capital do Brasil é {{c1::Brasília}}.'
                  : 'Ex: O que significa "resiliência"?',
            ),
          ),
          if (_frontCtrl.text.trim().isNotEmpty &&
              _frontCtrl.text.trim().split(RegExp(r'\s+')).length > 20) ...[
            const SizedBox(height: 6),
            const Row(
              children: [
                Icon(Icons.lightbulb_outline_rounded,
                    size: 15, color: AppTheme.accentAmber),
                SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Dica Active Recall: frente com mais de 20 palavras — tente quebrar em 1 fato atômico.',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.accentAmber,
                    ),
                  ),
                ),
              ],
            ),
          ],

          // Live preview for Cloze
          if (_type == CardType.cloze && ClozeParser.hasCloze(_frontCtrl.text)) ...[
            const SizedBox(height: 10),
            Card(
              color: AppTheme.primary.withValues(alpha: 0.06),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PRÉVIA DO ESTUDO',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1,
                        color: AppTheme.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    ClozeText(
                      text: _frontCtrl.text,
                      reveal: false,
                      textAlign: TextAlign.left,
                      style: const TextStyle(fontSize: 16),
                    ),
                  ],
                ),
              ),
            ),
          ],

          const SizedBox(height: 16),

          Text(
            _type == CardType.cloze ? 'Explicação / dica (opcional)' : 'Verso (Resposta)',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _backCtrl,
            minLines: 3,
            maxLines: 6,
            decoration: const InputDecoration(
              hintText: 'Ex: Capacidade de se adaptar e se recuperar frente a adversidades.',
            ),
          ),

          const SizedBox(height: 16),

          TextField(
            controller: _tagsCtrl,
            decoration: const InputDecoration(
              labelText: 'Tags (separadas por vírgula)',
              hintText: 'Ex: prova, capítulo-1, revisão',
              prefixIcon: Icon(Icons.tag_rounded),
            ),
          ),

          const SizedBox(height: 18),

          const Text('Mídia local (opcional)', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickImage,
                  icon: const Icon(Icons.image_outlined),
                  label: Text(_imagePath == null ? 'Anexar imagem' : 'Trocar imagem'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickAudio,
                  icon: const Icon(Icons.audiotrack_outlined),
                  label: Text(_audioPath == null ? 'Anexar áudio' : 'Trocar áudio'),
                ),
              ),
            ],
          ),

          if (_imagePath != null && !kIsWeb && File(_imagePath!).existsSync()) ...[
            const SizedBox(height: 12),
            Stack(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(14),
                  child: Image.file(
                    File(_imagePath!),
                    height: 140,
                    width: double.infinity,
                    fit: BoxFit.cover,
                  ),
                ),
                Positioned(
                  right: 8,
                  top: 8,
                  child: IconButton.filledTonal(
                    onPressed: () => setState(() => _imagePath = null),
                    icon: const Icon(Icons.close_rounded, size: 18),
                  ),
                ),
              ],
            ),
          ],

          if (_audioPath != null) ...[
            const SizedBox(height: 10),
            Chip(
              avatar: const Icon(Icons.audiotrack_rounded, size: 18),
              label: Text(_audioPath!.split('/').last),
              onDeleted: () => setState(() => _audioPath = null),
            ),
          ],

          const SizedBox(height: 24),

          if (widget.existingCard == null)
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _saving ? null : () => _save(createAnother: true),
                    child: const Text('Salvar e criar outro'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: _saving ? null : () => _save(),
                    child: const Text('Salvar card'),
                  ),
                ),
              ],
            )
          else
            FilledButton(
              onPressed: _saving ? null : () => _save(),
              child: const Text('Atualizar card'),
            ),
        ],
      ),
    );
  }
}
