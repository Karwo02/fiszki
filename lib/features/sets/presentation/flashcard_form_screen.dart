import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../data/flashcard_provider.dart';
import '../../../models/dictionary_entry.dart';
import '../../../models/flashcard.dart';
import '../../../models/translation_result.dart';
import '../../../services/dictionary_service.dart';
import '../../../services/translation_service.dart';

/// Formularz dodawania lub edycji pojedynczej fiszki w zestawie.
///
/// Wyposażony w:
/// 1. Główną funkcję tłumaczenia angielskich słówek na język polski (MyMemory API).
/// 2. Dodatkową funkcję pobierania definicji angielskich (Free Dictionary API).
class FlashcardFormScreen extends StatefulWidget {
  const FlashcardFormScreen({
    super.key,
    required this.setId,
    this.cardToEdit,
    this.translationService,
    this.dictionaryService,
  });

  /// ID zestawu, do którego należy fiszka.
  final String setId;

  /// Jeśli podano, formularz działa w trybie edycji.
  final Flashcard? cardToEdit;

  /// Opcjonalna usługa tłumacząca EN ➔ PL (pozwala na wstrzykiwanie mocka).
  final TranslationService? translationService;

  /// Opcjonalna usługa słownika definicji EN (pozwala na wstrzykiwanie mocka).
  final DictionaryService? dictionaryService;

  @override
  State<FlashcardFormScreen> createState() => _FlashcardFormScreenState();
}

