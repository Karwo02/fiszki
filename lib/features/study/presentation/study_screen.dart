import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../data/flashcard_provider.dart';
import '../../../models/flashcard.dart';
import '../../../models/study_session_result.dart';
import 'study_summary_screen.dart';

/// Interaktywny ekran sesji nauki z odwracaniem fiszki i ocenianiem odpowiedzi.
class StudyScreen extends StatefulWidget {
  const StudyScreen({
    super.key,
    required this.setId,
  });

  final String setId;

  @override
  State<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends State<StudyScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flipController;
  late final Animation<double> _flipAnimation;

  int _currentIndex = 0;
  bool _showAnswer = false;
  bool _isTransitioning = false; // Ochrona przed podwójnym kliknięciem

  int _masteredCount = 0;
  int _repeatedCount = 0;
  final Map<String, bool> _cardResults = <String, bool>{};

  @override
  void initState() {
    super.initState();
    _flipController = AnimationController(
      vsync: this,
      duration: AppConstants.animationMedium,
    );
    _flipAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _flipController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _flipController.dispose();
    super.dispose();
  }

  void _flipCard() {
    if (_isTransitioning) return;
    if (_flipController.isAnimating) return;

    if (_showAnswer) {
      _flipController.reverse().then((_) {
        if (mounted) setState(() => _showAnswer = false);
      });
    } else {
      _flipController.forward().then((_) {
        if (mounted) setState(() => _showAnswer = true);
      });
    }
  }

  void _rateAnswer(List<Flashcard> cards, bool understood) {
    if (_isTransitioning) return;
    _isTransitioning = true;

    final currentCard = cards[_currentIndex];
    _cardResults[currentCard.id] = understood;

    if (understood) {
      _masteredCount++;
    } else {
      _repeatedCount++;
    }

    // Sprawdź, czy to była ostatnia fiszka
    if (_currentIndex + 1 >= cards.length) {
      _finishSession();
      return;
    }

    // Przejście do następnej fiszki: reset karty
    _flipController.reverse().then((_) {
      if (mounted) {
        setState(() {
          _currentIndex++;
          _showAnswer = false;
          _isTransitioning = false;
        });
      }
    });
  }

