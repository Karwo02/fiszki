import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../data/flashcard_provider.dart';
import '../../../models/flashcard_set.dart';
import '../../auth/presentation/account_screen.dart';
import '../../sets/presentation/set_detail_screen.dart';
import '../../sets/presentation/set_form_screen.dart';
import '../../study/presentation/study_screen.dart';

/// Ekran główny aplikacji FlashLearn (zakładka „Start”).
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    this.onNavigateToSets,
  });

  /// Wywoływane po kliknięciu „Zobacz wszystkie” w sekcji „Moje zestawy”.
  final VoidCallback? onNavigateToSets;

  void _openSetDetail(BuildContext context, FlashcardSet set) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SetDetailScreen(setId: set.id),
      ),
    );
  }

  void _startStudy(BuildContext context, FlashcardSet set) {
    if (set.cards.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Dodaj fiszki do zestawu, aby rozpocząć naukę.'),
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

  void _openAddSet(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const SetFormScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final store = FlashcardProvider.of(context);
    final lastSet = store.lastUsedSet;
    final allSets = store.sets;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ── Pinned AppBar ──────────────────────────────────────────────
          SliverAppBar(
            pinned: true,
            floating: false,
            elevation: 0,
            scrolledUnderElevation: 2,
            backgroundColor: colorScheme.surface,
            title: Text(
              'FlashLearn',
              style: textTheme.titleLarge?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.3,
              ),
            ),
            actions: [
              IconButton(
                key: const Key('home_account_button'),
                icon: Icon(
                  Icons.account_circle_outlined,
                  color: colorScheme.onSurfaceVariant,
                ),
                tooltip: 'Konto',
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const AccountScreen(),
                    ),
                  );
                },
              ),
              IconButton(
                icon: Icon(
                  Icons.notifications_none_rounded,
                  color: colorScheme.onSurfaceVariant,
                ),
                tooltip: 'Powiadomienia',
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Brak nowych powiadomień.'),
                      behavior: SnackBarBehavior.floating,
                    ),
                  );
                },
              ),
              const SizedBox(width: 8),
            ],
          ),

          // ── Główna zawartość ───────────────────────────────────────────
          SliverPadding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppConstants.paddingLarge,
            ),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                const SizedBox(height: 12),

                // Baner powitalny użytkownika
                _WelcomeBanner(
                  colorScheme: colorScheme,
                  textTheme: textTheme,
                ),
                const SizedBox(height: 24),

                // Podsumowanie nauki – kafelki statystyk
                _StatsSummaryRow(
                  totalSets: store.totalSets,
                  totalCards: store.totalCards,
                  totalMastered: store.totalMastered,
                  colorScheme: colorScheme,
                  textTheme: textTheme,
                ),
                const SizedBox(height: 28),

                // Sekcja: Kontynuuj naukę
                if (lastSet != null) ...[
                  _SectionHeader(
                    title: 'Kontynuuj naukę',
                    colorScheme: colorScheme,
                    textTheme: textTheme,
                  ),
                  const SizedBox(height: 12),
                  _ContinueLearningCard(
                    set: lastSet,
                    colorScheme: colorScheme,
                    textTheme: textTheme,
                    onTap: () => _openSetDetail(context, lastSet),
                    onStartStudy: () => _startStudy(context, lastSet),
                  ),
                  const SizedBox(height: 28),
                ],

                // Sekcja: Moje zestawy
                _SectionHeader(
                  title: 'Moje zestawy',
                  colorScheme: colorScheme,
                  textTheme: textTheme,
                  trailing: TextButton(
                    onPressed: onNavigateToSets,
                    child: Text(
                      'Zobacz wszystkie',
                      style: TextStyle(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),

                // Karty przykładowych zestawów (3 najnowsze / najpopularniejsze)
                if (allSets.isEmpty)
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: colorScheme.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          Icons.collections_bookmark_outlined,
                          size: 44,
                          color: colorScheme.outlineVariant,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Brak utworzonych zestawów',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Kliknij przycisk poniżej, aby dodać swój pierwszy zestaw fiszek.',
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  )
                else
                  ...allSets.take(3).map(
                    (set) => _FlashcardSetCard(
                      set: set,
                      colorScheme: colorScheme,
                      textTheme: textTheme,
                      onTap: () => _openSetDetail(context, set),
                    ),
                  ),

                const SizedBox(height: 16),

                // Przycisk dodawania zestawu
                _AddSetButton(
                  colorScheme: colorScheme,
                  textTheme: textTheme,
                  onPressed: () => _openAddSet(context),
                ),

                const SizedBox(height: 48),
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Baner powitalny użytkownika
// ---------------------------------------------------------------------------
class _WelcomeBanner extends StatelessWidget {
  const _WelcomeBanner({
    required this.colorScheme,
    required this.textTheme,
  });

  final ColorScheme colorScheme;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppConstants.paddingLarge),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(AppConstants.radiusLarge),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: 0.12),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.waving_hand_rounded,
                      size: 16,
                      color: colorScheme.primary,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Witaj w FlashLearn!',
                      style: textTheme.titleMedium?.copyWith(
                        color: colorScheme.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Ucz się skuteczniej dzięki własnym fiszkom.',
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: colorScheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.school_rounded,
              color: colorScheme.primary,
              size: 26,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Podsumowanie nauki: Zestawy, Fiszki, Opanowane
// ---------------------------------------------------------------------------
class _StatsSummaryRow extends StatelessWidget {
  const _StatsSummaryRow({
    required this.totalSets,
    required this.totalCards,
    required this.totalMastered,
    required this.colorScheme,
    required this.textTheme,
  });

  final int totalSets;
  final int totalCards;
  final int totalMastered;
  final ColorScheme colorScheme;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: _StatCard(
            label: 'Zestawy',
            value: '$totalSets',
            icon: Icons.collections_bookmark_rounded,
            colorScheme: colorScheme,
            textTheme: textTheme,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatCard(
            label: 'Fiszki',
            value: '$totalCards',
            icon: Icons.style_rounded,
            colorScheme: colorScheme,
            textTheme: textTheme,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _StatCard(
            label: 'Opanowane',
            value: '$totalMastered',
            icon: Icons.check_circle_rounded,
            colorScheme: colorScheme,
            textTheme: textTheme,
          ),
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.colorScheme,
    required this.textTheme,
  });

  final String label;
  final String value;
  final IconData icon;
  final ColorScheme colorScheme;
  final TextTheme textTheme;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 8),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colorScheme.primary.withValues(alpha: 0.1),
        ),
      ),
      child: Column(
        children: [
          Icon(icon, color: colorScheme.primary, size: 24),
          const SizedBox(height: 6),
          Text(
            value,
            style: textTheme.headlineMedium?.copyWith(
              color: colorScheme.primary,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Nagłówek sekcji
// ---------------------------------------------------------------------------
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.colorScheme,
    required this.textTheme,
    this.trailing,
  });

  final String title;
  final ColorScheme colorScheme;
  final TextTheme textTheme;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: textTheme.titleLarge?.copyWith(
            color: colorScheme.onSurface,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.3,
          ),
        ),
        const Spacer(),
        ?trailing,
      ],
    );
  }
}

