import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/constants/app_constants.dart';
import '../../../data/flashcard_provider.dart';
import '../../../models/flashcard.dart';
import '../../../models/study_session_result.dart';
import '../../../services/shake_detector.dart';
import 'study_summary_screen.dart';

/// Interaktywny ekran sesji nauki z odwracaniem fiszki, ocenianiem odpowiedzi
/// oraz obsługą tasowania pozostałych fiszek (przez potrząśnięcie lub ręcznie).
class StudyScreen extends StatefulWidget {
  const StudyScreen({
    super.key,
    required this.setId,
    this.sensorStreamFactory,
    this.initialShakeEnabled = true,
  });

  final String setId;

  /// Opcjonalna fabryka strumienia przyspieszenia (do testów bez fizycznego sensora).
  final Stream<AccelerationSample> Function()? sensorStreamFactory;

  /// Domyślny stan wykrywania potrząśnięcia przy starcie sesji.
  final bool initialShakeEnabled;

  @override
  State<StudyScreen> createState() => _StudyScreenState();
}

class _StudyScreenState extends State<StudyScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _flipController;
  late final Animation<double> _flipAnimation;
  late final ShakeDetector _shakeDetector;
  final math.Random _random = math.Random();

  bool _isSessionInitialized = false;
  List<Flashcard> _sessionCards = const [];
  bool _shakeEnabled = true;
  bool _sensorAvailable = true;
  bool _isFinishing = false;

  int _currentIndex = 0;
  bool _showAnswer = false;
  bool _isTransitioning = false; // Ochrona przed podwójnym kliknięciem

  int _masteredCount = 0;
  int _repeatedCount = 0;
  final Map<String, bool> _cardResults = <String, bool>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _shakeEnabled = widget.initialShakeEnabled;
    _flipController = AnimationController(
      vsync: this,
      duration: AppConstants.animationMedium,
    );
    _flipAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _flipController, curve: Curves.easeInOut),
    );

    _shakeDetector = ShakeDetector(
      enabled: _shakeEnabled,
      streamFactory: widget.sensorStreamFactory,
      onShake: _handleSensorShake,
      onSensorUnavailable: _handleSensorUnavailable,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_isSessionInitialized) {
      final store = FlashcardProvider.of(context);
      final set = store.getSetById(widget.setId);
      _sessionCards =
          set != null ? List<Flashcard>.from(set.cards) : <Flashcard>[];
      _isSessionInitialized = true;
      _startListeningIfNeeded();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.resumed:
        _startListeningIfNeeded();
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        _shakeDetector.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _shakeDetector.dispose();
    _flipController.dispose();
    super.dispose();
  }

  bool get _canShuffleRemaining => _sessionCards.length - (_currentIndex + 1) >= 2;

  void _startListeningIfNeeded() {
    if (!mounted ||
        _isFinishing ||
        !_shakeEnabled ||
        !_sensorAvailable ||
        _sessionCards.isEmpty) {
      return;
    }
    _shakeDetector.start();
  }

  void _handleSensorUnavailable() {
    if (!mounted) return;
    setState(() {
      _sensorAvailable = false;
    });
  }

  void _handleSensorShake() {
    if (!mounted || _isFinishing || !_shakeEnabled) return;
    _shuffleRemainingCards(triggeredBySensor: true);
  }

  /// Tasuje wyłącznie pozostałe, jeszcze nieprzejrzane fiszki w bieżącej sesji.
  ///
  /// Nie modyfikuje już ocenionych fiszek, bieżącej fiszki, liczników sesji,
  /// statusów opanowania ani kolejności zapisanej w bazie SQLite.
  void _shuffleRemainingCards({required bool triggeredBySensor}) {
    if (!_canShuffleRemaining) {
      if (!triggeredBySensor && mounted) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text(
                'Pozostała zbyt mała liczba fiszek do przetasowania.',
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
      }
      return;
    }

    final startIdx = _currentIndex + 1;
    final remaining = _sessionCards.sublist(startIdx);
    final previousIds = remaining.map((c) => c.id).toList();

    remaining.shuffle(_random);

    // Przy 2+ pozostałych fiszkach gwarantujemy zmianę kolejności względem stanu sprzed tasowania
    final sameOrder = List.generate(
      remaining.length,
      (i) => remaining[i].id == previousIds[i],
    ).every((equal) => equal);
    if (sameOrder && remaining.length >= 2) {
      final first = remaining.removeAt(0);
      remaining.add(first);
    }

    setState(() {
      _sessionCards.setRange(startIdx, _sessionCards.length, remaining);
    });

    if (triggeredBySensor) {
      HapticFeedback.mediumImpact();
    }

    if (mounted) {
      final message = triggeredBySensor
          ? 'Wykryto potrząśnięcie – fiszki zostały przetasowane'
          : 'Fiszki zostały przetasowane ręcznie';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(
                  triggeredBySensor
                      ? Icons.vibration_rounded
                      : Icons.shuffle_rounded,
                  color: Theme.of(context).colorScheme.onInverseSurface,
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(child: Text(message)),
              ],
            ),
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 2),
          ),
        );
    }
  }

  void _toggleShakeEnabled(bool enabled) {
    setState(() {
      _shakeEnabled = enabled;
    });
    _shakeDetector.setEnabled(enabled);
    if (enabled) {
      _startListeningIfNeeded();
    } else {
      _shakeDetector.stop();
    }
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
    _isFinishing = true;
    _shakeDetector.stop();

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

    if (set == null || _sessionCards.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Tryb nauki')),
        body: const Center(
          child: Text('Ten zestaw nie zawiera żadnych fiszek.'),
        ),
      );
    }

    final totalCards = _sessionCards.length;
    final currentCard = _sessionCards[_currentIndex];
    final progress = (_currentIndex + 1) / totalCards;
    final remainingCount = totalCards - (_currentIndex + 1);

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
            Center(
              child: Text(
                '${_currentIndex + 1} / $totalCards',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: colorScheme.primary,
                ),
              ),
            ),
            PopupMenuButton<String>(
              key: const Key('study_options_menu_button'),
              tooltip: 'Opcje sesji',
              icon: const Icon(Icons.more_vert_rounded),
              onSelected: (value) {
                if (value == 'toggle_shake') {
                  _toggleShakeEnabled(!_shakeEnabled);
                } else if (value == 'manual_shuffle') {
                  _shuffleRemainingCards(triggeredBySensor: false);
                }
              },
              itemBuilder: (context) => [
                CheckedPopupMenuItem<String>(
                  key: const Key('menu_toggle_shake'),
                  value: 'toggle_shake',
                  checked: _shakeEnabled,
                  child: const Text('Potrząśnięcie (akcelerometr)'),
                ),
                PopupMenuItem<String>(
                  key: const Key('menu_manual_shuffle'),
                  value: 'manual_shuffle',
                  enabled: _canShuffleRemaining,
                  child: const Row(
                    children: [
                      Icon(Icons.shuffle_rounded, size: 18),
                      SizedBox(width: 10),
                      Text('Przetasuj fiszki'),
                    ],
                  ),
                ),
              ],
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
            padding: const EdgeInsets.symmetric(
              horizontal: AppConstants.paddingLarge,
              vertical: AppConstants.paddingMedium,
            ),
            child: Column(
              children: [
                // Wskaźnik postępu tekstowy
                Text(
                  'Fiszka ${_currentIndex + 1} z $totalCards',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 10),

                // Pasek informacji o tasowaniu i szybki przycisk ręcznego tasowania
                _buildShuffleControlsBar(
                  context: context,
                  remainingCount: remainingCount,
                ),
                const SizedBox(height: 12),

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

                const SizedBox(height: 16),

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
                                : () => _rateAnswer(_sessionCards, false),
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
                                : () => _rateAnswer(_sessionCards, true),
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

                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildShuffleControlsBar({
    required BuildContext context,
    required int remainingCount,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;

    final String hintText;
    if (!_sensorAvailable) {
      hintText = 'Sensor niedostępny – możesz przetasować ręcznie';
    } else if (_shakeEnabled) {
      hintText = 'Potrząśnij telefonem, aby przetasować fiszki';
    } else {
      hintText = 'Wykrywanie potrząśnięcia jest wyłączone';
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.shuffle_rounded,
            size: 18,
            color: _shakeEnabled && _sensorAvailable
                ? colorScheme.primary
                : colorScheme.onSurfaceVariant,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              hintText,
              style: textTheme.bodySmall?.copyWith(
                color: colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton.icon(
            key: const Key('manual_shuffle_button'),
            onPressed: remainingCount >= 2
                ? () => _shuffleRemainingCards(triggeredBySensor: false)
                : null,
            icon: const Icon(Icons.shuffle_rounded, size: 16),
            label: const Text('Przetasuj fiszki'),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              textStyle: textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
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
      constraints: const BoxConstraints(minHeight: 220),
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

