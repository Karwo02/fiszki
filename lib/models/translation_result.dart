import 'package:flutter/foundation.dart';

/// Wynik tłumaczenia słowa lub frazy z języka angielskiego na polski (MyMemory API).
@immutable
class TranslationResult {
  const TranslationResult({
    required this.query,
    required this.primaryTranslation,
    required this.suggestions,
  });

  /// Wyszukiwane słowo lub fraza po angielsku.
  final String query;

  /// Główne tłumaczenie zwrócone przez usługę tłumaczącą.
  final String primaryTranslation;

  /// Lista unikalnych, krótkich propozycji tłumaczenia (do 3 opcji).
  final List<String> suggestions;

  /// Bezpieczne parsowanie odpowiedzi z MyMemory Translation API.
  factory TranslationResult.fromJson(String query, Map<String, dynamic> json) {
    final responseData = json['responseData'];
    String rawPrimary = '';

    if (responseData is Map<String, dynamic>) {
      rawPrimary = (responseData['translatedText'] as String?)?.trim() ?? '';
    }

    final cleanedPrimary = _cleanTranslation(rawPrimary);
    final suggestionsSet = <String>{};

    if (cleanedPrimary.isNotEmpty) {
      suggestionsSet.add(cleanedPrimary);
    }

    // Wyciągamy alternatywne dopasowania z tablicy "matches"
    final matchesRaw = json['matches'];
    if (matchesRaw is List) {
      for (final item in matchesRaw) {
        if (item is Map<String, dynamic>) {
          final trans = (item['translation'] as String?)?.trim() ?? '';
          final cleaned = _cleanTranslation(trans);

          if (cleaned.isNotEmpty &&
              !_isWarningText(cleaned) &&
              !_containsCaseInsensitive(suggestionsSet, cleaned)) {
            suggestionsSet.add(cleaned);
          }

          if (suggestionsSet.length >= 3) break;
        }
      }
    }

    final finalSuggestions = suggestionsSet.isEmpty && cleanedPrimary.isNotEmpty
        ? [cleanedPrimary]
        : suggestionsSet.take(3).toList();

    return TranslationResult(
      query: query.trim(),
      primaryTranslation: cleanedPrimary.isNotEmpty
          ? cleanedPrimary
          : (finalSuggestions.isNotEmpty ? finalSuggestions.first : ''),
      suggestions: List.unmodifiable(finalSuggestions),
    );
  }

  static bool _containsCaseInsensitive(Iterable<String> list, String text) {
    final lower = text.toLowerCase();
    for (final item in list) {
      if (item.toLowerCase() == lower) return true;
    }
    return false;
  }

  static bool _isWarningText(String text) {
    final upper = text.toUpperCase();
    return upper.contains('MYMEMORY WARNING') ||
        upper.contains('QUOTA EXCEEDED') ||
        upper.contains('LIMIT REACHED');
  }

  /// Czyści tłumaczenie z nadmiarowych przecinków na końcu i znaków formatujących.
  static String _cleanTranslation(String text) {
    var cleaned = text.trim();
    // Usunięcie kończących przecinków, kropek i spacji
    while (cleaned.endsWith(',') || cleaned.endsWith('.') || cleaned.endsWith(';')) {
      cleaned = cleaned.substring(0, cleaned.length - 1).trim();
    }
    return cleaned;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TranslationResult &&
          runtimeType == other.runtimeType &&
          query == other.query &&
          primaryTranslation == other.primaryTranslation &&
          listEquals(suggestions, other.suggestions);

  @override
  int get hashCode => Object.hash(query, primaryTranslation, Object.hashAll(suggestions));

  @override
  String toString() =>
      'TranslationResult(query: "$query", primary: "$primaryTranslation", suggestions: $suggestions)';
}