  void _finishSession() {
    final store = FlashcardProvider.of(context);
    final set = store.getSetById(widget.setId);
    final setName = set?.name ?? 'Zestaw';

    final result = StudySessionResult(
      setId: widget.setId,
      setName: setName,
      totalReviewed: _masteredCount + _repeatedCount,
      masteredCount: _masteredCount,
      repeatedCount: _repeatedCount,
      completedAt: DateTime.now(),
    );

    // Zapisz wynik w pamięci aplikacji
    store.recordSessionResult(result, _cardResults);

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => StudySummaryScreen(result: result),
      ),
    );
  }

  void _confirmExit() {
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Zakończyć naukę?'),
        content: const Text(
          'Czy na pewno chcesz przerwać bieżącą sesję nauki?\n\n'
          'Wyniki tej sesji nie zostaną zapisane w statystykach.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Kontynuuj naukę'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Zakończ sesję'),
          ),
        ],
      ),
    ).then((confirmed) {
      if (confirmed == true && mounted) {
        Navigator.of(context).pop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final store = FlashcardProvider.of(context);
    final set = store.getSetById(widget.setId);

    if (set == null || set.cards.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Tryb nauki')),
        body: const Center(
          child: Text('Ten zestaw nie zawiera żadnych fiszek.'),
        ),
      );
    }

    final totalCards = set.cards.length;
    final currentCard = set.cards[_currentIndex];
    final progress = (_currentIndex + 1) / totalCards;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmExit();
      },
      child: Scaffold(
        backgroundColor: colorScheme.surface,
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.close_rounded),
            tooltip: 'Zakończ sesję',
            onPressed: _confirmExit,
          ),
          title: Text(
            set.name,
            style: textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: Center(
                child: Text(
                  '${_currentIndex + 1} / $totalCards',
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: colorScheme.primary,
                  ),
                ),
              ),
            ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(4),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: colorScheme.surfaceContainerHighest,
              valueColor: AlwaysStoppedAnimation<Color>(set.color),
              minHeight: 4,
            ),
          ),
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(AppConstants.paddingLarge),
            child: Column(
              children: [
                const SizedBox(height: 12),

                // Wskaźnik postępu tekstowy
                Text(
                  'Fiszka ${_currentIndex + 1} z $totalCards',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),

                // ── Interaktywna karta z animacją 3D ──────────────────────
                Expanded(
                  child: Center(
                    child: GestureDetector(
                      onTap: _flipCard,
                      child: AnimatedBuilder(
                        animation: _flipAnimation,
                        builder: (context, child) {
                          final angle = _flipAnimation.value * math.pi;
                          final isFront = angle < (math.pi / 2);

                          return Transform(
                            transform: Matrix4.identity()
                              ..setEntry(3, 2, 0.001)
                              ..rotateY(angle),
                            alignment: Alignment.center,
                            child: isFront
                                ? _buildCardFace(
                                    context: context,
                                    label: 'PYTANIE',
                                    labelColor: colorScheme.primary,
                                    content: currentCard.question,
                                    hint: 'Dotknij karty, aby zobaczyć odpowiedź',
                                    icon: Icons.touch_app_rounded,
                                    accentColor: set.color,
                                  )
                                : Transform(
                                    transform: Matrix4.identity()..rotateY(math.pi),
                                    alignment: Alignment.center,
                                    child: _buildCardFace(
                                      context: context,
                                      label: 'ODPOWIEDŹ',
                                      labelColor: colorScheme.secondary,
                                      content: currentCard.answer,
                                      hint: 'Oceń swoją znajomość poniżej',
                                      icon: Icons.rate_review_rounded,
                                      accentColor: colorScheme.secondary,
                                    ),
                                  ),
                          );
                        },
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // ── Przyciski sterowania / oceny ──────────────────────────
                if (!_showAnswer) ...[
                  SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton.icon(
                      onPressed: _flipCard,
                      icon: const Icon(Icons.flip_rounded),
                      label: const Text(
                        'Pokaż odpowiedź',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                ] else ...[
                  Row(
                    children: [
                      // Przycisk: Powtórz
                      Expanded(
                        child: SizedBox(
                          height: 54,
                          child: OutlinedButton.icon(
                            onPressed: _isTransitioning
                                ? null
                                : () => _rateAnswer(set.cards, false),
                            icon: const Icon(Icons.replay_rounded, color: Colors.orange),
                            label: const Text(
                              'Powtórz',
                              style: TextStyle(
                                color: Colors.orange,
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Colors.orange, width: 1.5),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),

                      // Przycisk: Umiem
                      Expanded(
                        child: SizedBox(
                          height: 54,
                          child: FilledButton.icon(
                            onPressed: _isTransitioning
                                ? null
                                : () => _rateAnswer(set.cards, true),
                            icon: const Icon(Icons.check_rounded),
                            label: const Text(
                              'Umiem',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: Colors.green,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 12),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCardFace({
    required BuildContext context,
    required String label,
    required Color labelColor,
    required String content,
    required String hint,
    required IconData icon,
    required Color accentColor,
  }) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Container(
      width: double.infinity,
      constraints: const BoxConstraints(minHeight: 280),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: accentColor.withValues(alpha: 0.25),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: accentColor.withValues(alpha: 0.1),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          // Etykieta góry karty
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: labelColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color: labelColor,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
            ],
          ),

          // Treść pytania lub odpowiedzi
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 20),
            child: Text(
              content,
              style: textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w700,
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
          ),

          // Wskazówka na dole karty
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 16, color: colorScheme.onSurfaceVariant),
              const SizedBox(width: 6),
              Text(
                hint,
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

