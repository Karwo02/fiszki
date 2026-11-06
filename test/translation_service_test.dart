import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:flashlearn/models/translation_result.dart';
import 'package:flashlearn/services/translation_service.dart';

void main() {
  group('TranslationResult – Parsowanie modeli MyMemory API', () {
    test('Poprawnie parsuje odpowiedź z głównym tłumaczeniem i alternatywami', () {
      final jsonSample = {
        "responseData": {
          "translatedText": "odporność",
          "match": 1
        },
        "responseStatus": 200,
        "matches": [
          {
            "translation": "odporność",
            "match": 1
          },
          {
            "translation": "sprężystość powrotna, ",
            "match": 0.99
          },
          {
            "translation": "odporność", // Duplikat do odfiltrowania
            "match": 0.98
          }
        ]
      };

      final result = TranslationResult.fromJson('resilience', jsonSample);
      expect(result.query, 'resilience');
      expect(result.primaryTranslation, 'odporność');
      expect(result.suggestions, contains('odporność'));
      expect(result.suggestions, contains('sprężystość powrotna'));
      expect(result.suggestions.length, 2);
    });

    test('Oczyszcza końcowe przecinki i ignoruje wpisy ostrzegawcze', () {
      final jsonSample = {
        "responseData": {
          "translatedText": "wiedza, "
        },
        "responseStatus": 200,
        "matches": [
          {
            "translation": "wiedza."
          },
          {
            "translation": "MYMEMORY WARNING: LIMIT REACHED"
          },
          {
            "translation": "znajomość"
          }
        ]
      };

      final result = TranslationResult.fromJson('knowledge', jsonSample);
      expect(result.primaryTranslation, 'wiedza');
      expect(result.suggestions, contains('wiedza'));
      expect(result.suggestions, contains('znajomość'));
      expect(result.suggestions.any((s) => s.contains('MYMEMORY')), isFalse);
    });
  });

  group('TranslationService – Komunikacja sieciowa i obsługa błędów', () {
    test('Puste zapytanie rzuca TranslationException(emptyQuery)', () async {
      final service = TranslationService();
      expect(
        () => service.translateEnToPl('   '),
        throwsA(isA<TranslationException>().having(
          (e) => e.type,
          'type',
          TranslationErrorType.emptyQuery,
        )),
      );
    });

    test('Kod 200: Poprawnie tłumaczy apple na polski', () async {
      final mockClient = MockClient((request) async {
        expect(request.url.queryParameters['q'], 'apple');
        expect(request.url.queryParameters['langpair'], 'en|pl');
        return http.Response(
          '''
          {
            "responseData": {
              "translatedText": "jabłko",
              "match": 0.99
            },
            "responseStatus": 200,
            "matches": [
              { "translation": "jabłko" },
              { "translation": "owoc jabłka" }
            ]
          }
          ''',
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final service = TranslationService(client: mockClient);
      final result = await service.translateEnToPl('apple');

      expect(result.primaryTranslation, 'jabłko');
      expect(result.suggestions.first, 'jabłko');
    });

    test('Wykrywa ostrzeżenie o limicie darmowych zapytań w ciele odpowiedzi', () async {
      final mockClient = MockClient((request) async {
        return http.Response(
          '''
          {
            "responseData": {
              "translatedText": "MYMEMORY WARNING: YOU USED ALL AVAILABLE FREE TRANSLATIONS FOR TODAY."
            },
            "responseStatus": 403
          }
          ''',
          200,
        );
      });

      final service = TranslationService(client: mockClient);

      expect(
        () => service.translateEnToPl('resilience'),
        throwsA(isA<TranslationException>()
            .having((e) => e.type, 'type', TranslationErrorType.rateLimit)
            .having((e) => e.message, 'message', contains('Osiągnięto'))),
      );
    });

    test('Kod 429 na poziomie HTTP rzuca TranslationException(rateLimit)', () async {
      final mockClient = MockClient((request) async {
        return http.Response('Too Many Requests', 429);
      });

      final service = TranslationService(client: mockClient);

      expect(
        () => service.translateEnToPl('resilience'),
        throwsA(isA<TranslationException>()
            .having((e) => e.type, 'type', TranslationErrorType.rateLimit)
            .having((e) => e.statusCode, 'statusCode', 429)),
      );
    });

    test('Błąd serwera 500 rzuca TranslationException(serverError)', () async {
      final mockClient = MockClient((request) async {
        return http.Response('Server Error', 500);
      });

      final service = TranslationService(client: mockClient);

      expect(
        () => service.translateEnToPl('resilience'),
        throwsA(isA<TranslationException>()
            .having((e) => e.type, 'type', TranslationErrorType.serverError)
            .having((e) => e.statusCode, 'statusCode', 500)),
      );
    });

    test('Timeout rzuca TranslationException(timeout)', () async {
      final mockClient = MockClient((request) async {
        await Future.delayed(const Duration(milliseconds: 50));
        return http.Response('{}', 200);
      });

      final service = TranslationService(client: mockClient);

      expect(
        () => service.translateEnToPl(
          'resilience',
          timeout: const Duration(milliseconds: 10),
        ),
        throwsA(isA<TranslationException>()
            .having((e) => e.type, 'type', TranslationErrorType.timeout)
            .having((e) => e.message, 'message', contains('Przekroczono czas oczekiwania'))),
      );
    });

    test('Brak internetu (SocketException) rzuca TranslationException(noInternet)', () async {
      final mockClient = MockClient((request) async {
        throw const SocketException('No address associated with hostname');
      });

      final service = TranslationService(client: mockClient);

      expect(
        () => service.translateEnToPl('resilience'),
        throwsA(isA<TranslationException>()
            .having((e) => e.type, 'type', TranslationErrorType.noInternet)
            .having((e) => e.message, 'message', contains('Brak połączenia z internetem'))),
      );
    });

    test('Błąd wyszukiwania DNS (ClientException: Failed host lookup) rzuca TranslationException(noInternet)', () async {
      final mockClient = MockClient((request) async {
        throw http.ClientException('Failed host lookup: api.mymemory.translated.net');
      });

      final service = TranslationService(client: mockClient);

      expect(
        () => service.translateEnToPl('resilience'),
        throwsA(isA<TranslationException>()
            .having((e) => e.type, 'type', TranslationErrorType.noInternet)),
      );
    });

    test('Niepoprawny format JSON rzuca TranslationException(invalidFormat)', () async {
      final mockClient = MockClient((request) async {
        return http.Response('To nie jest poprawny JSON', 200);
      });

      final service = TranslationService(client: mockClient);

      expect(
        () => service.translateEnToPl('resilience'),
        throwsA(isA<TranslationException>()
            .having((e) => e.type, 'type', TranslationErrorType.invalidFormat)),
      );
    });
  });
}
