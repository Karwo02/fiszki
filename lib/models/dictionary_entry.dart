import 'package:flutter/foundation.dart';

/// Pojedyncza definicja słowa z opcjonalną częścią mowy i przykładem użycia.
@immutable
class DictionaryDefinition {
  const DictionaryDefinition({
    required this.definition,
    this.partOfSpeech,
    this.example,
  });

  /// Treść definicji (np. "The mental ability to recover quickly...").
  final String definition;

  /// Część mowy (np. "noun", "verb", "adjective").
  final String? partOfSpeech;

  /// Opcjonalny przykład użycia w zdaniu.
  final String? example;

  /// Tłumaczenie części mowy na język polski w celach prezentacyjnych.
  String get partOfSpeechPolish {
    if (partOfSpeech == null) return '';
    switch (partOfSpeech!.toLowerCase().trim()) {
      case 'noun':
        return 'rzeczownik';
      case 'verb':
        return 'czasownik';
      case 'adjective':
        return 'przymiotnik';
      case 'adverb':
        return 'przysłówek';
      case 'pronoun':
        return 'zaimek';
      case 'preposition':
        return 'przyimek';
      case 'conjunction':
        return 'spójnik';
      case 'interjection':
        return 'wykrzyknik';
      case 'exclamation':
        return 'wykrzyknik';
      default:
        return partOfSpeech!;
    }
  }

  /// Bezpieczne parsowanie pojedynczej definicji z obiektu JSON.
  factory DictionaryDefinition.fromJson(
    Map<String, dynamic> json, {
    String? partOfSpeech,
  }) {
    final defText = (json['definition'] as String?)?.trim() ?? '';
    final exText = (json['example'] as String?)?.trim();

    return DictionaryDefinition(
      definition: defText,
      partOfSpeech: partOfSpeech?.trim().isNotEmpty == true ? partOfSpeech!.trim() : null,
      example: exText != null && exText.isNotEmpty ? exText : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'definition': definition,
        if (partOfSpeech != null) 'partOfSpeech': partOfSpeech,
        if (example != null) 'example': example,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DictionaryDefinition &&
          runtimeType == other.runtimeType &&
          definition == other.definition &&
          partOfSpeech == other.partOfSpeech &&
          example == other.example;

  @override
  int get hashCode => Object.hash(definition, partOfSpeech, example);

  @override
  String toString() =>
      'DictionaryDefinition(def: "$definition", partOfSpeech: $partOfSpeech, example: $example)';
}

/// Wpis słownikowy zawierający wyszukiwane słowo oraz listę definicji.
@immutable
class DictionaryEntry {
  const DictionaryEntry({
    required this.word,
    required this.definitions,
  });

  /// Wyszukiwane słowo w języku angielskim.
  final String word;

  /// Lista wyodrębnionych definicji ze wszystkich znaczeń (meanings).
  final List<DictionaryDefinition> definitions;

  /// Bezpieczne tworzenie wpisu z pojedynczego obiektu słownikowego Free Dictionary API.
  factory DictionaryEntry.fromJson(Map<String, dynamic> json) {
    final wordText = (json['word'] as String?)?.trim() ?? '';
    final definitionsList = <DictionaryDefinition>[];

    final meaningsRaw = json['meanings'];
    if (meaningsRaw is List) {
      for (final meaning in meaningsRaw) {
        if (meaning is Map<String, dynamic>) {
          final pos = meaning['partOfSpeech'] as String?;
          final defsRaw = meaning['definitions'];
          if (defsRaw is List) {
            for (final d in defsRaw) {
              if (d is Map<String, dynamic>) {
                final parsedDef = DictionaryDefinition.fromJson(d, partOfSpeech: pos);
                if (parsedDef.definition.isNotEmpty) {
                  definitionsList.add(parsedDef);
                }
              }
            }
          }
        }
      }
    }

    return DictionaryEntry(
      word: wordText,
      definitions: List.unmodifiable(definitionsList),
    );
  }

  /// Parsowanie pełnej odpowiedzi API (która jest listą wpisów JSON).
  static List<DictionaryEntry> listFromApiResponse(dynamic decodedJson) {
    if (decodedJson is! List) return const [];
    final entries = <DictionaryEntry>[];
    for (final item in decodedJson) {
      if (item is Map<String, dynamic>) {
        final entry = DictionaryEntry.fromJson(item);
        if (entry.word.isNotEmpty || entry.definitions.isNotEmpty) {
          entries.add(entry);
        }
      }
    }
    return List.unmodifiable(entries);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DictionaryEntry &&
          runtimeType == other.runtimeType &&
          word == other.word &&
          listEquals(definitions, other.definitions);

  @override
  int get hashCode => Object.hash(word, Object.hashAll(definitions));

  @override
  String toString() =>
      'DictionaryEntry(word: "$word", count: ${definitions.length})';
}

