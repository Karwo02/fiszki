# FlashLearn – Mobilne Fiszki do Nauki

> Projekt zaliczeniowy – **Technologie Mobilne**, studia informatyczne

---

## Opis aplikacji

**FlashLearn** to aplikacja mobilna na Androida służąca do nauki przy pomocy interaktywnych fiszek.  
Użytkownik może tworzyć własne zestawy fiszek, dodawać pytania i odpowiedzi, przeglądać je, uczyć się,  
oznaczać stopień opanowania materiału oraz analizować swoje postępy.

Aplikacja integruje się z dwoma zewnętrznymi serwisami API:
1. **MyMemory Translation API** (funkcja główna) – automatyczne tłumaczenie angielskich słówek na zwięzłe polskie odpowiedniki (np. `resilience` ➔ `odporność`, `apple` ➔ `jabłko`) prosto do pola odpowiedzi.
2. **Free Dictionary API** (funkcja opcjonalna) – pobieranie szczegółowych definicji w języku angielskim wraz z częściami mowy i przykładami użycia.

Aplikacja powstaje we frameworku **Flutter** i jest napisana w języku **Dart**.  
Interfejs jest w całości po polsku i w pełni zgodny z Material Design 3.

---

## Zrealizowane i planowane funkcjonalności

| Funkcja | Status |
|---|---|
| Podstawowa struktura projektu, motywy jasny/ciemny, lokalizacja PL | ✅ Etap 1 |
| Pełny interfejs użytkownika (Start, Zestawy, Sesja nauki, Statystyki) | ✅ Etap 2 |
| Centralny stan aplikacji w pamięci (`FlashcardStore`, `FlashcardProvider`) | ✅ Etap 2 |
| Modele danych (`Flashcard`, `FlashcardSet`, `StudySessionResult`) | ✅ Etap 2 / 3 |
| Modele tłumaczenia i słownika (`TranslationResult`, `DictionaryEntry`, `DictionaryDefinition`) | ✅ Etap 3 |
| Usługa tłumaczeń EN ➔ PL (`TranslationService` – MyMemory API) | ✅ Etap 3 |
| Usługa definicji EN (`DictionaryService` – Free Dictionary API) | ✅ Etap 3 |
| Formularz fiszki z asystentem tłumaczeń, podpowiedzią słowa i opcją definicji EN | ✅ Etap 3 |
| Granularna obsługa błędów sieciowych (brak sieci, timeout 10s, limity API, 404, 500-599) | ✅ Etap 3 |
| Odporność offline i przycisk ponowienia próby („Spróbuj ponownie”) | ✅ Etap 3 |
| Testy jednostkowe i widgetowe (46 testów – 100% zaliczonych) | ✅ Etap 1, 2, 3 |
| Lokalna baza danych SQLite | ⏳ Etap 4 |
| Logowanie Firebase Authentication | ⏳ Etap 5 |
| Obsługa sensorów (akcelerometr – potrząśnięcie = tasowanie) | ⏳ Etap 6 |

---

## Technologie

- **Flutter** 3.47.9 (channel stable)
- **Dart** 3.13.7
- **Material Design 3** (Dynamic Color Scheme, jasny i ciemny motyw)
- **Polska lokalizacja** (`flutter_localizations`)
- **Klient HTTP**: `http: ^1.2.0`
- **Główne API tłumaczące**: MyMemory Translation API (`https://api.mymemory.translated.net/get?q={word}&langpair=en|pl`)
- **Dodatkowe API słownikowe**: Free Dictionary API (`https://api.dictionaryapi.dev/api/v2/entries/en/{word}`)
- **Architektura**: Clean Architecture / Feature-first (`core`, `models`, `services`, `data`, `features`)
- **Zarządzanie stanem**: `ChangeNotifier` + `InheritedNotifier` (`FlashcardStore` & `FlashcardProvider`)
- SQLite *(planowane)*
- Firebase Authentication *(planowane)*
- sensors_plus *(planowane)*

---

## Architektura integracji sieciowej (Etap 3)

```
                       [ FlashcardFormScreen ] (UI)
                       /                          \
                      /                            \
     (Główna akcja: Przetłumacz)          (Opcjonalnie: Definicja EN)
                    ▼                                      ▼
          [ TranslationService ]                 [ DictionaryService ]
             - Timeout (10 s)                       - Timeout (10 s)
             - Walidacja wejścia                    - Walidacja wejścia
             - MyMemory API (en|pl)                 - Free Dictionary API
             - Parsowanie do TranslationResult      - Parsowanie do DictionaryEntry
                    │                                      │
                    ▼                                      ▼
          [ Krótkie tłumaczenie PL ]             [ Definicja angielska ]
          - odporność, sprężystość...            - The mental ability...
                    \                                      /
                     \                                    /
                      ▼                                  ▼
                [ Przycisk „Wstaw” do pola Odpowiedź fiszki ]
                (z modalnym potwierdzeniem przy niepustym polu)
```

---

## Instrukcja uruchomienia

### Wymagania wstępne

- Flutter SDK ≥ 3.47.9 ([instalacja](https://docs.flutter.dev/get-started/install/windows/mobile))
- Android SDK + Android Studio lub emulator / urządzenie fizyczne Android (API 26+)
- Git

### Uruchomienie

```bash
# 1. Pobranie zależności
flutter pub get

# 2. Uruchomienie testów (46 testów jednostkowych i widgetowych)
flutter test

# 3. Analiza statyczna kodu (0 problemów)
flutter analyze

# 4. Uruchomienie aplikacji na emulatorze lub urządzeniu
flutter run
```

---

## Przetestowane scenariusze sieciowe (Emulator Pixel 8)

1. **Scenariusz Tłumaczenia (Sukces)**: Wpisanie słowa `resilience`, automatyczna podpowiedź w polu słowa do przetłumaczenia, kliknięcie „Przetłumacz na polski” i pobranie z MyMemory API krótkich polskich odpowiedników: `odporność`, `sprężystość powrotna`. Kliknięcie „Wstaw” natychmiast przenosi słowo do pola odpowiedzi.
2. **Scenariusz Słownika Definicji**: Kliknięcie „Pokaż definicję EN” pobiera oryginalne definicje z Free Dictionary API z możliwością wstawienia do odpowiedzi.
3. **Scenariusz Błędnego Słowa (404)**: Wyszukanie nieistniejącego słowa (`xyzabc123notaword`) skutkuje wyświetleniem czytelnego polskiego komunikatu informacyjnego.
4. **Scenariusz Offline (Brak sieci)**: Wyłączenie Wi-Fi/danych mobilnych (`svc wifi disable`) nie zawiesza aplikacji i wyświetla informację o braku sieci oraz przycisk „Spróbuj ponownie”. Po przywróceniu łączności zapytanie kończy się sukcesem.
