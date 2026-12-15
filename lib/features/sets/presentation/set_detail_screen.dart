import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../data/flashcard_provider.dart';
import '../../../models/flashcard.dart';
import '../../../models/flashcard_set.dart';
import '../../study/presentation/study_screen.dart';
import 'flashcard_form_screen.dart';
import 'set_form_screen.dart';

/// Ekran szczegółów zestawu fiszek z listą pytań i odpowiedzi.
class SetDetailScreen extends StatefulWidget {
  const SetDetailScreen({
    super.key,
    required this.setId,
  });

  final String setId;

  @override
  State<SetDetailScreen> createState() => _SetDetailScreenState();
}

class _SetDetailScreenState extends State<SetDetailScreen> {
  // Przechowuje ID rozwiniętych fiszek (podgląd odpowiedzi)
  final Set<String> _revealedCardIds = <String>{};

  void _toggleRevealAnswer(String cardId) {
    setState(() {
      if (_revealedCardIds.contains(cardId)) {
        _revealedCardIds.remove(cardId);
      } else {
        _revealedCardIds.add(cardId);
      }
    });
  }

  void _startStudy(FlashcardSet set) {
    if (set.cards.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dodaj co najmniej jedną fiszkę, aby rozpocząć naukę.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => StudyScreen(setId: set.id),
      ),
    );
  }

  Future<void> _confirmDeleteSet(FlashcardSet set) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Usuń zestaw'),
        content: Text(
          'Czy na pewno chcesz usunąć zestaw „${set.name}”?\n'
          'Spowoduje to usunięcie wszystkich (${set.totalCards}) fiszek.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Anuluj'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Usuń'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final store = FlashcardProvider.of(context);
      try {
        await store.deleteSet(set.id);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Zestaw „${set.name}” został usunięty.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.of(context).pop();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Nie udało się usunąć zestawu: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  Future<void> _confirmDeleteCard(Flashcard card) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Usuń fiszkę'),
        content: Text('Czy na pewno chcesz usunąć fiszkę:\n\n„${card.question}”?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Anuluj'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Usuń'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final store = FlashcardProvider.of(context);
      try {
        await store.deleteCard(widget.setId, card.id);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Fiszka została usunięta z zestawu.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Nie udało się usunąć fiszki: $e'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final store = FlashcardProvider.of(context);
    final set = store.getSetById(widget.setId);

    if (set == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Zestaw')),
        body: const Center(
          child: Text('Ten zestaw już nie istnieje.'),
        ),
      );
    }

    final progress = set.masteryPercent;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: Text(set.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edytuj zestaw',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => SetFormScreen(setToEdit: set),
                ),
              );
            },
          ),
          IconButton(
            icon: Icon(Icons.delete_outline_rounded, color: colorScheme.error),
            tooltip: 'Usuń zestaw',
            onPressed: () => _confirmDeleteSet(set),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ── Karta podsumowania zestawu ─────────────────────────────────
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(AppConstants.paddingLarge),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          set.color,
                          set.color.withValues(alpha: 0.8),
                        ],
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: set.color.withValues(alpha: 0.3),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(set.icon, color: Colors.white, size: 26),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                set.category,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Text(
                          set.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (set.description.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            set.description,
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),

                        // Pasek postępu
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: progress,
                            backgroundColor: Colors.white.withValues(alpha: 0.25),
                            valueColor:
                                const AlwaysStoppedAnimation<Color>(Colors.white),
                            minHeight: 6,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Text(
                              'Opanowano: ${set.masteredCards} z ${set.totalCards} fiszek',
                              style: TextStyle(
                                color: Colors.white.withValues(alpha: 0.9),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '${set.masteryPercentRounded}%',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 18),

                  // Przycisk „Rozpocznij naukę”
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _startStudy(set),
                      icon: const Icon(Icons.school_rounded),
                      label: const Text(
                        'Rozpocznij naukę',
                        style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                      ),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),

                  const SizedBox(height: 28),

                  // Nagłówek listy fiszek i przycisk dodawania
                  Row(
                    children: [
                      Text(
                        'Fiszki w zestawie (${set.totalCards})',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      FilledButton.tonalIcon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  FlashcardFormScreen(setId: set.id),
                            ),
                          );
                        },
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Dodaj fiszkę'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // ── Lista fiszek lub stan pusty ────────────────────────────────
          if (set.cards.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.style_outlined,
                        size: 64,
                        color: colorScheme.outlineVariant,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Brak fiszek w tym zestawie',
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'Kliknij „Dodaj fiszkę”, aby dodać pierwsze pytanie i odpowiedź.',
                        style: textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 20),
                      FilledButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  FlashcardFormScreen(setId: set.id),
                            ),
                          );
                        },
                        icon: const Icon(Icons.add_rounded),
                        label: const Text('Dodaj pierwszą fiszkę'),
                      ),
                    ],
                  ),
                ),
              ),
            )
          else
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 48),
              sliver: SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final card = set.cards[index];
                    final isRevealed = _revealedCardIds.contains(card.id);

                    return _FlashcardItemTile(
                      index: index + 1,
                      card: card,
                      isRevealed: isRevealed,
                      colorScheme: colorScheme,
                      textTheme: textTheme,
                      onToggleReveal: () => _toggleRevealAnswer(card.id),
                      onToggleMastery: () {
                        store.toggleCardMastery(set.id, card.id);
                      },
                      onEdit: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => FlashcardFormScreen(
                              setId: set.id,
                              cardToEdit: card,
                            ),
                          ),
                        );
                      },
                      onDelete: () => _confirmDeleteCard(card),
                    );
                  },
                  childCount: set.cards.length,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Kafelka pojedynczej fiszki na liście
