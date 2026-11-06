import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:flashlearn/models/dictionary_entry.dart';
import 'package:flashlearn/services/dictionary_service.dart';

void main() {
  group('DictionaryEntry & DictionaryDefinition – Parsowanie modeli', () {
    test('Poprawnie parsuje pełną strukturę odpowiedzi JSON z Free Dictionary API', () {
      const jsonSample = [
        {
          "word": "resilience",
          "meanings": [
            {
              "partOfSpeech": "noun",
              "definitions": [
                {
                  "definition": "The mental ability to recover quickly from depression.",
                  "example": "He showed great resilience."
                },
                {
                  "definition": "The physical property of material to deform elastically."
                }
              ]
            },
            {
              "partOfSpeech": "adjective",
              "definitions": [
                {
                  "definition": "Able to recoil or spring back into shape."
                }
              ]
            }
          ]
        }
      ];

      final entries = DictionaryEntry.listFromApiResponse(jsonSample);
      expect(entries.length, 1);
      final entry = entries.first;
      expect(entry.word, 'resilience');
      expect(entry.definitions.length, 3);

      final def1 = entry.definitions[0];
      expect(def1.definition, 'The mental ability to recover quickly from depression.');
      expect(def1.partOfSpeech, 'noun');
      expect(def1.partOfSpeechPolish, 'rzeczownik');
      expect(def1.example, 'He showed great resilience.');

      final def2 = entry.definitions[1];
      expect(def2.partOfSpeech, 'noun');
      expect(def2.partOfSpeechPolish, 'rzeczownik');
      expect(def2.example, isNull);

      final def3 = entry.definitions[2];
      expect(def3.partOfSpeech, 'adjective');
      expect(def3.partOfSpeechPolish, 'przymiotnik');
    });

    test('Jest odporny na brakujące pola opcjonalne i nieoczekiwane typy danych', () {
      final partialJson = [
        {
          "word": "test",
          "meanings": [
            {
              "partOfSpeech": null,
              "definitions": [
                {
                  "definition": "A procedure intended to establish the quality.",
                },
                {
                  "definition": null, // Pusta definicja powinna zostać pominięta
                }
              ]
            },
            "niepoprawny_element_zamiast_mapy"
          ]
        },
        null,
        123
      ];

      final entries = DictionaryEntry.listFromApiResponse(partialJson);
      expect(entries.length, 1);
      expect(entries.first.definitions.length, 1);
      expect(entries.first.definitions.first.definition,
          'A procedure intended to establish the quality.');
      expect(entries.first.definitions.first.partOfSpeech, isNull);
      expect(entries.first.definitions.first.example, isNull);
    });

    test('Pusta odpowiedź lub niepoprawny korzeń zwraca pustą listę', () {
      expect(DictionaryEntry.listFromApiResponse(null), isEmpty);
      expect(DictionaryEntry.listFromApiResponse({}), isEmpty);
      expect(DictionaryEntry.listFromApiResponse('string'), isEmpty);
    });
  });

  group('DictionaryService – Komunikacja sieciowa i obsługa błędów', () {
    test('Puste lub białe zapytanie rzuca DictionaryException(emptyQuery) bez wysyłania żądania', () async {
      final service = DictionaryService();
      expect(
        () => service.fetchDefinitions('   '),
        throwsA(isA<DictionaryException>().having(
          (e) => e.type,
          'type',
          DictionaryErrorType.emptyQuery,
        )),
      );
    });

    test('Kod 200: Poprawnie pobiera i dekoduje definicje ze słownika', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.path, '/api/v2/entries/en/apple');
        return http.Response(
          '''
          [
            {
              "word": "apple",
              "meanings": [
                {
                  "partOfSpeech": "noun",
                  "definitions": [
                    {
                      "definition": "A common, round fruit produced by the tree Malus domestica.",
                      "example": "She ate a red apple."
                    }
                  ]
                }
              ]
            }
          ]
          ''',
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = DictionaryService(client: mockClient);
      final definitions = await service.fetchDefinitions('Apple');

      expect(definitions.length, 1);
      expect(definitions.first.definition, contains('Malus domestica'));
      expect(definitions.first.partOfSpeechPolish, 'rzeczownik');
      expect(definitions.first.example, 'She ate a red apple.');
    });

    test('Kod 404: Nieznalezione słowo rzuca DictionaryException(notFound)', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          '''
          {
            "title": "No Definitions Found",
            "message": "Sorry pal, we couldn't find definitions for the word you were looking for."
          }
          ''',
          404,
          headers: {'content-type': 'application/json'},
        );
      });

      final service = DictionaryService(client: mockClient);

      expect(
        () => service.fetchDefinitions('xyzabc123notaword'),
        throwsA(isA<DictionaryException>()
            .having((e) => e.type, 'type', DictionaryErrorType.notFound)
            .having((e) => e.statusCode, 'statusCode', 404)
            .having((e) => e.message, 'message', contains('Nie znaleziono definicji'))),
      );
    });

    test('Kod 429: Przekroczenie limitu zapytań rzuca DictionaryException(rateLimit)', () async {
      final mockClient = MockClient((request) async {
        return http.Response('Too many requests', 429);
      });

      final service = DictionaryService(client: mockClient);

      expect(
        () => service.fetchDefinitions('resilience'),
        throwsA(isA<DictionaryException>()
            .having((e) => e.type, 'type', DictionaryErrorType.rateLimit)
            .having((e) => e.statusCode, 'statusCode', 429)
            .having((e) => e.message, 'message', contains('Przekroczono limit zapytań'))),
      );
    });

    test('Kod 500: Błąd serwera rzuca DictionaryException(serverError)', () async {
      final mockClient = MockClient((request) async {
        return http.Response('Internal Server Error', 500);
      });

      final service = DictionaryService(client: mockClient);

      expect(
        () => service.fetchDefinitions('resilience'),
        throwsA(isA<DictionaryException>()
            .having((e) => e.type, 'type', DictionaryErrorType.serverError)
            .having((e) => e.statusCode, 'statusCode', 500)
            .having((e) => e.message, 'message', contains('Serwer słownika jest chwilowo niedostępny'))),
      );
    });

    test('Przekroczenie limitu czasu rzuca DictionaryException(timeout)', () async {
      final mockClient = MockClient((request) async {
        await Future.delayed(const Duration(milliseconds: 50));
        return http.Response('[]', 200);
      });

      final service = DictionaryService(client: mockClient);

      expect(
        () => service.fetchDefinitions(
          'resilience',
          timeout: const Duration(milliseconds: 10),
        ),
        throwsA(isA<DictionaryException>()
            .having((e) => e.type, 'type', DictionaryErrorType.timeout)
            .having((e) => e.message, 'message', contains('Przekroczono czas oczekiwania'))),
      );
    });

    test('Brak internetu (SocketException) rzuca DictionaryException(noInternet)', () async {
      final mockClient = MockClient((request) async {
        throw const SocketException('No address associated with hostname');
      });

      final service = DictionaryService(client: mockClient);

      expect(
        () => service.fetchDefinitions('resilience'),
        throwsA(isA<DictionaryException>()
            .having((e) => e.type, 'type', DictionaryErrorType.noInternet)
            .having((e) => e.message, 'message', contains('Brak połączenia z internetem'))),
      );
    });

    test('Błąd wyszukiwania DNS (ClientException: Failed host lookup) rzuca DictionaryException(noInternet)', () async {
      final mockClient = MockClient((request) async {
        throw http.ClientException('Failed host lookup: api.dictionaryapi.dev');
      });

      final service = DictionaryService(client: mockClient);

      expect(
        () => service.fetchDefinitions('resilience'),
        throwsA(isA<DictionaryException>()
            .having((e) => e.type, 'type', DictionaryErrorType.noInternet)
            .having((e) => e.message, 'message', contains('Brak połączenia z internetem'))),
      );
    });

    test('Niepoprawny format JSON rzuca DictionaryException(invalidFormat)', () async {
      final mockClient = MockClient((request) async {
        return http.Response('To nie jest poprawny JSON <<<>>>', 200);
      });

      final service = DictionaryService(client: mockClient);

      expect(
        () => service.fetchDefinitions('resilience'),
        throwsA(isA<DictionaryException>()
            .having((e) => e.type, 'type', DictionaryErrorType.invalidFormat)
            .having((e) => e.message, 'message', contains('nieprawidłowy format JSON'))),
      );
    });
  });
}
