import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../data/flashcard_provider.dart';
import '../../../services/auth_service.dart';

/// Ekran zarządzania kontem użytkownika i informacjami o sesji (Etap 4).
class AccountScreen extends StatelessWidget {
  const AccountScreen({
    super.key,
    this.authService,
    this.onSignOut,
  });

  final AuthService? authService;
  final VoidCallback? onSignOut;

  Future<void> _handleSignOut(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Wylogowanie'),
        content: const Text(
          'Czy na pewno chcesz się wylogować?\n\n'
          'Twoje fiszki i postępy pozostaną bezpiecznie zapisane w lokalnej bazie danych.',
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
            child: const Text('Wyloguj się'),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final service = authService ?? AuthService();
      final store = FlashcardProvider.of(context);

      // Czekamy na ewentualne trwające asynchroniczne zapisy do SQLite
      await store.flush();

      // Najpierw wylogowujemy w Firebase, aby AuthGate nie próbował ponownie wczytać danych przed przełączeniem na LoginScreen
      await service.signOut();

      // Czyścimy dane z magazynu pamięci podręcznej, aby następne konto nie widziało danych poprzednika
      store.clearUserData();

      if (context.mounted) {
        onSignOut?.call();
        // Zamknięcie ekranu konta i powrót do widoku głównego/logowania
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    final store = FlashcardProvider.of(context);
    final service = authService ?? AuthService();
    final user = service.currentFlashLearnUser;
    final email = user?.email ?? 'Użytkownik lokalny';
    final uid = user?.uid ?? store.currentUserUid ?? 'brak-uid';

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: const Text('Moje konto'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppConstants.paddingLarge),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const SizedBox(height: 12),

            // Awatar użytkownika
            Container(
              width: 88,
              height: 88,
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                shape: BoxShape.circle,
                border: Border.all(
                  color: colorScheme.primary.withValues(alpha: 0.2),
                  width: 3,
                ),
              ),
              child: Icon(
                Icons.person_rounded,
                size: 52,
                color: colorScheme.primary,
              ),
            ),
            const SizedBox(height: 16),

            // Adres e-mail
            Text(
              email,
              key: const Key('account_email_text'),
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 4),

            // UID konta
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'UID: $uid',
                key: const Key('account_uid_text'),
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontFamily: 'monospace',
                ),
              ),
            ),
            const SizedBox(height: 28),

            // Karta: Stan bazy SQLite i dane lokalne
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: colorScheme.outlineVariant.withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.storage_rounded,
                        color: colorScheme.primary,
                        size: 22,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'Lokalna baza danych SQLite',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  _buildInfoRow('Status bazy:', 'Aktywna (flashlearn.db)', textTheme),
                  const SizedBox(height: 6),
                  _buildInfoRow('Tryb offline:', 'Pełny dostęp do fiszek', textTheme),
                  const SizedBox(height: 6),
                  _buildInfoRow('Twoje zestawy w SQLite:', '${store.totalSets}', textTheme),
                  const SizedBox(height: 6),
                  _buildInfoRow('Łącznie fiszek:', '${store.totalCards}', textTheme),
                  const SizedBox(height: 6),
                  _buildInfoRow('Opanowane fiszki:', '${store.totalMastered}', textTheme),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Karta: Informacja o Firebase i bezpieczeństwie
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: colorScheme.primary.withValues(alpha: 0.15),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.security_rounded,
                    color: colorScheme.primary,
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Uwierzytelnianie przez Firebase Authentication. '
                      'Twoje dane fiszek są powiązane wyłącznie z Twoim identyfikatorem konta (UID) i przechowywane lokalnie na urządzeniu.',
                      style: textTheme.bodySmall?.copyWith(
                        color: colorScheme.onSurface,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 36),

            // Przycisk wylogowania
            SizedBox(
              width: double.infinity,
              height: 52,
              child: OutlinedButton.icon(
                key: const Key('account_logout_button'),
                onPressed: () => _handleSignOut(context),
                icon: Icon(
                  Icons.logout_rounded,
                  color: colorScheme.error,
                ),
                label: Text(
                  'Wyloguj się',
                  style: TextStyle(
                    color: colorScheme.error,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: colorScheme.error, width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(String label, String value, TextTheme textTheme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(color: Colors.grey),
        ),
        Text(
          value,
          style: textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}