class _FlashcardFormScreenState extends State<FlashcardFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _questionController;
  late final TextEditingController _answerController;
  late final TextEditingController _translateWordController;

  late final TranslationService _translationService;
  late final DictionaryService _dictionaryService;

  late bool _isMastered;

  // ── Stany usługi tłumaczenia (MyMemory API) ─────────────────────────────────
  bool _isTranslating = false;
  String? _translationError;
  bool _canRetryTranslation = false;
  TranslationResult? _translationResult;

  // ── Stany usługi słownika definicji (Free Dictionary API) ───────────────────
  bool _isLoadingDefinition = false;
  String? _dictionaryError;
  bool _canRetryDictionary = false;
  String _lastSearchedDefWord = '';
  List<DictionaryDefinition> _candidateDefinitions = const [];
  bool _showDictionarySection = false;

  bool get _isEditing => widget.cardToEdit != null;

  @override
  void initState() {
    super.initState();
    final card = widget.cardToEdit;
    final initialQuestion = card?.question ?? '';

    _questionController = TextEditingController(text: initialQuestion);
    _answerController = TextEditingController(text: card?.answer ?? '');
    _translateWordController = TextEditingController(
      text: _extractCandidateWord(initialQuestion),
    );

    _isMastered = card?.isMastered ?? false;
    _translationService = widget.translationService ?? TranslationService();
    _dictionaryService = widget.dictionaryService ?? DictionaryService();

    // Automatyczne podpowiadanie słowa do tłumaczenia, gdy użytkownik wpisuje pytanie
    _questionController.addListener(_onQuestionChanged);
  }

  void _onQuestionChanged() {
    final text = _questionController.text.trim();
    // Jeśli w polu pytania znajduje się pojedyncze słowo i użytkownik nie wpisał jeszcze
    // czegoś innego w pole tłumaczenia, podpowiadamy je automatycznie.
    if (!text.contains(' ') && text.isNotEmpty) {
      if (_translateWordController.text.isEmpty ||
          _translateWordController.text == _lastQuestionWord) {
        _translateWordController.text = text;
        _lastQuestionWord = text;
      }
    }
  }

  String _lastQuestionWord = '';

  /// Wyciąga pojedyncze słowo z pytania (jeśli pytanie to np. pojedyncze słówko).
  static String _extractCandidateWord(String question) {
    final trimmed = question.trim();
    if (!trimmed.contains(' ')) return trimmed;
    return '';
  }

  @override
  void dispose() {
    _questionController.removeListener(_onQuestionChanged);
    _questionController.dispose();
    _answerController.dispose();
    _translateWordController.dispose();
    super.dispose();
  }

  /// Główna akcja: Tłumaczenie angielskiego słowa na język polski (MyMemory API).
  Future<void> _translateWord() async {
    final word = _translateWordController.text.trim().isNotEmpty
        ? _translateWordController.text.trim()
        : _questionController.text.trim();

    if (word.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Wpisz angielskie słowo do przetłumaczenia.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Zamknięcie klawiatury ekranowej
    FocusScope.of(context).unfocus();

    setState(() {
      _isTranslating = true;
      _translationError = null;
      _canRetryTranslation = false;
      _translationResult = null;
    });

    try {
      final result = await _translationService.translateEnToPl(word);
      if (!mounted) return;

      setState(() {
        _translationResult = result;
        _translationError = null;
      });
    } on TranslationException catch (e) {
      if (!mounted) return;
      setState(() {
        _translationError = e.message;
        _canRetryTranslation = e.canRetry;
        _translationResult = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _translationError = 'Wystąpił nieoczekiwany problem z siecią: $e';
        _canRetryTranslation = true;
        _translationResult = null;
      });
    } finally {
      if (mounted) {
        setState(() {
          _isTranslating = false;
        });
      }
    }
  }

  /// Dodatkowa akcja: Pobranie angielskich definicji (Free Dictionary API).
  Future<void> _fetchDefinition() async {
    final rawWord = _translateWordController.text.trim().isNotEmpty
        ? _translateWordController.text.trim()
        : _questionController.text.trim();

    if (rawWord.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Wpisz angielskie słowo, aby pobrać definicję.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isLoadingDefinition = true;
      _dictionaryError = null;
      _canRetryDictionary = false;
      _lastSearchedDefWord = rawWord;
      _candidateDefinitions = const [];
      _showDictionarySection = true;
    });

    try {
      final results = await _dictionaryService.fetchDefinitions(rawWord);
      if (!mounted) return;

      setState(() {
        _candidateDefinitions = results.take(3).toList();
        _dictionaryError = null;
      });
    } on DictionaryException catch (e) {
      if (!mounted) return;
      setState(() {
        _dictionaryError = e.message;
        _canRetryDictionary = e.canRetry;
        _candidateDefinitions = const [];
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _dictionaryError = 'Wystąpił problem z siecią: $e';
        _canRetryDictionary = true;
        _candidateDefinitions = const [];
      });
    } finally {
      if (mounted) {
        setState(() {
          _isLoadingDefinition = false;
        });
      }
    }
  }

  /// Wstawia wybrany tekst (tłumaczenie lub definicję) do pola odpowiedzi.
  /// W przypadku niepustego pola pyta użytkownika o potwierdzenie zastąpienia.
  Future<void> _applyTextToAnswer(String textToApply) async {
    final currentAnswer = _answerController.text.trim();

    if (currentAnswer.isNotEmpty) {
      final shouldOverwrite = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Zastąpić odpowiedź?'),
          content: const Text(
            'Pole odpowiedzi zawiera już tekst. Czy chcesz zastąpić go nową propozycją?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Anuluj'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Zastąp'),
            ),
          ],
        ),
      );

      if (shouldOverwrite != true) return;
    }

    setState(() {
      _answerController.text = textToApply;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Wstawiono propozycję do pola odpowiedzi.'),
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  Future<void> _saveCard() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final store = FlashcardProvider.of(context);
    final question = _questionController.text.trim();
    final answer = _answerController.text.trim();

    try {
      if (_isEditing) {
        final updated = widget.cardToEdit!.copyWith(
          question: question,
          answer: answer,
          isMastered: _isMastered,
        );
        await store.updateCard(widget.setId, updated);
        if (!mounted) return;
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
        await store.addCard(widget.setId, newCard);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Nowa fiszka została dodana do zestawu.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }

      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Nie udało się zapisać fiszki: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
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
    );

    if (confirmed == true && mounted) {
      final store = FlashcardProvider.of(context);
      try {
        await store.deleteCard(widget.setId, widget.cardToEdit!.id);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Fiszka została usunięta.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.of(context).pop();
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
                'Pytanie / Hasło (np. słowo angielskie)',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                key: const Key('flashcard_question_field'),
                controller: _questionController,
                maxLines: 2,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Wpisz słówko (np. resilience, apple)...',
                  prefixIcon: Padding(
                    padding: EdgeInsets.only(bottom: 20),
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
              const SizedBox(height: 14),

              // ── Sekcja: Tłumacz angielsko-polski (MyMemory API) ─────────
              _buildTranslationAssistant(colorScheme, textTheme),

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
                'Odpowiedź / Polskie znaczenie',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                key: const Key('flashcard_answer_field'),
                controller: _answerController,
                maxLines: 4,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Wpisz polskie znaczenie lub wstaw przetłumaczone słowo...',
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
              key: const Key('flashcard_save_button'),
              onPressed: _saveCard,
              icon: const Icon(Icons.check_rounded),
              label: Text(_isEditing ? 'Zapisz zmiany' : 'Dodaj fiszkę'),
            ),
          ),
        ),
      ),
    );
  }

  /// Główny panel asystenta: Tłumacz EN ➔ PL z opcjonalnym słownikiem definicji.
  Widget _buildTranslationAssistant(ColorScheme colorScheme, TextTheme textTheme) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.4),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.g_translate_rounded,
                size: 20,
                color: colorScheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Tłumacz angielsko-polski (MyMemory API)',
                  style: textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Przetłumacz angielskie słowo na krótki polski odpowiednik i wstaw go prosto do odpowiedzi.',
            style: textTheme.bodySmall?.copyWith(
              color: colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 12),

          // Dedykowane małe pole: Słowo do przetłumaczenia
          TextFormField(
            key: const Key('translate_word_field'),
            controller: _translateWordController,
            textCapitalization: TextCapitalization.none,
            decoration: InputDecoration(
              isDense: true,
              labelText: 'Słowo do przetłumaczenia',
              hintText: 'np. resilience, apple, knowledge...',
              prefixIcon: const Icon(Icons.translate_rounded, size: 20),
              suffixIcon: _translateWordController.text.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear_rounded, size: 18),
                      tooltip: 'Wyczyść',
                      onPressed: () {
                        setState(() {
                          _translateWordController.clear();
                        });
                      },
                    )
                  : null,
            ),
          ),
          const SizedBox(height: 10),

          // Główny przycisk: „Przetłumacz na polski”
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              key: const Key('translate_button'),
              onPressed: _isTranslating ? null : _translateWord,
              icon: _isTranslating
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.translate_rounded, size: 18),
              label: Text(
                _isTranslating ? 'Tłumaczenie na polski...' : 'Przetłumacz na polski',
              ),
            ),
          ),

          // ── Stan ładowania tłumaczenia ─────────────────────────────
          if (_isTranslating) ...[
            const SizedBox(height: 12),
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      'Pobieranie polskiego tłumaczenia z MyMemory API...',
                      style: textTheme.bodySmall?.copyWith(
                        fontStyle: FontStyle.italic,
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],

          // ── Stan błędu tłumaczenia ─────────────────────────────────
          if (!_isTranslating && _translationError != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.errorContainer.withValues(alpha: 0.7),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colorScheme.error.withValues(alpha: 0.5)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.error_outline_rounded, color: colorScheme.error, size: 20),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _translationError!,
                          key: const Key('translation_error_text'),
                          style: textTheme.bodySmall?.copyWith(
                            color: colorScheme.onErrorContainer,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_canRetryTranslation) ...[
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        key: const Key('translation_retry_button'),
                        onPressed: _translateWord,
                        icon: const Icon(Icons.refresh_rounded, size: 16),
                        label: const Text('Spróbuj ponownie'),
                        style: TextButton.styleFrom(
                          foregroundColor: colorScheme.error,
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],

          // ── Wyniki tłumaczenia (krótkie polskie odpowiedniki) ──────
          if (!_isTranslating && _translationResult != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: colorScheme.primary.withValues(alpha: 0.4)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.check_circle_rounded, size: 16, color: colorScheme.primary),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Tłumaczenie dla „${_translationResult!.query}”:',
                          style: textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: colorScheme.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Lista krótkich propozycji (do 3)
                  ..._translationResult!.suggestions.asMap().entries.map((entry) {
                    final index = entry.key;
                    final suggestion = entry.value;
                    return Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                      decoration: BoxDecoration(
                        color: colorScheme.surfaceContainerHighest.withValues(alpha: 0.3),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              suggestion,
                              style: textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurface,
                              ),
                            ),
                          ),
                          FilledButton.tonal(
                            key: Key('apply_translation_button_$index'),
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            ),
                            onPressed: () => _applyTextToAnswer(suggestion),
                            child: const Text('Wstaw'),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],

          const Divider(height: 24),

          // ── Opcjonalna funkcja dodatkowa: Słownik definicji angielskich ──
          Row(
            children: [
              Expanded(
                child: Text(
                  'Definicja angielska (Free Dictionary API):',
                  style: textTheme.labelSmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              TextButton.icon(
                key: const Key('fetch_dictionary_button'),
                onPressed: _isLoadingDefinition ? null : _fetchDefinition,
                icon: _isLoadingDefinition
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.menu_book_rounded, size: 16),
                label: Text(
                  _isLoadingDefinition ? 'Pobieranie...' : 'Pokaż definicję EN',
                  style: const TextStyle(fontSize: 12),
                ),
                style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
              ),
            ],
          ),

          // Wyniki definicji angielskich (jeśli pobrano)
          if (_showDictionarySection) ...[
            if (_isLoadingDefinition) ...[
              const SizedBox(height: 8),
              Center(
                child: Text(
                  'Pobieranie definicji z Free Dictionary API...',
                  style: textTheme.bodySmall?.copyWith(
                    fontStyle: FontStyle.italic,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
            if (!_isLoadingDefinition && _dictionaryError != null) ...[
              const SizedBox(height: 8),
              Text(
                _dictionaryError!,
                key: const Key('dictionary_error_text'),
                style: textTheme.bodySmall?.copyWith(
                  color: colorScheme.error,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (_canRetryDictionary)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    key: const Key('dictionary_retry_button'),
                    onPressed: _fetchDefinition,
                    child: const Text('Spróbuj ponownie (definicja)', style: TextStyle(fontSize: 12)),
                  ),
                ),
            ],
            if (!_isLoadingDefinition && _candidateDefinitions.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Definicje angielskie dla „$_lastSearchedDefWord” (${_candidateDefinitions.length}):',
                style: textTheme.labelSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: colorScheme.secondary,
                ),
              ),
              const SizedBox(height: 6),
              ..._candidateDefinitions.asMap().entries.map((entry) {
                final index = entry.key;
                final def = entry.value;
                final defText = def.example != null && def.example!.isNotEmpty
                    ? '${def.definition}\n\nPrzykład: "${def.example}"'
                    : def.definition;
                return Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: colorScheme.surface,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: colorScheme.outlineVariant.withValues(alpha: 0.6)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (def.partOfSpeech != null)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: colorScheme.tertiaryContainer,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                def.partOfSpeechPolish.isNotEmpty
                                    ? def.partOfSpeechPolish
                                    : def.partOfSpeech!,
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: colorScheme.onTertiaryContainer,
                                ),
                              ),
                            ),
                          const Spacer(),
                          TextButton(
                            key: Key('apply_def_button_$index'),
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            ),
                            onPressed: () => _applyTextToAnswer(defText),
                            child: const Text('Wstaw definicję', style: TextStyle(fontSize: 11)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(def.definition, style: textTheme.bodySmall),
                    ],
                  ),
                );
              }),
            ],
          ],
        ],
      ),
    );
  }
}
