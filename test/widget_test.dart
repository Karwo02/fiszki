import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:flashlearn/app/app.dart';

void main() {
  group('FlashLearn – testy podstawowe', () {
    testWidgets('Aplikacja uruchamia się poprawnie', (WidgetTester tester) async {
      await tester.pumpWidget(const FlashLearnApp());
      await tester.pump();
      // Aplikacja renderuje się bez błędów
      expect(find.byType(MaterialApp), findsOneWidget);
    });

    testWidgets('Widoczna jest nazwa aplikacji "FlashLearn"',
        (WidgetTester tester) async {
      await tester.pumpWidget(const FlashLearnApp());
      await tester.pump();
      expect(find.text('FlashLearn'), findsAtLeast(1));
    });

    testWidgets('Widoczny jest tekst powitalny', (WidgetTester tester) async {
      await tester.pumpWidget(const FlashLearnApp());
      await tester.pump();
      expect(find.text('Witaj w FlashLearn!'), findsOneWidget);
    });

    testWidgets('Widoczny jest opis aplikacji', (WidgetTester tester) async {
      await tester.pumpWidget(const FlashLearnApp());
      await tester.pump();
      expect(
        find.text('Ucz się skuteczniej dzięki własnym fiszkom.'),
        findsOneWidget,
      );
    });

    testWidgets('Widoczna jest informacja o zestawach fiszek',
        (WidgetTester tester) async {
      await tester.pumpWidget(const FlashLearnApp());
      await tester.pump();
      expect(
        find.textContaining('Twoje zestawy fiszek'),
        findsAtLeast(1),
      );
    });
  });
}