// ---------------------------------------------------------------------------
// Karta „Kontynuuj naukę”
// ---------------------------------------------------------------------------
class _ContinueLearningCard extends StatelessWidget {
  const _ContinueLearningCard({
    required this.set,
    required this.colorScheme,
    required this.textTheme,
    required this.onTap,
    required this.onStartStudy,
  });

  final FlashcardSet set;
  final ColorScheme colorScheme;
  final TextTheme textTheme;
  final VoidCallback onTap;
  final VoidCallback onStartStudy;

  @override
  Widget build(BuildContext context) {
    final progress = set.masteryPercent;

    return GestureDetector(
      onTap: onTap,
      child: Container(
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
                  child: Icon(set.icon, color: Colors.white, size: 24),
                ),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'Ostatnio używany',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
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
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${set.totalCards} fiszek · ${set.masteredCards} opanowanych',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 14),

            // Pasek postępu
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                backgroundColor: Colors.white.withValues(alpha: 0.25),
                valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                minHeight: 6,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${set.masteryPercentRounded}% opanowane',
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.9),
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 16),

            // Przycisk akcji
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: onStartStudy,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: set.color,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Rozpocznij naukę',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Karta pojedynczego zestawu fiszek
// ---------------------------------------------------------------------------
class _FlashcardSetCard extends StatelessWidget {
  const _FlashcardSetCard({
    required this.set,
    required this.colorScheme,
    required this.textTheme,
    required this.onTap,
  });

  final FlashcardSet set;
  final ColorScheme colorScheme;
  final TextTheme textTheme;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final progress = set.masteryPercent;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Ikona z kolorem zestawu
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: set.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(set.icon, color: set.color, size: 24),
              ),
              const SizedBox(width: 14),

              // Tytuł, fiszki i postęp
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      set.name,
                      style: textTheme.titleMedium?.copyWith(
                        color: colorScheme.onSurface,
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${set.totalCards} fiszek',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              value: progress,
                              backgroundColor: set.color.withValues(alpha: 0.12),
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(set.color),
                              minHeight: 5,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${set.masteryPercentRounded}%',
                          style: textTheme.bodyMedium?.copyWith(
                            color: set.color,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                color: colorScheme.onSurfaceVariant,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Przycisk dodawania zestawu
// ---------------------------------------------------------------------------
class _AddSetButton extends StatelessWidget {
  const _AddSetButton({
    required this.colorScheme,
    required this.textTheme,
    required this.onPressed,
  });

  final ColorScheme colorScheme;
  final TextTheme textTheme;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(Icons.add_rounded, color: colorScheme.primary),
      label: Text(
        'Dodaj nowy zestaw',
        style: TextStyle(
          color: colorScheme.primary,
          fontWeight: FontWeight.w700,
        ),
      ),
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(double.infinity, 52),
        side: BorderSide(color: colorScheme.primary.withValues(alpha: 0.35)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
