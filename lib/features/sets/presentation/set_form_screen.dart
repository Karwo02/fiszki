import 'package:flutter/material.dart';

import '../../../core/constants/app_constants.dart';
import '../../../data/flashcard_provider.dart';
import '../../../models/flashcard_set.dart';

/// Formularz tworzenia lub edycji zestawu fiszek.
class SetFormScreen extends StatefulWidget {
  const SetFormScreen({
    super.key,
    this.setToEdit,
  });

  /// Jeśli podano, formularz działa w trybie edycji istniejącego zestawu.
  final FlashcardSet? setToEdit;

  @override
  State<SetFormScreen> createState() => _SetFormScreenState();
}

class _SetFormScreenState extends State<SetFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _descriptionController;

  late String _selectedCategory;
  late Color _selectedColor;
  late IconData _selectedIcon;

  bool get _isEditing => widget.setToEdit != null;

  static const List<Color> _availableColors = [
    Color(0xFF4F46E5), // Indygo
    Color(0xFF059669), // Szmaragdowy
    Color(0xFFDC2626), // Czerwony
    Color(0xFF7C3AED), // Fioletowy
    Color(0xFF0891B2), // Morski
    Color(0xFFEA580C), // Pomarańczowy
    Color(0xFFDB2777), // Różowy
    Color(0xFF2563EB), // Klasyczny niebieski
  ];

  static const List<IconData> _availableIcons = [
    Icons.translate_rounded,
    Icons.functions_rounded,
    Icons.history_edu_rounded,
    Icons.code_rounded,
    Icons.public_rounded,
    Icons.school_rounded,
    Icons.lightbulb_rounded,
    Icons.collections_bookmark_rounded,
  ];

  @override
  void initState() {
    super.initState();
    final set = widget.setToEdit;
    _nameController = TextEditingController(text: set?.name ?? '');
    _descriptionController =
        TextEditingController(text: set?.description ?? '');
    _selectedCategory = set?.category ?? FlashcardCategory.languages;
    _selectedColor = set?.color ?? _availableColors.first;
    _selectedIcon = set?.icon ?? _availableIcons.first;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _saveSet() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    final store = FlashcardProvider.of(context);
    final name = _nameController.text.trim();
    final description = _descriptionController.text.trim();

    try {
      if (_isEditing) {
        final updated = widget.setToEdit!.copyWith(
          name: name,
          description: description,
          category: _selectedCategory,
          color: _selectedColor,
          icon: _selectedIcon,
        );
        await store.updateSet(updated);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Zestaw „$name” został zaktualizowany.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      } else {
        final newSet = FlashcardSet(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          name: name,
          description: description.isEmpty ? 'Brak opisu zestawu.' : description,
          category: _selectedCategory,
          color: _selectedColor,
          icon: _selectedIcon,
        );
        await store.addSet(newSet);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Zestaw „$name” został pomyślnie utworzony.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }

      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Nie udało się zapisać zestawu: $e'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Usuń zestaw'),
        content: Text(
          'Czy na pewno chcesz usunąć zestaw „${widget.setToEdit!.name}”?\n\n'
          'Wszystkie fiszki (${widget.setToEdit!.totalCards}) zostaną bezpowrotnie usunięte.',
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
        await store.deleteSet(widget.setToEdit!.id);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Zestaw „${widget.setToEdit!.name}” został usunięty.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        Navigator.of(context).pop(); // Zamknij formularz edycji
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

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: Text(_isEditing ? 'Edytuj zestaw' : 'Nowy zestaw'),
        actions: [
          if (_isEditing)
            IconButton(
              icon: Icon(Icons.delete_outline_rounded, color: colorScheme.error),
              tooltip: 'Usuń zestaw',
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
              // ── Podgląd ikony i koloru ─────────────────────────────────
              Center(
                child: Container(
                  width: 76,
                  height: 76,
                  decoration: BoxDecoration(
                    color: _selectedColor.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: _selectedColor.withValues(alpha: 0.35),
                      width: 2,
                    ),
                  ),
                  child: Icon(
                    _selectedIcon,
                    color: _selectedColor,
                    size: 40,
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // ── Pole: Nazwa ───────────────────────────────────────────
              Text(
                'Nazwa zestawu',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _nameController,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'np. Hiszpański – Poziom A1',
                  prefixIcon: Icon(Icons.title_rounded),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nazwa zestawu jest wymagana.';
                  }
                  if (value.trim().length < 3) {
                    return 'Nazwa musi mieć co najmniej 3 znaki.';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 20),

              // ── Pole: Opis ────────────────────────────────────────────
              Text(
                'Opis zestawu (opcjonalny)',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              TextFormField(
                controller: _descriptionController,
                maxLines: 3,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(
                  hintText: 'Krótki opis zawartości zestawu fiszek...',
                  prefixIcon: Padding(
                    padding: EdgeInsets.only(bottom: 40),
                    child: Icon(Icons.description_rounded),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // ── Kategoria ─────────────────────────────────────────────
              Text(
                'Kategoria tematyczna',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: FlashcardCategory.all.map((category) {
                  final isSelected = _selectedCategory == category;
                  return ChoiceChip(
                    label: Text(category),
                    selected: isSelected,
                    onSelected: (selected) {
                      if (selected) {
                        setState(() => _selectedCategory = category);
                      }
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),

              // ── Wybór koloru ──────────────────────────────────────────
              Text(
                'Kolor wyróżniający',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 48,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _availableColors.length,
                  separatorBuilder: (context, index) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final color = _availableColors[index];
                    final isSelected = _selectedColor == color;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedColor = color),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                          border: isSelected
                              ? Border.all(color: colorScheme.onSurface, width: 3)
                              : null,
                          boxShadow: [
                            BoxShadow(
                              color: color.withValues(alpha: 0.3),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: isSelected
                            ? const Icon(Icons.check_rounded,
                                color: Colors.white, size: 22)
                            : null,
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 24),

              // ── Wybór ikony ───────────────────────────────────────────
              Text(
                'Ikona zestawu',
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 52,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _availableIcons.length,
                  separatorBuilder: (context, index) => const SizedBox(width: 12),
                  itemBuilder: (context, index) {
                    final icon = _availableIcons[index];
                    final isSelected = _selectedIcon == icon;
                    return GestureDetector(
                      onTap: () => setState(() => _selectedIcon = icon),
                      child: Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? _selectedColor
                              : colorScheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          icon,
                          color: isSelected ? Colors.white : colorScheme.onSurface,
                          size: 24,
                        ),
                      ),
                    );
                  },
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
              onPressed: _saveSet,
              icon: const Icon(Icons.check_rounded),
              label: Text(_isEditing ? 'Zapisz zmiany' : 'Utwórz zestaw'),
            ),
          ),
        ),
      ),
    );
  }
}

