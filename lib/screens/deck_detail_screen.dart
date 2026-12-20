import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/flashcard.dart';
import '../providers/app_provider.dart';
import '../services/cloze_parser.dart';
import '../services/sm2_scheduler.dart';
import '../theme/app_theme.dart';
import 'card_editor_screen.dart';
import 'study_screen.dart';

class DeckDetailScreen extends StatefulWidget {
  final String deckId;
  const DeckDetailScreen({super.key, required this.deckId});

  @override
  State<DeckDetailScreen> createState() => _DeckDetailScreenState();
}

class _DeckDetailScreenState extends State<DeckDetailScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final deck = provider.deckById(widget.deckId);
    if (deck == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Center(child: Text('Baralho não encontrado.')),
      );
    }

    final stats = provider.statsForDeck(deck.id);
    final accent = Color(deck.colorValue);
    final cards = provider.cardsForDeck(deck.id).where((c) {
      if (_search.isEmpty) return true;
      final q = _search.toLowerCase();
      return c.front.toLowerCase().contains(q) ||
          c.back.toLowerCase().contains(q) ||
          c.tags.any((t) => t.toLowerCase().contains(q));
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(deck.emoji),
            const SizedBox(width: 8),
            Flexible(
              child: Text(deck.name, overflow: TextOverflow.ellipsis),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Novo card',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => CardEditorScreen(initialDeckId: deck.id),
                ),
              );
            },
            icon: const Icon(Icons.add_rounded),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        _MiniStat(label: 'Total', value: '${stats.total}', color: accent),
                        _MiniStat(
                          label: 'Revisar',
                          value: '${stats.due}',
                          color: AppTheme.accentAmber,
                        ),
                        _MiniStat(
                          label: 'Dominados',
                          value: '${stats.mastered}',
                          color: AppTheme.secondary,
                        ),
                        const SizedBox(width: 8),
                        FilledButton.icon(
                          onPressed: stats.total > 0
                              ? () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => StudyScreen(
                                        deckId: deck.id,
                                        title: deck.name,
                                      ),
                                    ),
                                  );
                                }
                              : null,
                          style: FilledButton.styleFrom(backgroundColor: accent),
                          icon: const Icon(Icons.play_arrow_rounded, size: 18),
                          label: Text(stats.due > 0 ? 'Estudar' : 'Praticar'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (v) => setState(() => _search = v.trim()),
                  decoration: const InputDecoration(
                    hintText: 'Filtrar cards neste baralho...',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: cards.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('🗂️', style: TextStyle(fontSize: 40)),
                        const SizedBox(height: 8),
                        const Text('Nenhum card por aqui ainda'),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    CardEditorScreen(initialDeckId: deck.id),
                              ),
                            );
                          },
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Criar primeiro card'),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 88),
                    itemCount: cards.length,
                    itemBuilder: (context, idx) {
                      final card = cards[idx];
                      final frontPreview = card.type == CardType.cloze
                          ? ClozeParser.toQuestionText(card.front)
                          : card.front;
                      final statusInfo = _statusBadge(card.status);

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(20),
                            onTap: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => CardEditorScreen(
                                    initialDeckId: deck.id,
                                    existingCard: card,
                                  ),
                                ),
                              );
                            },
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: statusInfo.$2.withValues(alpha: 0.12),
                                          borderRadius: BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          statusInfo.$1,
                                          style: TextStyle(
                                            color: statusInfo.$2,
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 6),
                                      if (card.type == CardType.cloze)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 3,
                                          ),
                                          decoration: BoxDecoration(
                                            color: AppTheme.primary.withValues(alpha: 0.1),
                                            borderRadius: BorderRadius.circular(8),
                                          ),
                                          child: const Text(
                                            'Lacuna',
                                            style: TextStyle(
                                              color: AppTheme.primary,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      if (card.imagePath != null) ...[
                                        const SizedBox(width: 6),
                                        const Icon(Icons.image_outlined, size: 15),
                                      ],
                                      if (card.audioPath != null) ...[
                                        const SizedBox(width: 6),
                                        const Icon(Icons.audiotrack_outlined, size: 15),
                                      ],
                                      const Spacer(),
                                      Text(
                                        card.isDue()
                                            ? 'Revisar agora'
                                            : 'Em ${Sm2Scheduler.formatInterval(card.intervalDays)}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          color: card.isDue()
                                              ? AppTheme.accentAmber
                                              : Theme.of(context)
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      IconButton(
                                        visualDensity: VisualDensity.compact,
                                        icon: const Icon(
                                          Icons.delete_outline_rounded,
                                          size: 18,
                                        ),
                                        onPressed: () => context
                                            .read<AppProvider>()
                                            .deleteCard(card.id),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    frontPreview,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  if (card.back.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      card.back,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: Theme.of(context)
                                            .colorScheme
                                            .onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () {
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => CardEditorScreen(initialDeckId: deck.id),
            ),
          );
        },
        child: const Icon(Icons.add_rounded),
      ),
    );
  }

  (String, Color) _statusBadge(CardStatus status) {
    return switch (status) {
      CardStatus.newCard => ('Novo', AppTheme.accentSky),
      CardStatus.learning => ('Aprendendo', AppTheme.accentAmber),
      CardStatus.review => ('Revisão', AppTheme.primary),
      CardStatus.mastered => ('Dominado', AppTheme.secondary),
    };
  }
}

class _MiniStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MiniStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 19,
              fontWeight: FontWeight.w800,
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
    );
  }
}
