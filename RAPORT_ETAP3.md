# RAPORT KOŃCOWY – ETAP 3: MODELE DANYCH, INTEGRACJA Z API I OBSŁUGA SIECI
## Projekt: FlashLearn – Mobilne Fiszki do Nauki
## Przedmiot: Technologie Mobilne

---

## 1. Zrealizowane funkcjonalności

W ramach Etapu 3 zrealizowano wymagania laboratoriów 3/5 dotyczące opracowania modeli danych, integracji aplikacji z zewnętrznymi interfejsami API, obsługi stanów asynchronicznych (ładowanie), granularnej obsługi błędów sieciowych i HTTP, a także pełnej odporności na brak połączenia internetowego (offline).

Zgodnie z wymaganiem rozszerzającym i poprawkowym, aplikacja została wyposażona w dwa niezależne mechanizmy sieciowe:
1. **Główna funkcja: Tłumaczenie angielskich słówek na język polski (MyMemory Translation API)** – pobiera zwięzłe polskie odpowiedniki (np. `resilience` ➔ `odporność`, `apple` ➔ `jabłko`, `knowledge` ➔ `wiedza`, `achievement` ➔ `osiągnięcie`) i umożliwia ich bezpośrednie wstawienie do pola odpowiedzi fiszki.
2. **Dodatkowa funkcja: Pobieranie angielskich definicji (Free Dictionary API)** – zachowana jako opcjonalne narzędzie do pogłębiania wiedzy językowej.

| # | Obszar / Komponent | Zakres zrealizowanych prac | Status |
|---|---|---|---|
| 1 | **Zależności projektu (`pubspec.yaml`)** | Dodano bibliotekę `http: ^1.2.0` kompatybilną z Flutterem 3.47 i Dartem 3.13. Pobrano pakiety za pomocą `flutter pub get`. | ✅ Zrealizowane |
| 2 | **Uprawnienia Androida (`AndroidManifest.xml`)** | Skonfigurowano uprawnienie sieciowe `<uses-permission android:name="android.permission.INTERNET"/>` w głównym manifeście Androida. | ✅ Zrealizowane |
| 3 | **Model tłumaczenia (`TranslationResult`)** | Utworzono niemutowalny model w `lib/models/translation_result.dart`. Przechowuje zapytanie, główne tłumaczenie oraz do 3 krótkich, unikalnych propozycji polskich odpowiedników, oczyszczonych z interpunkcji i ostrzeżeń. | ✅ Zrealizowane |
| 4 | **Warstwa usługi tłumaczącej (`TranslationService`)** | Utworzono dedykowaną klasę w `lib/services/translation_service.dart`. Obsługuje endpoint MyMemory API (`GET https://api.mymemory.translated.net/get?q=...&langpair=en|pl`), timeout 10 sekund, sprawdzanie kodu HTTP, badanie statusu `responseStatus`, detekcję limitów `MYMEMORY WARNING` oraz tłumaczenie błędów sieciowych na `TranslationException`. | ✅ Zrealizowane |
| 5 | **Modele i usługa słownika definicji (`DictionaryEntry`, `DictionaryService`)** | Zachowano pełną integrację z Free Dictionary API w `lib/models/dictionary_entry.dart` oraz `lib/services/dictionary_service.dart` jako funkcję opcjonalną. | ✅ Zrealizowane |
| 6 | **Formularz fiszki z podwójnym asystentem (`FlashcardFormScreen`)** | Dodano dedykowane pole „Słowo do przetłumaczenia” oddzielające treść pytania fiszki od zapytania do API, automatyczne podpowiadanie słowa z pytania, przycisk „Przetłumacz na polski”, wskaźnik ładowania, listę propozycji tłumaczenia z przyciskiem „Wstaw”, modalne potwierdzenie nadpisania oraz opcjonalny przycisk „Pokaż definicję EN”. | ✅ Zrealizowane |
| 7 | **Granularna obsługa błędów w języku polskim** | Obsłużono brak internetu (`SocketException`, `ClientException`), timeout (`TimeoutException`), błędy serwera (500-599), przekroczenie limitu zapytań (429 / 403 / warning), brak tłumaczenia oraz błędny JSON. Dodano przycisk „Spróbuj ponownie”. | ✅ Zrealizowane |
| 8 | **Odporność na brak sieci (Offline Resilience)** | Brak internetu nie blokuje ręcznego wprowadzania fiszek, nauki ani nawigacji w aplikacji; aplikacja wyświetla łagodny błąd sieciowy z opcją ponowienia. | ✅ Zrealizowane |
| 9 | **Testy automatyczne (100% zdanych)** | Zaimplementowano 46 testów w 5 plikach testowych (12 w `dictionary_service_test.dart`, 11 w `translation_service_test.dart`, 6 w `flashcard_form_screen_test.dart`, 7 w `flashcard_store_test.dart`, 10 w `widget_test.dart`). | ✅ Zrealizowane |
| 10 | **Weryfikacja na emulatorze Pixel 8** | Zbudowano i przetestowano aplikację w środowisku Android 17 na Pixel 8, wykonując rzeczywiste zapytania do MyMemory API oraz Free Dictionary API. | ✅ Zrealizowane |

