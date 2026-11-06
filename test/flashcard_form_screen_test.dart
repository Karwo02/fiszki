import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'package:flashlearn/core/theme/app_theme.dart';
import 'package:flashlearn/data/flashcard_provider.dart';
import 'package:flashlearn/data/flashcard_store.dart';
import 'package:flashlearn/features/sets/presentation/flashcard_form_screen.dart';
import 'package:flashlearn/services/dictionary_service.dart';
import 'package:flashlearn/services/translation_service.dart';

Widget _buildTestableForm({
  TranslationService? translationService,
  DictionaryService? dictionaryService,
}) {
  final store = FlashcardStore();
  return FlashcardProvider(
    store: store,
    child: MaterialApp(
      theme: AppTheme.lightTheme,
      home: FlashcardFormScreen(
        setId: 'set-1',
        translationService: translationService,
        dictionaryService: dictionaryService,
      ),
    ),
  );
}

void main() {
  group('FlashcardFormScreen – Tłumaczenie EN ➔ PL (MyMemory API)', () {
    testWidgets('1. Wyświetla sekcję tłumacza z dedykowanym polem słowa i przyciskiem', (tester) async {
      await tester.pumpWidget(_buildTestableForm());
      await tester.pumpAndSettle();

      expect(find.text('Tłumacz angielsko-polski (MyMemory API)'), findsOneWidget);
      expect(find.byKey(const Key('translate_word_field')), findsOneWidget);
      expect(find.byKey(const Key('translate_button')), findsOneWidget);
      expect(find.text('Przetłumacz na polski'), findsOneWidget);
    });

    testWidgets('2. Próba tłumaczenia bez wpisania słowa pokazuje ostrzegawczy SnackBar', (tester) async {
      await tester.pumpWidget(_buildTestableForm());
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('translate_button')));
      await tester.pump();

      expect(
        find.text('Wpisz angielskie słowo do przetłumaczenia.'),
        findsOneWidget,
      );
    });

    testWidgets('3. Pobiera krótkie polskie tłumaczenie i wstawia je do pola odpowiedzi', (tester) async {
      final mockClient = MockClient((request) async {
        expect(request.url.queryParameters['q'], 'resilience');
        expect(request.url.queryParameters['langpair'], 'en|pl');
        return http.Response(
          '''
          {
            "responseData": {
              "translatedText": "odporność",
              "match": 1
            },
            "responseStatus": 200,
            "matches": [
              { "translation": "odporność" },
              { "translation": "sprężystość" }
            ]
          }
          ''',
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final translationService = TranslationService(client: mockClient);

      await tester.pumpWidget(_buildTestableForm(translationService: translationService));
      await tester.pumpAndSettle();

      // Wpisujemy słowo do przetłumaczenia
      await tester.enterText(
        find.byKey(const Key('translate_word_field')),
        'resilience',
      );
      await tester.pumpAndSettle();

      // Klikamy „Przetłumacz na polski”
      await tester.tap(find.byKey(const Key('translate_button')));
      await tester.pumpAndSettle();

      // Weryfikacja wyświetlonych propozycji
      expect(find.text('Tłumaczenie dla „resilience”:'), findsOneWidget);
      expect(find.text('odporność'), findsOneWidget);
      expect(find.text('sprężystość'), findsOneWidget);

      // Klikamy „Wstaw” przy pierwszej propozycji
      await tester.ensureVisible(find.byKey(const Key('apply_translation_button_0')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('apply_translation_button_0')));
      await tester.pumpAndSettle();

      // Sprawdzenie zawartości pola odpowiedzi
      final answerField = tester.widget<TextFormField>(
        find.byKey(const Key('flashcard_answer_field')),
      );
      expect(answerField.controller?.text, 'odporność');
      expect(find.text('Wstawiono propozycję do pola odpowiedzi.'), findsOneWidget);
    });

    testWidgets('4. Obsługuje błąd braku internetu i umożliwia ponowienie próby', (tester) async {
      int calls = 0;
      final mockClient = MockClient((request) async {
        calls++;
        if (calls == 1) {
          throw http.ClientException('Failed host lookup: api.mymemory.translated.net');
        }
        return http.Response(
          '''
          {
            "responseData": { "translatedText": "wiedza" },
            "responseStatus": 200,
            "matches": [{ "translation": "wiedza" }]
          }
          ''',
          200,
        );
      });

      final translationService = TranslationService(client: mockClient);

      await tester.pumpWidget(_buildTestableForm(translationService: translationService));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('translate_word_field')),
        'knowledge',
      );
      await tester.pumpAndSettle();

      // 1. Próba - błąd
      await tester.tap(find.byKey(const Key('translate_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('translation_error_text')), findsOneWidget);
      expect(find.textContaining('Brak połączenia z internetem'), findsOneWidget);
      expect(find.byKey(const Key('translation_retry_button')), findsOneWidget);

      // 2. Ponowienie próby
      await tester.tap(find.byKey(const Key('translation_retry_button')));
      await tester.pumpAndSettle();

      expect(calls, 2);
      expect(find.text('wiedza'), findsOneWidget);
      expect(find.byKey(const Key('translation_error_text')), findsNothing);
    });

    testWidgets('5. Przy niepustym polu odpowiedzi pyta o potwierdzenie zastąpienia tekstu', (tester) async {
      final mockClient = MockClient((request) async {
        return http.Response(
          '''
          {
            "responseData": { "translatedText": "jabłko" },
            "responseStatus": 200,
            "matches": [
              { "translation": "jabłko" }
            ]
          }
          ''',
          200,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      });

      final translationService = TranslationService(client: mockClient);

      await tester.pumpWidget(_buildTestableForm(translationService: translationService));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('translate_word_field')),
        'apple',
      );
      await tester.enterText(
        find.byKey(const Key('flashcard_answer_field')),
        'Własny wpis użytkownika',
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('translate_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('translate_button')));
      await tester.pumpAndSettle();

      // Klikamy wstawienie
      await tester.ensureVisible(find.byKey(const Key('apply_translation_button_0')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('apply_translation_button_0')));
      await tester.pumpAndSettle();

      // Sprawdzenie dialogu
      expect(find.text('Zastąpić odpowiedź?'), findsOneWidget);

      // Anulujemy
      await tester.tap(find.text('Anuluj'));
      await tester.pumpAndSettle();

      var answerField = tester.widget<TextFormField>(
        find.byKey(const Key('flashcard_answer_field')),
      );
      expect(answerField.controller?.text, 'Własny wpis użytkownika');

      // Zastępujemy
      await tester.ensureVisible(find.byKey(const Key('apply_translation_button_0')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('apply_translation_button_0')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Zastąp'));
      await tester.pumpAndSettle();

      answerField = tester.widget<TextFormField>(
        find.byKey(const Key('flashcard_answer_field')),
      );
      expect(answerField.controller?.text, 'jabłko');
    });

    testWidgets('6. Zachowuje dodatkową funkcję pobierania angielskich definicji', (tester) async {
      final mockClient = MockClient((request) async {
        return http.Response(
          '''
          [
            {
              "word": "apple",
              "meanings": [
                {
                  "partOfSpeech": "noun",
                  "definitions": [
                    { "definition": "A common round fruit." }
                  ]
                }
              ]
            }
          ]
          ''',
          200,
        );
      });

      final dictionaryService = DictionaryService(client: mockClient);

      await tester.pumpWidget(_buildTestableForm(dictionaryService: dictionaryService));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('translate_word_field')),
        'apple',
      );
      await tester.pumpAndSettle();

      // Klikamy pobranie definicji angielskiej
      await tester.ensureVisible(find.byKey(const Key('fetch_dictionary_button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('fetch_dictionary_button')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Definicje angielskie dla „apple”'), findsOneWidget);
      expect(find.text('A common round fruit.'), findsOneWidget);
      expect(find.byKey(const Key('apply_def_button_0')), findsOneWidget);
    });
  });
}
