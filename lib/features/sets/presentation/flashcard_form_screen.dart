import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../data/flashcard_provider.dart';
import '../../../models/flashcard.dart';

/// Formularz dodawania lub edycji pojedynczej fiszki w zestawie.
class FlashcardFormScreen extends StatefulWidget {
  const FlashcardFormScreen({
    super.key,
    required this.setId,
    this.cardToEdit,
  });

  /// ID zestawu, do którego należy fiszka.
  final String setId;

  /// Jeśli podano, formularz działa w trybie edycji.
  final Flashcard? cardToEdit;

  @override
  State<FlashcardFormScreen> createState() => _FlashcardFormScreenState();
}

class _FlashcardFormScreenState extends State<FlashcardFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _questionController;
  late final TextEditingController _answerController;
  late bool _isMastered;

  bool get _isEditing => widget.cardToEdit != null;

  @override
  void initState() {
    super.initState();
    final card = widget.cardToEdit;
    _questionController = TextEditingController(text: card?.question ?? '');
    _answerController = TextEditingController(text: card?.answer ?? '');
    _isMastered = card?.isMastered ?? false;
  }

  @override
  void dispose() {
    _questionController.dispose();
    _answerController.dispose();
    super.dispose();
  }

  void _saveCard() {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final store = FlashcardProvider.of(context);
    final question = _questionController.text.trim();
    final answer = _answerController.text.trim();

    if (_isEditing) {
      final updated = widget.cardToEdit!.copyWith(
        question: question,
        answer: answer,
        isMastered: _isMastered,
      );
      store.updateCard(widget.setId, updated);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Fiszka została zaktualizowana.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else {
      final newCard = Flashcard(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        question: question,
        answer: answer,
        isMastered: _isMastered,
      );
      store.addCard(widget.setId, newCard);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nowa fiszka została dodana do zestawu.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }

    Navigator.of(context).pop();
  }

  void _confirmDelete() {
    showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Usuń fiszkę'),
        content: const Text(
          'Czy na pewno chcesz usunąć tę fiszkę z zestawu?',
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
    ).then((confirmed) {
      if (confirmed == true && mounted) {
        final store = FlashcardProvider.of(context);
        store.deleteCard(widget.setId, widget.cardToEdit!.id);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Fiszka została usunięta.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.of(context).pop();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: Text(_isEditing ? 'Edytuj fiszkę' : 'Dodaj fiszkę'),
        actions: [
          if (_isEditing)
            IconButton(
              icon: Icon(Icons.delete_outline_rounded, color: colorScheme.error),
              tooltip: 'Usuń fiszkę',
              onPressed: _confirmDelete,
            ),
          const SizedBox(width: 4),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.all(AppConstants.paddingLarge),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Pytanie (przód) ───────────────────────────────────────
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'PRZÓD FISZKI',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Pytanie / Hasło',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _questionController,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Wpisz pytanie, słówko lub pojęcie...',
                  prefixIcon: Padding(
                    padding: EdgeInsets.only(bottom: 40),
                    child: Icon(Icons.help_outline_rounded),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Pytanie jest wymagane.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),

              // ── Odpowiedź (tył) ───────────────────────────────────────
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'TYŁ FISZKI',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: colorScheme.secondary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                'Odpowiedź / Wyjaśnienie',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _answerController,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Wpisz prawidłową odpowiedź lub definicję...',
                  prefixIcon: Padding(
                    padding: EdgeInsets.only(bottom: 60),
                    child: Icon(Icons.check_circle_outline_rounded),
                  ),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Odpowiedź jest wymagana.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),

              // ── Status opanowania ─────────────────────────────────────
              SwitchListTile.adaptive(
                contentPadding: EdgeInsets.zero,
                value: _isMastered,
                onChanged: (val) => setState(() => _isMastered = val),
                title: const Text(
                  'Oznacz jako opanowaną',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  _isMastered
                      ? 'Ta fiszka będzie wliczana do opanowanych.'
                      : 'Fiszka wymaga powtórzenia.',
                  style: TextStyle(color: colorScheme.onSurfaceVariant),
                ),
                secondary: Icon(
                  _isMastered
                      ? Icons.check_circle_rounded
                      : Icons.replay_rounded,
                  color: _isMastered ? Colors.green : Colors.orange,
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
          child: SizedBox(
            height: 52,
            child: ElevatedButton.icon(
              onPressed: _saveCard,
              icon: const Icon(Icons.check_rounded),
              label: Text(_isEditing ? 'Zapisz zmiany' : 'Dodaj fiszkę'),
            ),
          ),
        ),
      ),
    );
  }
}