---

## 2. Szczegóły poprawki tłumaczeń (MyMemory Translation API)

### 2.1. Zmiana zachowania z definicji na krótkie tłumaczenia
W pierwotnej wersji Etapu 3 aplikacja pobierała z Free Dictionary API obszerne angielskie definicje pojęć.
W ramach poprawki:
- **Główną funkcją** stało się **tłumaczenie słowa na krótki polski odpowiednik**:
  - `resilience` ➔ `odporność` (alternatywa: `sprężystość powrotna`)
  - `apple` ➔ `jabłko`
  - `knowledge` ➔ `wiedza`
  - `achievement` ➔ `osiągnięcie`
  - `ambiguous` ➔ `dwuznaczny` / `niejednoznaczny`
- Tłumaczenia pochodzą z **rzeczywistego MyMemory Translation API** (brak hardcodowanych słowników).

### 2.2. Rozdzielenie pytania fiszki od słowa wysyłanego do API
W formularzu fiszki dodano dedykowane pole:
- **„Słowo do przetłumaczenia”** (`translate_word_field`).
- Użytkownik może w polu pytania wpisać całe zdanie lub polecenie, np. *„Jak przetłumaczysz słowo resilience?”*, a w polu słowa do przetłumaczenia podać samo *„resilience”*.
- Jeśli w polu pytania znajduje się pojedyncze angielskie słowo, formularz **automatycznie podpowiada je** w polu słowa do tłumaczenia.

### 2.3. Ograniczenia darmowego MyMemory Translation API
Zgodnie ze specyfikacją MyMemory API:
- **Darmowy limit anonimowy**: do ok. 5 000 znaków / 1 000 słów dziennie na dany adres IP bez rejestracji klucza.
- **Odpowiedź przy wyczerpaniu limitu**: kod `responseStatus: 403` lub `429` oraz tekst zaczynający się od `MYMEMORY WARNING: YOU USED ALL AVAILABLE FREE TRANSLATIONS FOR TODAY`.
- **Obsługa w aplikacji**: `TranslationService` natychmiast wykrywa ten status i prezentuje polski komunikat:
  *„Osiągnięto limit darmowych zapytań MyMemory API na dziś. Wpisz polskie znaczenie ręcznie w polu odpowiedzi.”*
- Aplikacja nie blokuje użytkownika – może on w dowolnej chwili wpisać odpowiedź ręcznie lub poprawić wygenerowany tekst.

---

## 3. Zmienione i nowo utworzone pliki

### 3.1. Nowe pliki:
- `lib/models/translation_result.dart` – model danych tłumaczenia EN ➔ PL.
- `lib/services/translation_service.dart` – serwis komunikacji z MyMemory Translation API.
- `test/translation_service_test.dart` – 11 testów jednostkowych usługi tłumaczącej.
- `lib/models/dictionary_entry.dart` – model danych słownika definicji EN.
- `lib/services/dictionary_service.dart` – serwis komunikacji z Free Dictionary API.
- `test/dictionary_service_test.dart` – 12 testów jednostkowych usługi słownika definicji.
- `test/flashcard_form_screen_test.dart` – 6 testów widgetowych asystenta tłumaczeń i definicji.

