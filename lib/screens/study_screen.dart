import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/flashcard.dart';
import '../providers/app_provider.dart';
import '../services/sm2_scheduler.dart';
import '../theme/app_theme.dart';
import '../widgets/cloze_text.dart';

class StudyScreen extends StatefulWidget {
  final String? deckId;
  final String title;

  const StudyScreen({
    super.key,
    required this.deckId,
    required this.title,
  });

  @override
  State<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends State<StudyScreen> {
  late List<Flashcard> _queue;
  int _totalInitial = 0;
  int _reviewedCount = 0;
  int _againCount = 0;
  bool _showAnswer = false;
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      final provider = context.read<AppProvider>();
      if (widget.deckId == null) {
        _queue = provider.allDueCards();
      } else {
        final due = provider.dueCardsForDeck(widget.deckId!);
        _queue = due.isNotEmpty ? due : provider.cardsForDeck(widget.deckId!);
      }
      _totalInitial = _queue.length;
      _loaded = true;
    }
  }

  Future<void> _rate(ReviewRating rating) async {
    if (_queue.isEmpty) return;
    final current = _queue.removeAt(0);
    final updated = await context.read<AppProvider>().reviewCard(current, rating);

    setState(() {
      _reviewedCount++;
      if (rating == ReviewRating.again) {
        _againCount++;
        // Re-queue card at the end of the session so the user practices it again
        final insertAt = _queue.length >= 2 ? 2 : _queue.length;
        _queue.insert(insertAt, updated);
      }
      _showAnswer = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<AppProvider>();
    final progress = _totalInitial == 0
        ? 1.0
        : ((_totalInitial - _queue.length).clamp(0, _totalInitial) / _totalInitial);

    if (_queue.isEmpty) {
      final accuracy = _reviewedCount == 0
          ? 100
          : (((_reviewedCount - _againCount) / _reviewedCount) * 100).round();
      return Scaffold(
        appBar: AppBar(title: Text(widget.title)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('🎉', style: TextStyle(fontSize: 64)),
                const SizedBox(height: 16),
                Text(
                  'Sessão concluída!',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _reviewedCount == 0
                      ? 'Nenhum card pendente por enquanto.'
                      : 'Você revisou $_reviewedCount cards com $accuracy% de acerto.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                  decoration: BoxDecoration(
                    color: AppTheme.secondary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('🔥', style: TextStyle(fontSize: 22)),
                      const SizedBox(width: 8),
                      Text(
                        'Sequência: ${provider.currentStreak} ${provider.currentStreak == 1 ? 'dia' : 'dias'}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.secondary,
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Voltar aos baralhos'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final card = _queue.first;
    final deck = provider.deckById(card.deckId);

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title),
        actions: [
          Center(
            child: Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Text(
                '${_queue.length} restante${_queue.length == 1 ? '' : 's'}',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 5,
                backgroundColor: theme.colorScheme.primary.withValues(alpha: 0.12),
              ),
            ),
          ),
        ),
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
          child: Column(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    if (!_showAnswer) {
                      setState(() => _showAnswer = true);
                    }
                  },
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 260),
                    transitionBuilder: (child, anim) {
                      return FadeTransition(
                        opacity: anim,
                        child: ScaleTransition(
                          scale: Tween(begin: 0.96, end: 1.0).animate(anim),
                          child: child,
                        ),
                      );
                    },
                    child: _StudyCardFace(
                      key: ValueKey('${card.id}_$_showAnswer'),
                      card: card,
                      deckName: deck?.name,
                      deckEmoji: deck?.emoji,
                      showAnswer: _showAnswer,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (!_showAnswer)
                SizedBox(
                  width: double.infinity,
                  height: 54,
                  child: FilledButton.icon(
                    onPressed: () => setState(() => _showAnswer = true),
                    icon: const Icon(Icons.visibility_rounded),
                    label: const Text('Mostrar resposta'),
                  ),
                )
              else
                Column(
                  children: [
                    Text(
                      'Como foi sua lembrança?',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _RatingButton(
                          rating: ReviewRating.again,
                          color: AppTheme.accentCoral,
                          intervalLabel:
                              Sm2Scheduler.review(card, ReviewRating.again)
                                  .previewLabel,
                          onTap: () => _rate(ReviewRating.again),
                        ),
                        const SizedBox(width: 8),
                        _RatingButton(
                          rating: ReviewRating.hard,
                          color: AppTheme.accentAmber,
                          intervalLabel:
                              Sm2Scheduler.review(card, ReviewRating.hard)
                                  .previewLabel,
                          onTap: () => _rate(ReviewRating.hard),
                        ),
                        const SizedBox(width: 8),
                        _RatingButton(
                          rating: ReviewRating.good,
                          color: AppTheme.primary,
                          intervalLabel:
                              Sm2Scheduler.review(card, ReviewRating.good)
                                  .previewLabel,
                          onTap: () => _rate(ReviewRating.good),
                        ),
                        const SizedBox(width: 8),
                        _RatingButton(
                          rating: ReviewRating.easy,
                          color: AppTheme.secondary,
                          intervalLabel:
                              Sm2Scheduler.review(card, ReviewRating.easy)
                                  .previewLabel,
                          onTap: () => _rate(ReviewRating.easy),
                        ),
                      ],
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StudyCardFace extends StatelessWidget {
  final Flashcard card;
  final String? deckName;
  final String? deckEmoji;
  final bool showAnswer;

  const _StudyCardFace({
    super.key,
    required this.card,
    this.deckName,
    this.deckEmoji,
    required this.showAnswer,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(24),
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (deckName != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${deckEmoji ?? '📚'} $deckName',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  if (card.type == CardType.cloze) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Text(
                        'Lacuna',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppTheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 36),
              if (card.imagePath != null && !kIsWeb && File(card.imagePath!).existsSync())
                Padding(
                  padding: const EdgeInsets.only(bottom: 18),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: Image.file(
                      File(card.imagePath!),
                      height: 170,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              if (card.audioPath != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: Chip(
                    avatar: const Icon(Icons.audiotrack_rounded, size: 16),
                    label: Text(
                      'Áudio anexado',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                ),
              if (card.type == CardType.cloze)
                ClozeText(
                  text: card.front,
                  reveal: showAnswer,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.45,
                  ),
                )
              else
                Text(
                  card.front,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.4,
                  ),
                ),
              if (showAnswer && card.back.trim().isNotEmpty) ...[
                const SizedBox(height: 24),
                Divider(color: theme.dividerColor.withValues(alpha: 0.5)),
                const SizedBox(height: 20),
                Text(
                  card.type == CardType.cloze ? 'NOTA / DICA' : 'RESPOSTA',
                  style: TextStyle(
                    fontSize: 11,
                    letterSpacing: 1.1,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.secondary,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  card.back,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyLarge?.copyWith(
                    height: 1.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
              if (!showAnswer) ...[
                const SizedBox(height: 36),
                Text(
                  'Toque no card para ver a resposta',
                  style: TextStyle(
                    fontSize: 12,
                    color: theme.colorScheme.onSurfaceVariant,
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

class _RatingButton extends StatelessWidget {
  final ReviewRating rating;
  final Color color;
  final String intervalLabel;
  final VoidCallback onTap;

  const _RatingButton({
    required this.rating,
    required this.color,
    required this.intervalLabel,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Column(
              children: [
                Text(
                  rating.label,
                  style: TextStyle(
                    color: color,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  intervalLabel,
                  style: TextStyle(
                    color: color.withValues(alpha: 0.85),
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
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
