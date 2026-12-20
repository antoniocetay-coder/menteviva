import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/deck.dart';
import '../providers/app_provider.dart';
import '../theme/app_theme.dart';
import 'deck_detail_screen.dart';
import 'study_screen.dart';
import 'taxonomy_screen.dart';

class DecksScreen extends StatefulWidget {
  const DecksScreen({super.key});

  @override
  State<DecksScreen> createState() => _DecksScreenState();
}

class _DecksScreenState extends State<DecksScreen> {
  String _search = '';
  String? _selectedTag;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final theme = Theme.of(context);
    final global = provider.globalStats();
    final reviewedToday = provider.reviewedToday;
    final dailyGoal = provider.dailyGoal;
    final streak = provider.currentStreak;
    final goalProgress = (reviewedToday / dailyGoal).clamp(0.0, 1.0);

    final filteredDecks = provider.decks.where((deck) {
      final matchesSearch = _search.isEmpty ||
          deck.name.toLowerCase().contains(_search.toLowerCase()) ||
          deck.description.toLowerCase().contains(_search.toLowerCase());
      final matchesTag = _selectedTag == null ||
          deck.tags.contains(_selectedTag) ||
          provider.cardsForDeck(deck.id).any((c) => c.tags.contains(_selectedTag));
      return matchesSearch && matchesTag;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppTheme.primary, AppTheme.accentSky],
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.medical_services_rounded, color: Colors.white, size: 19),
            ),
            const SizedBox(width: 10),
            const Text('ARC-e USMLE'),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Taxonomia USMLE (2.420 conceitos)',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const TaxonomyScreen(),
                ),
              );
            },
            icon: const Icon(Icons.account_tree_outlined),
          ),
          IconButton(
            tooltip: 'Novo sistema / baralho',
            onPressed: () => _showDeckDialog(context),
            icon: const Icon(Icons.create_new_folder_outlined),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
        children: [
          // Hero card: Daily progress + Streak
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF1E293B), Color(0xFF4338CA)],
              ),
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF312E81).withValues(alpha: 0.24),
                  blurRadius: 22,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.18),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text('🔥', style: TextStyle(fontSize: 14)),
                          const SizedBox(width: 5),
                          Text(
                            streak == 1 ? '1 dia seguido' : '$streak dias seguidos',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '$reviewedToday/$dailyGoal hoje',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontWeight: FontWeight.w600,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  global.due > 0
                      ? '${global.due} ${global.due == 1 ? 'card para revisar' : 'cards para revisar'}'
                      : 'Tudo revisado por hoje!',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                  ),
                ),
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: goalProgress,
                    minHeight: 8,
                    backgroundColor: Colors.white.withValues(alpha: 0.22),
                    valueColor: const AlwaysStoppedAnimation(Color(0xFF34D399)),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: global.due > 0
                        ? () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const StudyScreen(
                                  deckId: null,
                                  title: 'Revisão Geral',
                                ),
                              ),
                            );
                          }
                        : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppTheme.primaryDark,
                      disabledBackgroundColor: Colors.white.withValues(alpha: 0.25),
                      disabledForegroundColor: Colors.white70,
                    ),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(
                      global.due > 0 ? 'Estudar agora' : 'Meta concluída 🎉',
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          // Search bar
          TextField(
            onChanged: (v) => setState(() => _search = v.trim()),
            decoration: const InputDecoration(
              hintText: 'Buscar baralhos...',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),

          // Tags filter
          if (provider.allTags.isNotEmpty) ...[
            const SizedBox(height: 12),
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: const Text('Todos'),
                      selected: _selectedTag == null,
                      onSelected: (_) => setState(() => _selectedTag = null),
                      labelStyle: TextStyle(
                        color: _selectedTag == null ? Colors.white : null,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  ...provider.allTags.take(12).map((tag) {
                    final selected = _selectedTag == tag;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text('#$tag'),
                        selected: selected,
                        onSelected: (_) => setState(
                          () => _selectedTag = selected ? null : tag,
                        ),
                        labelStyle: TextStyle(
                          color: selected ? Colors.white : null,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],

          const SizedBox(height: 18),

          Row(
            children: [
              Text(
                'Seus baralhos',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  '${filteredDecks.length}',
                  style: TextStyle(
                    color: theme.colorScheme.primary,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: () => _showDeckDialog(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Criar'),
              ),
            ],
          ),

          const SizedBox(height: 8),

          if (filteredDecks.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: Column(
                  children: [
                    const Text('📚', style: TextStyle(fontSize: 36)),
                    const SizedBox(height: 8),
                    Text(
                      'Nenhum baralho encontrado',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Crie um novo baralho ou limpe os filtros.',
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            )
          else
            ...filteredDecks.map((deck) {
              final stats = provider.statsForDeck(deck.id);
              final accent = Color(deck.colorValue);
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: _DeckCard(
                  deck: deck,
                  stats: stats,
                  accent: accent,
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => DeckDetailScreen(deckId: deck.id),
                      ),
                    );
                  },
                  onStudy: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => StudyScreen(
                          deckId: deck.id,
                          title: deck.name,
                        ),
                      ),
                    );
                  },
                  onEdit: () => _showDeckDialog(context, existing: deck),
                  onDelete: () => _confirmDeleteDeck(context, deck),
                ),
              );
            }),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteDeck(BuildContext context, Deck deck) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Excluir baralho?'),
        content: Text(
          'O baralho "${deck.name}" e todos os seus cards serão removidos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppTheme.accentCoral),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await context.read<AppProvider>().deleteDeck(deck.id);
    }
  }

  Future<void> _showDeckDialog(BuildContext context, {Deck? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final tagsCtrl = TextEditingController(text: existing?.tags.join(', ') ?? '');
    var selectedColor = existing?.colorValue ?? AppTheme.deckPalette.first.toARGB32();
    var selectedEmoji = existing?.emoji ?? '🧠';

    const emojis = ['🧠', '🌎', '💻', '🚀', '📚', '🎨', '⚡', '🧪', '🎯', '🎵'];

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            4,
            20,
            MediaQuery.of(ctx).viewInsets.bottom + 24,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  existing == null ? 'Novo baralho' : 'Editar baralho',
                  style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Nome do baralho',
                    hintText: 'Ex: Japonês N5, Direito Constitucional...',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: descCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Descrição (opcional)',
                    hintText: 'O que você vai aprender aqui?',
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: tagsCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Tags (separadas por vírgula)',
                    hintText: 'Ex: idiomas, prova, dia-a-dia',
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Ícone', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: emojis.map((e) {
                    final active = e == selectedEmoji;
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () => setModalState(() => selectedEmoji = e),
                      child: Container(
                        width: 42,
                        height: 42,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: active
                              ? Color(selectedColor).withValues(alpha: 0.2)
                              : Theme.of(ctx).colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(12),
                          border: active
                              ? Border.all(color: Color(selectedColor), width: 2)
                              : null,
                        ),
                        child: Text(e, style: const TextStyle(fontSize: 20)),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),
                const Text('Cor', style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  children: AppTheme.deckPalette.map((color) {
                    final val = color.toARGB32();
                    final active = val == selectedColor;
                    return InkWell(
                      borderRadius: BorderRadius.circular(20),
                      onTap: () => setModalState(() => selectedColor = val),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: active
                              ? Border.all(color: Colors.white, width: 3)
                              : null,
                          boxShadow: active
                              ? [BoxShadow(color: color.withValues(alpha: 0.5), blurRadius: 8)]
                              : null,
                        ),
                        child: active
                            ? const Icon(Icons.check, color: Colors.white, size: 18)
                            : null,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () async {
                      if (nameCtrl.text.trim().isEmpty) return;
                      final tags = tagsCtrl.text
                          .split(',')
                          .map((t) => t.trim().toLowerCase())
                          .where((t) => t.isNotEmpty)
                          .toList();
                      await context.read<AppProvider>().saveDeck(
                            existingId: existing?.id,
                            name: nameCtrl.text,
                            description: descCtrl.text,
                            emoji: selectedEmoji,
                            colorValue: selectedColor,
                            tags: tags,
                          );
                      if (ctx.mounted) Navigator.pop(ctx);
                    },
                    child: Text(existing == null ? 'Criar baralho' : 'Salvar'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DeckCard extends StatelessWidget {
  final Deck deck;
  final DeckStats stats;
  final Color accent;
  final VoidCallback onTap;
  final VoidCallback onStudy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _DeckCard({
    required this.deck,
    required this.stats,
    required this.accent,
    required this.onTap,
    required this.onStudy,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(deck.emoji, style: const TextStyle(fontSize: 24)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          deck.name,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        if (deck.description.isNotEmpty)
                          Text(
                            deck.description,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'edit') onEdit();
                      if (v == 'delete') onDelete();
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'edit', child: Text('Editar')),
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(
                          'Excluir',
                          style: TextStyle(color: AppTheme.accentCoral),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  _CountPill(label: 'Revisar', count: stats.due, color: accent),
                  const SizedBox(width: 8),
                  _CountPill(
                    label: 'Novos',
                    count: stats.newCards,
                    color: AppTheme.accentSky,
                  ),
                  const SizedBox(width: 8),
                  _CountPill(
                    label: 'Dominados',
                    count: stats.mastered,
                    color: AppTheme.secondary,
                  ),
                  const Spacer(),
                  if (stats.due > 0)
                    FilledButton.tonal(
                      onPressed: onStudy,
                      style: FilledButton.styleFrom(
                        backgroundColor: accent.withValues(alpha: 0.14),
                        foregroundColor: accent,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        minimumSize: Size.zero,
                      ),
                      child: const Text(
                        'Estudar',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                ],
              ),
              if (stats.total > 0) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: stats.masteryRatio,
                    minHeight: 5,
                    backgroundColor: accent.withValues(alpha: 0.1),
                    valueColor: AlwaysStoppedAnimation(accent),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  final String label;
  final int count;
  final Color color;

  const _CountPill({
    required this.label,
    required this.count,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$count $label',
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
