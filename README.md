# FlashLearn – Mobilne Fiszki do Nauki

> Projekt zaliczeniowy – **Technologie Mobilne**, studia informatyczne

---

## Opis aplikacji

**FlashLearn** to aplikacja mobilna na Androida służąca do nauki przy pomocy interaktywnych fiszek.  
Użytkownik może rejestrować konto, logować się, tworzyć własne zestawy fiszek, dodawać pytania i odpowiedzi, przeglądać je, uczyć się z animacją obracania kart, oznaczać stopień opanowania materiału oraz analizować statystyki i historię sesji nauki.

Aplikacja integruje się z:
1. **Lokalną relacyjną bazą danych SQLite** (`sqflite`) – trwałe przechowywanie zestawów, fiszek, statystyk i historii sesji na urządzeniu w trybie offline.
2. **Firebase Authentication** – uwierzytelnianie użytkowników (rejestracja, logowanie e-mail/hasło, wylogowanie, izolacja danych na podstawie UID).
3. **MyMemory Translation API** (funkcja główna) – automatyczne tłumaczenie angielskich słówek na zwięzłe polskie odpowiedniki prosto do pola odpowiedzi.
4. **Free Dictionary API** (funkcja opcjonalna) – pobieranie szczegółowych definicji w języku angielskim wraz z częściami mowy i przykładami użycia.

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
| Lokalna baza danych SQLite (`AppDatabase`, `FlashcardRepository`, `StudySessionRepository`) | ✅ Etap 4 |
| Trwałość danych (zestawy, fiszki, postępy, wyniki sesji nauki) w SQLite | ✅ Etap 4 |
| Globalny stan zintegrowany z SQLite (`FlashcardStore`) | ✅ Etap 4 |
| Izolacja danych użytkowników w SQLite w oparciu o Firebase UID | ✅ Etap 4 |
| Ekrany uwierzytelniania: logowanie, rejestracja, konto, wylogowanie (`AuthGate`, `LoginScreen`, `RegisterScreen`, `AccountScreen`) | ✅ Etap 4 |
| Działanie offline dla zapisanych fiszek, zestawów i nauki | ✅ Etap 4 |
| Testy automatyczne (64 testy – 100% zaliczonych) | ✅ Etap 1, 2, 3, 4 |
| Połączenie z Firebase Console (wymagane konto użytkownika w chmurze) | ⏳ Wymaga kroków ręcznych |
| Obsługa sensorów (akcelerometr – potrząśnięcie = tasowanie) | ⏳ Etap 5 |

---

## Technologie

- **Flutter** 3.47.9 (channel stable)
- **Dart** 3.13.7
- **Material Design 3** (Dynamic Color Scheme, jasny i ciemny motyw)
- **Polska lokalizacja** (`flutter_localizations`)
- **Lokalna baza danych**: `sqflite: ^2.4.6`, `path: ^1.9.1`, `sqflite_common_ffi: ^2.4.7`
- **Uwierzytelnianie**: `firebase_core: ^5.2.0`, `firebase_auth: ^7.1.0`
- **Klient HTTP**: `http: ^1.2.0`
- **Główne API tłumaczące**: MyMemory Translation API (`https://api.mymemory.translated.net/get?q={word}&langpair=en|pl`)
- **Dodatkowe API słownikowe**: Free Dictionary API (`https://api.dictionaryapi.dev/api/v2/entries/en/{word}`)
- **Architektura**: Clean Architecture / Feature-first (`core`, `models`, `services`, `data`, `features`)
- **Zarządzanie stanem**: `ChangeNotifier` + `InheritedNotifier` (`FlashcardStore` & `FlashcardProvider`)

---

## Architektura danych i uwierzytelniania (Etap 4)

```
                            [ AuthGate ]
                           /            \
                (zalogowany)            (niezalogowany)
                     ▼                         ▼
          [ MainNavigationScreen ]       [ LoginScreen ] ──► [ RegisterScreen ]
          /         |          \               ▲
     [ Start ]  [ Zestawy ]  [ Statystyki ]    │ (wylogowanie)
         │          │              │           │
         └──────────┼──────────────┘           │
                    ▼                          │
           [ FlashcardStore ]                  │
                    │                          │
         [ FlashcardProvider ]                 │
                    │                          │
        ┌───────────┴───────────┐              │
        ▼                       ▼              │
 [ FlashcardRepository ] [ StudySessionRepo ]  │
        └───────────┬───────────┘              │
                    ▼                          │
             [ AppDatabase ]                   │
             (flashlearn.db)                   │
         - users (uid, email)                  │
         - flashcard_sets (owner_uid, ...)     │
         - flashcards (set_id, ...)            │
         - study_sessions (owner_uid, ...)     │
                                               │
                                      [ AccountScreen ]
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

# 2. Uruchomienie testów (64 testy jednostkowe i widgetowe)
flutter test

# 3. Analiza statyczna kodu (0 problemów)
flutter analyze

# 4. Zbudowanie pakietu APK
flutter build apk --debug

# 5. Uruchomienie aplikacji na emulatorze lub urządzeniu
flutter run
```
