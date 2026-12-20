import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:provider/provider.dart';

import '../models/flashcard.dart';
import '../providers/app_provider.dart';
import '../services/bkt_engine.dart';
import '../services/cloze_parser.dart';
import '../services/fsrs_scheduler.dart';
import '../theme/app_theme.dart';
import '../widgets/cloze_text.dart';

/// Session item tracking same-session repeat count (mirrors ARCE_USMLE).
class _SessionItem {
  Flashcard card;
  int sameSessionRepeats = 0;

  _SessionItem(this.card);
}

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
  static const int _maxHardRepeats = 1; // ARCE_USMLE rule

  final AudioPlayer _audioPlayer = AudioPlayer();
  final FlutterTts _tts = FlutterTts();

  late List<_SessionItem> _queue;
  int _totalInitial = 0;
  int _reviewedCount = 0;
  int _againCount = 0;
  int _consecutiveAgain = 0;
  int _certainCorrect = 0;
  int _certainWrong = 0; // Illusion of competence tracker
  bool _showAnswer = false;
  bool _occluded = true;
  bool _isPlayingAudio = false;
  bool _loaded = false;
  String _ttsLang = 'en-US';
  StudyConfidence _confidence = StudyConfidence.unsure;

  @override
  void initState() {
    super.initState();
    _initAudioAndTts();
  }

  Future<void> _initAudioAndTts() async {
    try {
      await _tts.setLanguage(_ttsLang);
      await _tts.setSpeechRate(0.48);
    } catch (_) {}
    _audioPlayer.onPlayerStateChanged.listen((state) {
      if (mounted) {
        setState(() => _isPlayingAudio = state == PlayerState.playing);
      }
    });
  }

  String _sanitizeForTts(String raw) {
    return raw
        .replaceAll(RegExp(r'\{\{c\d+::([^}:]+)(?:::[^}]+)?\}\}'), r'$1')
        .replaceAll(RegExp(r'[→←•±×÷\[\]{}]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }

  Future<void> _toggleTtsLang() async {
    final next = _ttsLang == 'en-US' ? 'pt-BR' : 'en-US';
    setState(() => _ttsLang = next);
    try {
      await _tts.setLanguage(next);
    } catch (_) {}
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    _tts.stop();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) {
      final provider = context.read<AppProvider>();
      final source = widget.deckId == null
          ? provider.allDueCards()
          : (provider.dueCardsForDeck(widget.deckId!).isNotEmpty
              ? provider.dueCardsForDeck(widget.deckId!)
              : provider.cardsForDeck(widget.deckId!));
      _queue = source.map((c) => _SessionItem(c)).toList();
      _totalInitial = _queue.length;
      _loaded = true;
    }
  }

  Future<void> _toggleAudio(String path) async {
    try {
      if (_isPlayingAudio) {
        await _audioPlayer.stop();
      } else {
        await _audioPlayer.play(DeviceFileSource(path));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Não foi possível reproduzir o áudio.')),
        );
      }
    }
  }

  Future<void> _speakCard(Flashcard card) async {
    try {
      await _tts.stop();
      final raw = _showAnswer
          ? (card.type == CardType.cloze
              ? '${ClozeParser.toAnswerText(card.front)}. ${card.back}'
              : card.back)
          : (card.type == CardType.cloze
              ? ClozeParser.toQuestionText(card.front)
              : card.front);
      final cleaned = _sanitizeForTts(raw);
      if (cleaned.isNotEmpty) {
        await _tts.speak(cleaned);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('TTS indisponível neste aparelho.')),
        );
      }
    }
  }

  Future<void> _rate(FsrsGrade grade) async {
    if (_queue.isEmpty) return;
    await _audioPlayer.stop();
    await _tts.stop();
    if (!mounted) return;

    final provider = context.read<AppProvider>();
    final maxAgain = provider.maxAgainRepeats;
    final usedConfidence = _confidence;
    final item = _queue.removeAt(0);
    final updated = await provider.reviewCardFsrs(
      item.card,
      grade,
      confidence: usedConfidence,
    );

    if (!mounted) return;
    var showBreakNudge = false;

    setState(() {
      _reviewedCount++;
      item.card = updated;

      final isSuccess = grade == FsrsGrade.good || grade == FsrsGrade.easy;
      if (usedConfidence == StudyConfidence.certain) {
        if (isSuccess) {
          _certainCorrect++;
        } else {
          _certainWrong++;
        }
      }

      if (grade == FsrsGrade.again) {
        _againCount++;
        _consecutiveAgain++;
        if (_consecutiveAgain >= 3) {
          showBreakNudge = true;
          _consecutiveAgain = 0;
        }
        if (item.sameSessionRepeats < maxAgain) {
          item.sameSessionRepeats++;
          final insertAt = _queue.length >= 2 ? 2 : _queue.length;
          _queue.insert(insertAt, item);
        }
      } else {
        _consecutiveAgain = 0;
        if (grade == FsrsGrade.hard && item.sameSessionRepeats < _maxHardRepeats) {
          item.sameSessionRepeats++;
          _queue.add(item);
        }
      }

      _showAnswer = false;
      _occluded = true;
      _confidence = StudyConfidence.unsure;
    });

    if (showBreakNudge && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            '3 erros seguidos — que tal uma pausa de 2 min para consolidar a memória?',
          ),
        ),
      );
    }
  }

  Future<void> _confirmEndSession() async {
    if (_queue.isEmpty) {
      Navigator.of(context).pop();
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Encerrar sessão?'),
        content: const Text(
          'Os cards pendentes não serão marcados como errados e continuarão na fila.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Continuar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Encerrar'),
          ),
        ],
      ),
    );
    if (ok == true && mounted) {
      Navigator.of(context).pop();
    }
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
                      : 'Você revisou $_reviewedCount cards com $accuracy% de acerto (FSRS + BKT atualizados).',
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
                if (_certainCorrect + _certainWrong > 0) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: (_certainWrong > 0
                              ? AppTheme.accentAmber
                              : AppTheme.primary)
                          .withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Text(
                      _certainWrong > 0
                          ? 'Calibração: $_certainCorrect acerto(s) e $_certainWrong erro(s) com "Certeza" (alerta de ilusão de competência!).'
                          : 'Calibração ótima: $_certainCorrect/ $_certainCorrect acertos com "Certeza"!',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _certainWrong > 0
                            ? AppTheme.accentAmber
                            : AppTheme.primary,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Voltar aos sistemas'),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final currentItem = _queue.first;
    final card = currentItem.card;
    final deck = provider.deckById(card.deckId);
    final preview = provider.previewCard(card);
    final telemetry = preview.telemetry;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmEndSession();
      },
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: 'Encerrar sessão',
            onPressed: _confirmEndSession,
            icon: const Icon(Icons.close_rounded),
          ),
          title: Text(widget.title),
          actions: [
            TextButton(
              onPressed: _toggleTtsLang,
              child: Text(
                _ttsLang == 'en-US' ? 'EN' : 'PT',
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
            IconButton(
              tooltip: 'Ouvir card (TTS)',
              onPressed: () => _speakCard(card),
              icon: const Icon(Icons.volume_up_outlined),
            ),
            TextButton(
              onPressed: _confirmEndSession,
              child: const Text('Encerrar'),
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
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            child: Column(
              children: [
                // Optional FSRS telemetry bar (hidden by default in Zen Mode)
                Row(
                  children: [
                    if (provider.showTelemetry) ...[
                      _TelemetryPill(
                        label: 'R',
                        value: '${(telemetry.retrievability * 100).round()}%',
                        color: AppTheme.secondary,
                      ),
                      const SizedBox(width: 6),
                      _TelemetryPill(
                        label: 'S',
                        value: '${telemetry.stability.toStringAsFixed(1)}d',
                        color: AppTheme.primary,
                      ),
                      const SizedBox(width: 6),
                      _TelemetryPill(
                        label: 'D',
                        value: '${telemetry.difficulty.toStringAsFixed(1)}/10',
                        color: AppTheme.accentAmber,
                      ),
                    ] else
                      Text(
                        'Modo Zen',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    const Spacer(),
                    Text(
                      '${_queue.length} na fila',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: GestureDetector(
                    onTap: () {
                      if (!_showAnswer) {
                        setState(() {
                          _showAnswer = true;
                          _occluded = false;
                        });
                      }
                    },
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 240),
                      child: _StudyCardFace(
                        key: ValueKey('${card.id}_${_showAnswer}_${_occluded}_$_isPlayingAudio'),
                        card: card,
                        deckName: deck?.name,
                        deckEmoji: deck?.emoji,
                        showAnswer: _showAnswer,
                        occluded: _occluded,
                        isPlayingAudio: _isPlayingAudio,
                        onToggleAudio: card.audioPath != null
                            ? () => _toggleAudio(card.audioPath!)
                            : null,
                        onToggleOcclusion: () =>
                            setState(() => _occluded = !_occluded),
                        repeatBadge: currentItem.sameSessionRepeats > 0
                            ? 'Revisão ${currentItem.sameSessionRepeats}x na sessão'
                            : null,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                if (!_showAnswer) ...[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: StudyConfidence.values.map((c) {
                      final selected = _confidence == c;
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
                              color: selected ? Colors.white : null,
                            ),
                          ),
                          selected: selected,
                          onSelected: (_) => setState(() => _confidence = c),
                        ),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: FilledButton.icon(
                      onPressed: () => setState(() {
                        _showAnswer = true;
                        _occluded = false;
                      }),
                      icon: const Icon(Icons.visibility_rounded),
                      label: const Text('Mostrar resposta'),
                    ),
                  ),
                ] else
                  Column(
                    children: [
                      Text(
                        'FSRS — Confiança: ${_confidence.label}',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          _FsrsButton(
                            label: 'Again',
                            sublabel: preview.ratings[FsrsGrade.again]!.intervalDisplay,
                            color: AppTheme.accentCoral,
                            onTap: () => _rate(FsrsGrade.again),
                          ),
                          const SizedBox(width: 8),
                          _FsrsButton(
                            label: 'Hard',
                            sublabel: preview.ratings[FsrsGrade.hard]!.intervalDisplay,
                            color: AppTheme.accentAmber,
                            onTap: () => _rate(FsrsGrade.hard),
                          ),
                          const SizedBox(width: 8),
                          _FsrsButton(
                            label: 'Good',
                            sublabel: preview.ratings[FsrsGrade.good]!.intervalDisplay,
                            color: AppTheme.primary,
                            onTap: () => _rate(FsrsGrade.good),
                          ),
                          const SizedBox(width: 8),
                          _FsrsButton(
                            label: 'Easy',
                            sublabel: preview.ratings[FsrsGrade.easy]!.intervalDisplay,
                            color: AppTheme.secondary,
                            onTap: () => _rate(FsrsGrade.easy),
                          ),
                        ],
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TelemetryPill extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _TelemetryPill({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label: $value',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: color,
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
  final bool occluded;
  final bool isPlayingAudio;
  final VoidCallback? onToggleAudio;
  final VoidCallback onToggleOcclusion;
  final String? repeatBadge;

  const _StudyCardFace({
    super.key,
    required this.card,
    this.deckName,
    this.deckEmoji,
    required this.showAnswer,
    required this.occluded,
    required this.isPlayingAudio,
    this.onToggleAudio,
    required this.onToggleOcclusion,
    this.repeatBadge,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasImage =
        card.imagePath != null && !kIsWeb && File(card.imagePath!).existsSync();

    return Card(
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(22),
        child: SingleChildScrollView(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 6,
                runSpacing: 6,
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
                  if (repeatBadge != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.accentAmber.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        repeatBadge!,
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.accentAmber,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 22),

              // Inline audio player
              if (card.audioPath != null && onToggleAudio != null) ...[
                FilledButton.tonalIcon(
                  onPressed: onToggleAudio,
                  icon: Icon(
                    isPlayingAudio ? Icons.stop_rounded : Icons.play_arrow_rounded,
                  ),
                  label: Text(
                    isPlayingAudio ? 'Parar áudio clínico' : 'Ouvir áudio anexado',
                  ),
                ),
                const SizedBox(height: 14),
              ],

              // Pinch-to-zoom image + simple Image Occlusion toggle
              if (hasImage) ...[
                Stack(
                  alignment: Alignment.bottomCenter,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(14),
                      child: InteractiveViewer(
                        maxScale: 4.0,
                        child: Image.file(
                          File(card.imagePath!),
                          height: 185,
                          fit: BoxFit.contain,
                        ),
                      ),
                    ),
                    if (occluded && !showAnswer)
                      GestureDetector(
                        onTap: onToggleOcclusion,
                        child: Container(
                          width: double.infinity,
                          height: 46,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.78),
                            borderRadius: const BorderRadius.vertical(
                              bottom: Radius.circular(14),
                            ),
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            'Legenda oculta (Image Occlusion) — toque p/ revelar',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
              ],

              if (card.type == CardType.cloze)
                ClozeText(
                  text: card.front,
                  reveal: showAnswer,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                    height: 1.45,
                  ),
                )
              else
                Text(
                  card.front,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    height: 1.42,
                  ),
                ),
              if (showAnswer && card.back.trim().isNotEmpty) ...[
                const SizedBox(height: 22),
                Divider(color: theme.dividerColor.withValues(alpha: 0.5)),
                const SizedBox(height: 18),
                const Text(
                  'PEARL / EXPLICAÇÃO',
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
                const SizedBox(height: 28),
                Text(
                  'Toque no card para revelar • Use o ícone de áudio p/ TTS',
                  textAlign: TextAlign.center,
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

class _FsrsButton extends StatelessWidget {
  final String label;
  final String sublabel;
  final Color color;
  final VoidCallback onTap;

  const _FsrsButton({
    required this.label,
    required this.sublabel,
    required this.color,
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
            padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 4),
            child: Column(
              children: [
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sublabel,
                  style: TextStyle(
                    color: color.withValues(alpha: 0.88),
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
