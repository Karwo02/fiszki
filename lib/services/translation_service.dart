import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../models/translation_result.dart';

/// Typy błędów obsługiwanych przez usługę tłumaczenia.
enum TranslationErrorType {
  noInternet,
  timeout,
  notFound,
  rateLimit,
  serverError,
  invalidFormat,
  emptyQuery,
  unknown,
}

/// Dedykowany wyjątek usługi tłumaczącej z przyjaznym komunikatem w języku polskim.
class TranslationException implements Exception {
  const TranslationException({
    required this.message,
    required this.type,
    this.statusCode,
    this.canRetry = true,
  });

  /// Przyjazny komunikat błędu dla użytkownika (w języku polskim).
  final String message;

  /// Typ błędu ułatwiający decyzje w logice UI.
  final TranslationErrorType type;

  /// Opcjonalny kod odpowiedzi HTTP lub kod responseStatus z JSON.
  final int? statusCode;

  /// Informacja, czy użytkownik ma sens ponowić próbę.
  final bool canRetry;

  @override
  String toString() => message;
}

/// Usługa komunikująca się z MyMemory Translation API (https://api.mymemory.translated.net/).
///
/// Odpowiada za asynchroniczne tłumaczenie angielskich słów na język polski,
/// walidację zapytań, kodowanie parametrów URL, obsługę timeoutów (10 s)
/// oraz tłumaczenie błędów sieciowych i limitów API na [TranslationException].
class TranslationService {
  TranslationService({http.Client? client}) : _injectedClient = client;

  final http.Client? _injectedClient;

  /// Domyślny limit czasu oczekiwania na odpowiedź serwera.
  static const Duration defaultTimeout = Duration(seconds: 10);

  /// Bazowy host API MyMemory.
  static const String apiHost = 'api.mymemory.translated.net';

  /// Ścieżka endpointu tłumaczenia.
  static const String apiPath = '/get';

  /// Tłumaczy podane angielskie słowo lub frazę na język polski.
  ///
  /// Zwraca [TranslationResult] z głównym tłumaczeniem i propozycjami.
  /// W przypadku problemów sieciowych rzuca [TranslationException].
  Future<TranslationResult> translateEnToPl(
    String rawWord, {
    http.Client? customClient,
    Duration timeout = defaultTimeout,
  }) async {
    final cleanWord = rawWord.trim();

    if (cleanWord.isEmpty) {
      throw const TranslationException(
        message: 'Wpisz angielskie słowo lub frazę do przetłumaczenia.',
        type: TranslationErrorType.emptyQuery,
        canRetry: false,
      );
    }

    final client = customClient ?? _injectedClient ?? http.Client();
    final shouldCloseClient = customClient == null && _injectedClient == null;

    final uri = Uri.https(
      apiHost,
      apiPath,
      {
        'q': cleanWord,
        'langpair': 'en|pl',
      },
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
      throw const TranslationException(
        message: 'Przekroczono czas oczekiwania na odpowiedź usługi tłumaczącej (10 s). '
            'Sprawdź stabilność połączenia i spróbuj ponownie.',
        type: TranslationErrorType.timeout,
        canRetry: true,
      );
    } on SocketException {
      throw const TranslationException(
        message: 'Brak połączenia z internetem. '
            'Upewnij się, że masz włączone Wi-Fi lub transmisję danych.',
        type: TranslationErrorType.noInternet,
        canRetry: true,
      );
    } on http.ClientException catch (e) {
      final errorMsg = e.message.toLowerCase();
      if (errorMsg.contains('host lookup') ||
          errorMsg.contains('connection failed') ||
          errorMsg.contains('failed to connect') ||
          errorMsg.contains('network') ||
          errorMsg.contains('socket')) {
        throw const TranslationException(
          message: 'Brak połączenia z internetem lub błąd sieci. '
              'Sprawdź połączenie i spróbuj ponownie.',
          type: TranslationErrorType.noInternet,
          canRetry: true,
        );
      }
      throw TranslationException(
        message: 'Błąd klienta sieciowego podczas tłumaczenia: ${e.message}',
        type: TranslationErrorType.unknown,
        canRetry: true,
      );
    } on FormatException {
      throw const TranslationException(
        message: 'Otrzymano niepoprawny format danych z usługi tłumaczącej.',
        type: TranslationErrorType.invalidFormat,
        canRetry: true,
      );
    } on TranslationException {
      rethrow;
    } catch (e) {
      throw TranslationException(
        message: 'Wystąpił nieoczekiwany błąd podczas tłumaczenia: $e',
        type: TranslationErrorType.unknown,
        canRetry: true,
      );
    } finally {
      if (shouldCloseClient) {
        client.close();
      }
    }
  }