### 3.2. Zmodyfikowane pliki:
- `pubspec.yaml` – dodano zależność `http: ^1.2.0`.
- `android/app/src/main/AndroidManifest.xml` – dodano uprawnienie `android.permission.INTERNET`.
- `lib/features/sets/presentation/flashcard_form_screen.dart` – rozszerzono formularz o panel tłumacza MyMemory API, pole słowa do przetłumaczenia, automatyczne podpowiedzi, kafelki z opcjami oraz zachowany słownik angielski.
- `README.md` – zaktualizowano dokumentację projektu.
- `RAPORT_ETAP3.md` – niniejszy kompletny raport.

---

## 4. Wyniki testów automatycznych

### 4.1. Analiza statyczna kodu (`flutter analyze`)
```text
Analyzing flashlearn...                                         
No issues found! (ran in 11.4s)
```
Wynik: **0 błędów, 0 ostrzeżeń, 0 wskazówek lintera.**

### 4.2. Testy jednostkowe i widgetowe (`flutter test`)
Pakiet testów:
- `test/dictionary_service_test.dart` (12 testów jednostkowych Free Dictionary API)
- `test/translation_service_test.dart` (11 testów jednostkowych MyMemory Translation API)
- `test/flashcard_form_screen_test.dart` (6 testów widgetowych formularza fiszki i asystentów)
- `test/flashcard_store_test.dart` (7 testów logiki biznesowej magazynu)
- `test/widget_test.dart` (10 testów nawigacji, ekranów i sesji nauki)

Wynik:
```text
00:10 +46: All tests passed!
```
Wynik: **46/46 testów zaliczonych (100% sukcesu).**

---

## 5. Rzeczywiste testy na emulatorze Pixel 8 (Android 17)

Aplikacja została zainstalowana i zweryfikowana na emulatorze Pixel 8 (`emulator-5554`):
1. **Wpisanie słowa**: Wpisano w pole pytania `resilience` – formularz automatycznie uzupełnił dedykowane pole „Słowo do przetłumaczenia”.
2. **Zapytanie do API**: Kliknięto przycisk **„Przetłumacz na polski”**. Aplikacja wyświetliła wskaźnik ładowania i wysłała zapytanie do `https://api.mymemory.translated.net/get?q=resilience&langpair=en|pl`.
3. **Wynik z MyMemory API**:
   - `odporność` [Przycisk: Wstaw]
   - `sprężystość powrotna` [Przycisk: Wstaw]
4. **Wstawienie do odpowiedzi**: Kliknięcie przycisku **„Wstaw”** przy słowie `odporność` natychmiast przeniosło tekst do pola odpowiedzi fiszki.
5. **Zachowanie słownika definicji**: Przycisk **„Pokaż definicję EN”** pobrał oryginalną angielską definicję z Free Dictionary API (*„The mental ability to recover quickly from depression...”*).
6. **Zrzuty ekranu**:
   - `pixel8_etap3_auto_suggested.png` – automatyczne sugerowanie słowa w polu tłumaczenia.
   - `pixel8_etap3_translation_result.png` – wynik tłumaczenia z MyMemory API (`odporność`, `sprężystość powrotna`).
   - `pixel8_etap3_translation_inserted.png` – wstawiona krótka polska odpowiedź w polu fiszki.

---

## 6. Stan repozytorium Git (`git status`)

```text
On branch main
Changes not staged for commit:
  (use "git add <file>..." to update what will be committed)
  (use "git restore <file>..." to discard changes in working directory)
	modified:   README.md
	modified:   android/app/src/main/AndroidManifest.xml
	modified:   lib/features/sets/presentation/flashcard_form_screen.dart
	modified:   pubspec.lock
	modified:   pubspec.yaml

Untracked files:
  (use "git add <file>..." to include in what will be committed)
	RAPORT_ETAP3.md
	lib/models/dictionary_entry.dart
	lib/models/translation_result.dart
	lib/services/dictionary_service.dart
	lib/services/translation_service.dart
	test/dictionary_service_test.dart
	test/flashcard_form_screen_test.dart
	test/translation_service_test.dart

no changes added to commit (use "git add" and/or "git commit -a")
```

Zgodnie z wytycznymi **nie wykonano żadnego commita Git**.

---

## 7. Podsumowanie

Poprawka Etapu 3 została zrealizowana w 100%. Aplikacja **FlashLearn** oferuje teraz intuicyjne, bezpośrednie tłumaczenie angielskich słówek na zwięzłe polskie odpowiedniki za pomocą MyMemory Translation API, zachowując jednocześnie dotychczasowy słownik angielski jako opcjonalne narzędzie dodatkowe.
