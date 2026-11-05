import 'package:flutter/material.dart';

import '../../../data/flashcard_provider.dart';
import '../../../models/flashcard_set.dart';
import 'set_detail_screen.dart';
import 'set_form_screen.dart';

/// Ekran „Zestawy” – kompletna lista wszystkich zestawów fiszek z wyszukiwaniem.
class SetsScreen extends StatefulWidget {
  const SetsScreen({super.key});

  @override
  State<SetsScreen> createState() => _SetsScreenState();
}

class _SetsScreenState extends State<SetsScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _selectedCategoryFilter = 'Wszystkie';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openSetDetail(FlashcardSet set) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SetDetailScreen(setId: set.id),
      ),
    );
  }

  void _openAddSetForm() {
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
    final allSets = store.sets;

    // Filtrowanie zestawów po nazwie/opisie oraz kategorii
    final filteredSets = allSets.where((set) {
      final matchesQuery = _searchQuery.isEmpty ||
          set.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          set.description.toLowerCase().contains(_searchQuery.toLowerCase());

      final matchesCategory = _selectedCategoryFilter == 'Wszystkie' ||
          set.category == _selectedCategoryFilter;

      return matchesQuery && matchesCategory;
    }).toList();

    return Scaffold(
      backgroundColor: colorScheme.surface,
      appBar: AppBar(
        title: const Text('Moje zestawy'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded),
            tooltip: 'Dodaj zestaw',
            onPressed: _openAddSetForm,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: Column(
        children: [
          // ── Pasek wyszukiwania ──────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
            child: TextField(
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val.trim()),
              decoration: InputDecoration(
                hintText: 'Szukaj zestawu po nazwie...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
              ),
            ),
          ),

          // ── Filtry kategorii ───────────────────────────────────────────
          SizedBox(
            height: 44,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              children: [
                'Wszystkie',
                ...FlashcardCategory.all,
              ].map((category) {
                final isSelected = _selectedCategoryFilter == category;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FilterChip(
                    label: Text(category),
                    selected: isSelected,
                    onSelected: (selected) {
                      setState(() {
                        _selectedCategoryFilter = selected ? category : 'Wszystkie';
                      });
                    },
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 8),

          // ── Pasek informacyjny liczby zestawów ─────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 6, 20, 8),
            child: Row(
              children: [
                Text(
                  'Zestawy (${filteredSets.length} z ${allSets.length})',
                  style: textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                Text(
                  'Łącznie: ${store.totalCards} fiszek',
                  style: textTheme.bodySmall?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),

          // ── Lista zestawów lub stan pusty ──────────────────────────────
          Expanded(
            child: _buildSetsContent(
              allSets: allSets,
              filteredSets: filteredSets,
              colorScheme: colorScheme,
              textTheme: textTheme,
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openAddSetForm,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nowy zestaw'),
      ),
    );
  }

  Widget _buildSetsContent({
    required List<FlashcardSet> allSets,
    required List<FlashcardSet> filteredSets,
    required ColorScheme colorScheme,
    required TextTheme textTheme,
  }) {
    if (allSets.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.collections_bookmark_outlined,
                size: 64,
                color: colorScheme.outlineVariant,
              ),
              const SizedBox(height: 16),
              Text(
                'Brak zestawów fiszek',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Nie utworzyłeś jeszcze żadnego zestawu. Kliknij przycisk poniżej, aby stworzyć swój pierwszy zestaw fiszek!',
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              FilledButton.icon(
                onPressed: _openAddSetForm,
                icon: const Icon(Icons.add_rounded),
                label: const Text('Dodaj pierwszy zestaw'),
              ),
            ],
          ),
        ),
      );
    }

    if (filteredSets.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.search_off_rounded,
                size: 56,
                color: colorScheme.outlineVariant,
              ),
              const SizedBox(height: 16),
              Text(
                'Brak wyników wyszukiwania',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'Nie znaleziono zestawów pasujących do kryteriów wyszukiwania.',
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () {
                  _searchController.clear();
                  setState(() {
                    _searchQuery = '';
                    _selectedCategoryFilter = 'Wszystkie';
                  });
                },
                icon: const Icon(Icons.filter_alt_off_rounded),
                label: const Text('Wyczyść filtry'),
              ),
            ],
          ),
        ),
      );
    }

    return ListView.separated(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 100),
      itemCount: filteredSets.length,
      separatorBuilder: (context, index) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final set = filteredSets[index];
        return _SetListTile(
          set: set,
          colorScheme: colorScheme,
          textTheme: textTheme,
          onTap: () => _openSetDetail(set),
        );
      },
    );
  }
}

class _SetListTile extends StatelessWidget {
  const _SetListTile({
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
      margin: EdgeInsets.zero,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              // Ikona zestawu w kolorze wyróżniającym
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: set.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(set.icon, color: set.color, size: 26),
              ),
              const SizedBox(width: 14),

              // Dane zestawu
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            set.name,
                            style: textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: colorScheme.onSurface,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            set.category,
                            style: textTheme.labelSmall?.copyWith(
                              fontSize: 10,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      set.description,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),

                    // Pasek postępu
                    Row(
                      children: [
                        Text(
                          '${set.totalCards} fiszek',
                          style: textTheme.bodyMedium?.copyWith(
                            color: colorScheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(width: 8),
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
              const SizedBox(width: 6),
              Icon(
                Icons.chevron_right_rounded,
                color: colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
