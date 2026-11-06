import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/dictionary_entry.dart';

/// Typy błędów obsługiwanych przez usługę słownika.
enum DictionaryErrorType {
  noInternet,
  timeout,
  notFound,
  rateLimit,
  serverError,
  invalidFormat,
  emptyQuery,
  unknown,
}

/// Dedykowany wyjątek słownika z przyjaznym komunikatem w języku polskim.
class DictionaryException implements Exception {
  const DictionaryException({
    required this.message,
    required this.type,
    this.statusCode,
    this.canRetry = true,
  });

  /// Przyjazny komunikat błędu dla użytkownika (w języku polskim).
  final String message;

  /// Typ błędu ułatwiający decyzje w logice UI.
  final DictionaryErrorType type;

  /// Opcjonalny kod odpowiedzi HTTP.
  final int? statusCode;

  /// Informacja, czy użytkownik ma sens ponowić próbę.
  final bool canRetry;

  @override
  String toString() => message;
}

/// Usługa komunikująca się z publicznym Free Dictionary API (https://dictionaryapi.dev/).
///
/// Odpowiada za wysyłanie żądań HTTP GET, walidację zapytań, kodowanie URL,
/// obsługę timeoutów, parsowanie odpowiedzi JSON oraz tłumaczenie błędów
/// sieciowych i protokołu HTTP na ustrukturyzowane wyjątki [DictionaryException].
class DictionaryService {
  DictionaryService({http.Client? client}) : _injectedClient = client;

  final http.Client? _injectedClient;

  /// Domyślny limit czasu oczekiwania na odpowiedź serwera.
  static const Duration defaultTimeout = Duration(seconds: 10);

  /// Bazowy host API.
  static const String apiHost = 'api.dictionaryapi.dev';

  /// Ścieżka bazowa dla zapytań w języku angielskim.
  static const String apiBasePath = '/api/v2/entries/en';

  /// Pobiera listę definicji dla podanego słowa w języku angielskim.
  ///
  /// Może rzucić [DictionaryException] w przypadku braku połączenia,
  /// braku słowa w bazie, błędu serwera, przekroczenia czasu lub
  /// niepoprawnego formatu odpowiedzi.
  Future<List<DictionaryDefinition>> fetchDefinitions(
    String rawWord, {
    http.Client? customClient,
    Duration timeout = defaultTimeout,
  }) async {
    final cleanWord = rawWord.trim().toLowerCase();

    if (cleanWord.isEmpty) {
      throw const DictionaryException(
        message: 'Wpisz słowo w języku angielskim, aby pobrać definicję.',
        type: DictionaryErrorType.emptyQuery,
        canRetry: false,
      );
    }

    final client = customClient ?? _injectedClient ?? http.Client();
    final shouldCloseClient = customClient == null && _injectedClient == null;

    final uri = Uri.https(
      apiHost,
      '$apiBasePath/${Uri.encodeComponent(cleanWord)}',
    );

    try {
      final response = await client.get(
        uri,
        headers: {
          'Accept': 'application/json',
          'User-Agent': 'FlashLearn-Mobile-App/1.0',
        },
      ).timeout(timeout);

      return _handleResponse(response, cleanWord);
    } on TimeoutException {
      throw const DictionaryException(
        message: 'Przekroczono czas oczekiwania na odpowiedź słownika (10 s). '
            'Sprawdź stabilność połączenia i spróbuj ponownie.',
        type: DictionaryErrorType.timeout,
        canRetry: true,
      );
    } on SocketException {
      throw const DictionaryException(
        message: 'Brak połączenia z internetem. '
            'Upewnij się, że masz włączone Wi-Fi lub transmisję danych.',
        type: DictionaryErrorType.noInternet,
        canRetry: true,
      );
    } on http.ClientException catch (e) {
      // http.ClientException często pakuje błędy DNS (np. Failed host lookup)
      final errorMsg = e.message.toLowerCase();
      if (errorMsg.contains('host lookup') ||
          errorMsg.contains('connection failed') ||
          errorMsg.contains('failed to connect') ||
          errorMsg.contains('network') ||
          errorMsg.contains('socket')) {
        throw const DictionaryException(
          message: 'Brak połączenia z internetem lub błąd sieci. '
              'Sprawdź połączenie i spróbuj ponownie.',
          type: DictionaryErrorType.noInternet,
          canRetry: true,
        );
      }
      throw DictionaryException(
        message: 'Błąd klienta sieciowego: ${e.message}',
        type: DictionaryErrorType.unknown,
        canRetry: true,
      );
    } on FormatException {
      throw const DictionaryException(
        message: 'Otrzymano niepoprawny format danych ze słownika.',
        type: DictionaryErrorType.invalidFormat,
        canRetry: true,
      );
    } on DictionaryException {
      rethrow;
    } catch (e) {
      throw DictionaryException(
        message: 'Wystąpił nieoczekiwany błąd podczas pobierania definicji: $e',
        type: DictionaryErrorType.unknown,
        canRetry: true,
      );
    } finally {
      if (shouldCloseClient) {
        client.close();
      }
    }
  }

