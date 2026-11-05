import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../models/study_session_result.dart';
import 'study_screen.dart';

/// Ekran podsumowania zakończonej sesji nauki.
class StudySummaryScreen extends StatelessWidget {
  const StudySummaryScreen({
    super.key,
    required this.result,
  });

  final StudySessionResult result;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final percent = result.scorePercentRounded;
    final isGoodScore = percent >= 70;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Podsumowanie sesji'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.all(AppConstants.paddingLarge),
          child: Column(
            children: [
              const SizedBox(height: 16),

              // ── Ikona sukcesu / trofeum ─────────────────────────────────
              Center(
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: BoxDecoration(
                    color: isGoodScore
                        ? Colors.green.withValues(alpha: 0.15)
                        : Colors.orange.withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isGoodScore
                        ? Icons.emoji_events_rounded
                        : Icons.psychology_rounded,
                    size: 52,
                    color: isGoodScore ? Colors.green : Colors.orange,
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // ── Nagłówek ───────────────────────────────────────────────
              Text(
                isGoodScore ? 'Świetna robota! 🎉' : 'Dobra próba! 💪',
                style: textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                'Ukończyłeś sesję nauki zestawu\n„${result.setName}”.',
                style: textTheme.bodyLarge?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  height: 1.4,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 28),

              // ── Karta wyników ──────────────────────────────────────────
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                  ),
                ),
                child: Column(
                  children: [
                    Text(
                      '$percent%',
                      style: textTheme.displayLarge?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: isGoodScore ? Colors.green : Colors.orange,
                      ),
                    ),
                    Text(
                      'Skuteczność w tej sesji',
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Divider(),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _ResultStatTile(
                          label: 'Umiem',
                          value: '${result.masteredCount}',
                          color: Colors.green,
                          icon: Icons.check_circle_rounded,
                        ),
                        _ResultStatTile(
                          label: 'Powtórz',
                          value: '${result.repeatedCount}',
                          color: Colors.orange,
                          icon: Icons.replay_rounded,
                        ),
                        _ResultStatTile(
                          label: 'Wszystkie',
                          value: '${result.totalReviewed}',
                          color: colorScheme.primary,
                          icon: Icons.style_rounded,
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 36),

              // ── Przyciski akcji ────────────────────────────────────────
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).pushReplacement(
                      MaterialPageRoute(
                        builder: (_) => StudyScreen(setId: result.setId),
                      ),
                    );
                  },
                  icon: const Icon(Icons.refresh_rounded),
                  label: const Text('Powtórz sesję'),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: () {
                    Navigator.of(context).pop();
                  },
                  child: const Text('Wróć do zestawu'),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultStatTile extends StatelessWidget {
  const _ResultStatTile({
    required this.label,
    required this.value,
    required this.color,
    required this.icon,
  });

  final String label;
  final String value;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Icon(icon, color: color, size: 24),
        const SizedBox(height: 6),
        Text(
          value,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w800,
            color: color,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 12,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