  /// Przetwarza odpowiedź HTTP z MyMemory API.
  TranslationResult _handleResponse(http.Response response, String query) {
    final httpStatus = response.statusCode;

    // Obsługa kodów błędów na poziomie protokołu HTTP
    if (httpStatus == 429) {
      throw const TranslationException(
        message: 'Przekroczono limit zapytań do serwera tłumaczeń. '
            'Odczekaj krótką chwilę lub wpisz odpowiedź ręcznie.',
        type: TranslationErrorType.rateLimit,
        statusCode: 429,
        canRetry: true,
      );
    }

    if (httpStatus >= 500 && httpStatus <= 599) {
      throw TranslationException(
        message: 'Serwer tłumaczeń jest chwilowo niedostępny (błąd HTTP $httpStatus). '
            'Spróbuj ponownie za chwilę.',
        type: TranslationErrorType.serverError,
        statusCode: httpStatus,
        canRetry: true,
      );
    }

    if (httpStatus != 200) {
      throw TranslationException(
        message: 'Serwer tłumaczeń zwrócił nieoczekiwany kod błędu ($httpStatus).',
        type: TranslationErrorType.unknown,
        statusCode: httpStatus,
        canRetry: true,
      );
    }

    // Dekodowanie ciała JSON
    dynamic decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw const TranslationException(
        message: 'Odpowiedź serwera tłumaczeń zawiera nieprawidłowy format JSON.',
        type: TranslationErrorType.invalidFormat,
        statusCode: 200,
        canRetry: true,
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw const TranslationException(
        message: 'Otrzymano nieoczekiwaną strukturę danych z serwera tłumaczeń.',
        type: TranslationErrorType.invalidFormat,
        statusCode: 200,
        canRetry: true,
      );
    }

    // Sprawdzenie statusu logicznego MyMemory (pole responseStatus)
    final apiStatus = decoded['responseStatus'];
    if (apiStatus is int && (apiStatus == 403 || apiStatus == 429)) {
      throw TranslationException(
        message: 'Osiągnięto dzienny limit darmowych tłumaczeń MyMemory API. '
            'Możesz wpisać polskie tłumaczenie ręcznie.',
        type: TranslationErrorType.rateLimit,
        statusCode: apiStatus,
        canRetry: false,
      );
    }

    final responseData = decoded['responseData'];
    String translatedText = '';
    if (responseData is Map<String, dynamic>) {
      translatedText = (responseData['translatedText'] as String?)?.trim() ?? '';
    }

    // Sprawdzenie czy w tekście nie zwrócono ostrzeżenia o limitach
    final upperText = translatedText.toUpperCase();
    if (upperText.contains('MYMEMORY WARNING') ||
        upperText.contains('QUOTA EXCEEDED') ||
        upperText.contains('LIMIT REACHED')) {
      throw const TranslationException(
        message: 'Osiągnięto limit darmowych zapytań MyMemory API na dziś. '
            'Wpisz polskie znaczenie ręcznie w polu odpowiedzi.',
        type: TranslationErrorType.rateLimit,
        canRetry: false,
      );
    }

    final result = TranslationResult.fromJson(query, decoded);

    if (result.primaryTranslation.isEmpty && result.suggestions.isEmpty) {
      throw TranslationException(
        message: 'Nie znaleziono polskiego tłumaczenia dla „$query”. '
            'Możesz wpisać własną odpowiedź ręcznie.',
        type: TranslationErrorType.notFound,
        canRetry: false,
      );
    }

    return result;
  }
}