// ---------------------------------------------------------------------------
class _FlashcardItemTile extends StatelessWidget {
  const _FlashcardItemTile({
    required this.index,
    required this.card,
    required this.isRevealed,
    required this.colorScheme,
    required this.textTheme,
    required this.onToggleReveal,
    required this.onToggleMastery,
    required this.onEdit,
    required this.onDelete,
  });

  final int index;
  final Flashcard card;
  final bool isRevealed;
  final ColorScheme colorScheme;
  final TextTheme textTheme;
  final VoidCallback onToggleReveal;
  final VoidCallback onToggleMastery;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: InkWell(
        onTap: onToggleReveal,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Nagłówek: Numer, status opanowania i menu
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '#$index',
                      style: textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Badge statusu opanowania
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: card.isMastered
                          ? Colors.green.withValues(alpha: 0.12)
                          : Colors.orange.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          card.isMastered
                              ? Icons.check_circle_rounded
                              : Icons.replay_rounded,
                          size: 13,
                          color: card.isMastered ? Colors.green : Colors.orange,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          card.isMastered ? 'Opanowana' : 'Do powtórzenia',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: card.isMastered ? Colors.green : Colors.orange,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const Spacer(),

                  // Przycisk szybkiego przełączania opanowania
                  IconButton(
                    icon: Icon(
                      card.isMastered
                          ? Icons.check_box_rounded
                          : Icons.check_box_outline_blank_rounded,
                      color: card.isMastered ? Colors.green : colorScheme.outline,
                    ),
                    tooltip: card.isMastered
                        ? 'Oznacz jako do powtórzenia'
                        : 'Oznacz jako opanowaną',
                    onPressed: onToggleMastery,
                  ),

                  // Przycisk edycji
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    tooltip: 'Edytuj fiszkę',
                    onPressed: onEdit,
                  ),

                  // Przycisk usuwania
                  IconButton(
                    icon: Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: colorScheme.error,
                    ),
                    tooltip: 'Usuń fiszkę',
                    onPressed: onDelete,
                  ),
                ],
              ),

              const SizedBox(height: 10),

              // Pytanie
              Text(
                card.question,
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  height: 1.4,
                ),
              ),

              const SizedBox(height: 12),

              // Sekcja odpowiedzi (rozwijana)
              AnimatedCrossFade(
                firstChild: TextButton.icon(
                  onPressed: onToggleReveal,
                  icon: const Icon(Icons.visibility_outlined, size: 16),
                  label: const Text('Pokaż odpowiedź'),
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                  ),
                ),
                secondChild: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Odpowiedź:',
                            style: textTheme.labelSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colorScheme.primary,
                            ),
                          ),
                          const Spacer(),
                          InkWell(
                            onTap: onToggleReveal,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: Text(
                                'Ukryj',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: colorScheme.onSurfaceVariant,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        card.answer,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colorScheme.onSurface,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                crossFadeState: isRevealed
                    ? CrossFadeState.showSecond
                    : CrossFadeState.showFirst,
                duration: const Duration(milliseconds: 200),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