  /// Przetwarza odpowiedź HTTP i wyodrębnia definicje.
  List<DictionaryDefinition> _handleResponse(
    http.Response response,
    String searchedWord,
  ) {
    final statusCode = response.statusCode;

    // Kod 200 - sukces
    if (statusCode == 200) {
      try {
        final decoded = jsonDecode(response.body);
        final entries = DictionaryEntry.listFromApiResponse(decoded);
        final allDefs = <DictionaryDefinition>[];
        for (final entry in entries) {
          allDefs.addAll(entry.definitions);
        }

        if (allDefs.isEmpty) {
          throw DictionaryException(
            message: 'Słownik nie zawiera szczegółowych definicji dla słowa „$searchedWord”.',
            type: DictionaryErrorType.notFound,
            statusCode: 200,
            canRetry: false,
          );
        }

        return List.unmodifiable(allDefs);
      } on FormatException {
        throw const DictionaryException(
          message: 'Odpowiedź serwera zawiera nieprawidłowy format JSON.',
          type: DictionaryErrorType.invalidFormat,
          statusCode: 200,
          canRetry: true,
        );
      }
    }

    // Kod 404 - brak słowa
    if (statusCode == 404) {
      String notFoundDetail = 'Nie znaleziono definicji dla słowa „$searchedWord”.';
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic> && decoded['message'] is String) {
          // Możemy zachować informację lub dać ładny polski komunikat
          notFoundDetail = 'Nie znaleziono definicji dla słowa „$searchedWord”. '
              'Upewnij się, że pisownia w języku angielskim jest poprawna.';
        }
      } catch (_) {
        // Ignorujemy błędy parsowania ciała błędu 404
      }

      throw DictionaryException(
        message: notFoundDetail,
        type: DictionaryErrorType.notFound,
        statusCode: 404,
        canRetry: false,
      );
    }

    // Kod 429 - przekroczenie limitu zapytań
    if (statusCode == 429) {
      throw const DictionaryException(
        message: 'Przekroczono limit zapytań do słownika. '
            'Odczekaj krótką chwilę i spróbuj ponownie.',
        type: DictionaryErrorType.rateLimit,
        statusCode: 429,
        canRetry: true,
      );
    }

    // Kody 500-599 - błędy serwera
    if (statusCode >= 500 && statusCode <= 599) {
      throw DictionaryException(
        message: 'Serwer słownika jest chwilowo niedostępny (błąd HTTP $statusCode). '
            'Spróbuj ponownie za chwilę.',
        type: DictionaryErrorType.serverError,
        statusCode: statusCode,
        canRetry: true,
      );
    }

    // Inne kody odpowiedzi
    throw DictionaryException(
      message: 'Serwer słownika zwrócił nieoczekiwany kod błędu ($statusCode).',
      type: DictionaryErrorType.unknown,
      statusCode: statusCode,
      canRetry: true,
    );
  }
}

