import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/app_provider.dart';
import '../services/usmle_taxonomy_service.dart';
import '../theme/app_theme.dart';
import 'deck_detail_screen.dart';

class TaxonomyScreen extends StatefulWidget {
  const TaxonomyScreen({super.key});

  @override
  State<TaxonomyScreen> createState() => _TaxonomyScreenState();
}

class _TaxonomyScreenState extends State<TaxonomyScreen> {
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final theme = Theme.of(context);
    final systems = provider.taxonomy.systems;

    final totalConcepts =
        systems.fold<int>(0, (sum, s) => sum + s.totalConcepts);

    final filtered = systems.where((sys) {
      if (_search.isEmpty) return true;
      final q = _search.toLowerCase();
      if (sys.displayName.toLowerCase().contains(q)) return true;
      return sys.subgroups.entries.any(
        (e) =>
            e.key.toLowerCase().contains(q) ||
            e.value.any((t) => t.toLowerCase().contains(q)),
      );
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Taxonomia USMLE'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppTheme.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                const Text('🧬', style: TextStyle(fontSize: 28)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${systems.length} sistemas • $totalConcepts conceitos',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      Text(
                        'Importado do seu ARCE_USMLE com ${provider.taxonomy.prerequisites.length} mapas de pré-requisitos.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            onChanged: (v) => setState(() => _search = v.trim()),
            decoration: const InputDecoration(
              hintText: 'Buscar sistema ou conceito (ex: STEMI, MRSA)...',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 12),
          ...filtered.map((sys) {
            final accent = Color(sys.colorValue);
            final hasDeck = provider.deckById(sys.key) != null;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Card(
                child: ExpansionTile(
                  shape: const Border(),
                  leading: Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(sys.emoji, style: const TextStyle(fontSize: 20)),
                  ),
                  title: Text(
                    sys.displayName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    '${sys.subgroups.length} subgrupos • ${sys.totalConcepts} conceitos',
                    style: const TextStyle(fontSize: 12),
                  ),
                  trailing: TextButton(
                    onPressed: () async {
                      final deck = await provider.ensureDeckForSystem(sys);
                      if (context.mounted) {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => DeckDetailScreen(deckId: deck.id),
                          ),
                        );
                      }
                    },
                    child: Text(hasDeck ? 'Abrir' : '+ Baralho'),
                  ),
                  children: _buildSubgroups(context, sys, accent, provider),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  List<Widget> _buildSubgroups(
    BuildContext context,
    UsmleSystemInfo sys,
    Color accent,
    AppProvider provider,
  ) {
    final q = _search.toLowerCase();
    final widgets = <Widget>[];

    sys.subgroups.forEach((subKey, topics) {
      final matching = q.isEmpty
          ? topics
          : topics.where((t) => t.toLowerCase().contains(q)).toList();
      if (matching.isEmpty) return;

      widgets.add(
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                subKey.replaceAll('_', ' '),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: matching.take(24).map((concept) {
                  final prereqs = provider.taxonomy.prerequisitesFor(concept);
                  return ActionChip(
                    label: Text(
                      prereqs.isNotEmpty ? '$concept 🔗' : concept,
                      style: const TextStyle(fontSize: 11),
                    ),
                    onPressed: () => _showConceptSheet(context, concept, prereqs),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
      );
    });

    return widgets;
  }

  void _showConceptSheet(
    BuildContext context,
    String concept,
    List<String> prereqs,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              concept,
              style: Theme.of(ctx).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
            ),
            const SizedBox(height: 12),
            if (prereqs.isEmpty)
              const Text('Nenhum pré-requisito mapeado para este conceito.')
            else ...[
              const Text(
                'Pré-requisitos recomendados (ontology):',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: prereqs
                    .map(
                      (p) => Chip(
                        avatar: const Icon(Icons.account_tree_outlined, size: 15),
                        label: Text(p, style: const TextStyle(fontSize: 12)),
                      ),
                    )
                    .toList(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
