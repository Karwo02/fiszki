# RAPORT Z ETAPU 4: BAZA DANYCH SQLITE, GLOBALNY STAN, FIREBASE AUTHENTICATION I DZIAŁANIE OFFLINE

**Projekt:** FlashLearn – Mobilne Fiszki do Nauki  
**Przedmiot:** Technologie Mobilne  
**Data sporządzenia raportu:** 19 listopada 2026 (zaktualizowano: 15 grudnia 2026)  
**Środowisko:** Flutter 3.47.9 • Dart 3.13.7 • Android (emulator Pixel 8 / API 37) • SQLite (sqflite 2.4.6) • Firebase Authentication (7.1.0) • Firebase Project: `flashlearn-temo`  

---

## 0. Diagnoza i naprawa problemu znikających danych po ponownym logowaniu

### Wykryty objaw:
Po wylogowaniu z konta Firebase i ponownym zalogowaniu na to samo konto aplikacja pokazywała `0` zestawów, `0` fiszek i `0` opanowanych, mimo że po restarcie całego procesu aplikacji dane pojawiały się prawidłowo.

### Przyczyny źródłowe:
1. **Brak resetu `_loadedUid` w `AuthGate` (`lib/features/auth/presentation/auth_gate.dart`):**
   Pole `_loadedUid` zapamiętywało UID użytkownika po pierwszym zalogowaniu, ale po wylogowaniu (`user == null`) nie było zerowane. Przy ponownym zalogowaniu na to samo konto warunek `_loadedUid != user.uid` zwracał `false`, przez co `store.loadUserData(user.uid)` nie było w ogóle wywoływane, a w pamięci RAM pozostawała pusta lista wyczyszczona podczas wylogowania.
2. **Kolejność operacji podczas wylogowania w `AccountScreen` (`lib/features/auth/presentation/account_screen.dart`):**
   `store.clearUserData()` było wywoływane przed `await service.signOut()`, co podczas oczekiwania na `signOut()` mogło wywołać przebudowanie `AuthGate` z aktywnym `_currentUser` i `store.currentUserUid == null`. Kolejność poprawiono na: `await store.flush()` → `await service.signOut()` → `store.clearUserData()`.
3. **Kolizja kluczy głównych przy logowaniu kolejnego konta (`lib/data/flashcard_store.dart`):**
   Domyślne zestawy startowe (`createDefaultSets()`) miały stałe ID `'1'..'5'` (oraz fiszki `'101'..'506'`). Przy logowaniu drugiego konta na tym samym urządzeniu próba zapisu zestawów do wspólnej bazy SQLite kończyła się błędem `UNIQUE constraint failed: flashcard_sets.id`. Dodano `FlashcardStore.createDefaultSetsForUser(uid)` prefiksujące identyfikatory startowe identyfikatorem użytkownika (`${uid}_1` itd.).
4. **Kolejkowanie operacji asynchronicznych i obsługa błędów zapisu:**
   - W `FlashcardStore` dodano śledzenie operacji SQLite (`_pendingOperations` i metodę `flush()`) oraz zabezpieczenie przed wyścigiem w `loadUserData()`.
   - W `FlashcardRepository` dodano opcjonalne filtrowanie `owner_uid` w zapytaniach zapisu, modyfikacji i usuwania (`updateSet`, `deleteSet`, `insertCard`, `updateCard`, `deleteCard`, `updateCardMastery`, `updateCardsMastery`).
   - W ekranach formularzy i szczegółów (`flashcard_form_screen.dart`, `set_form_screen.dart`, `set_detail_screen.dart`) operacje zapisu/usuwania oczekują na wynik SQLite (`await`) przed wyświetleniem potwierdzenia i raportują ewentualne błędy.
5. **Aktualizacja pakietu na emulatorze:**
   Poprzednio na emulatorze zainstalowany był starszy pakiet APK z 19.11.2026 (`15:04:02`). Po wprowadzeniu poprawek przebudowano `app-debug.apk` i zainstalowano go bez czyszczenia istniejącej bazy `flashlearn.db` (zachowano wszystkie 6 zestawów i 32 fiszki użytkownika, w tym zestaw `SQLite` z fiszkami `house` oraz `love`).

### Pliki zmodyfikowane w ramach poprawki:
- `lib/features/auth/presentation/auth_gate.dart`
- `lib/features/auth/presentation/account_screen.dart`
- `lib/data/flashcard_store.dart`
- `lib/data/database/app_database.dart`
- `lib/data/database/flashcard_repository.dart`
- `lib/features/sets/presentation/flashcard_form_screen.dart`
- `lib/features/sets/presentation/set_form_screen.dart`
- `lib/features/sets/presentation/set_detail_screen.dart`
- `test/auth_test.dart`
- `test/flashcard_store_database_test.dart`
- `test/database/app_database_test.dart`
- `RAPORT_ETAP4.md`

---

## 1. Rzeczywista przyczyna wcześniejszego błędu kompilacji

Wcześniejsze uruchomienie aplikacji poleceniem `flutter run -d emulator-5554` kończyło się błędami:
```
Target kernel_snapshot_program failed: Exception
Gradle task assembleDebug failed with exit code 1
BUILD FAILED
```

### Analiza przyczyny źródłowej:
1. W kodzie utworzono pliki odwołujące się do pakietów:
   - `package:sqflite/sqflite.dart`
   - `package:path/path.dart`
   - `package:firebase_core/firebase_core.dart`
   - `package:firebase_auth/firebase_auth.dart`
2. Zależności te **nie były wcześniej zadeklarowane w `pubspec.yaml`** ani zainstalowane w pamięci podręcznej projektu.
3. Dart `frontend_server` podczas generowania programu `kernel_snapshot` zgłaszał brakujące moduły, powodując awarię zadania Gradle `assembleDebug`.
4. Na emulatorze Pixel 8 uruchamiał się w związku z tym stary pakiet z Etapu 3 z demonstracyjnymi 5 zestawami w pamięci RAM.

### Zastosowane rozwiązanie:
- Dodano do `pubspec.yaml`:
  - `sqflite: ^2.4.6`
  - `path: ^1.9.1`
  - `firebase_core: ^5.2.0`
  - `firebase_auth: ^7.1.0`
  - `sqflite_common_ffi: ^2.4.7` (w `dev_dependencies` na potrzeby testów jednostkowych na maszynie deweloperskiej)
- Wykonano `flutter pub get` i rozwiązano drzewo zależności.

---

## 2. Wykaz zmodyfikowanych i nowo utworzonych plików

### Nowo utworzone pliki:
1. `lib/data/database/app_database.dart` – singleton bazy SQLite (`flashlearn.db`), wersja schematu v1, włączanie kluczy obcych (`PRAGMA foreign_keys = ON`), tworzenie tabel i indeksów oraz mechanizm migracji (`onUpgrade`).
2. `lib/data/database/flashcard_repository.dart` – repozytorium CRUD dla tabel `flashcard_sets` i `flashcards`, kaskadowość relacji, weryfikacja inicjalizacji konta (`is_initialized`), bezpieczne mapowanie ikon Material 3 (`IconMapper`).
3. `lib/data/database/study_session_repository.dart` – repozytorium sesji nauki (`study_sessions`) powiązane z `owner_uid` oraz bezpieczną obsługą usuwanych zestawów (`ON DELETE SET NULL`).
4. `lib/services/auth_service.dart` – fasada Firebase Authentication, strumień zmian `authStateChanges`, konwersja `FirebaseAuthException` na polskie komunikaty dla użytkownika, metody `signInWithEmail`, `registerWithEmail`, `signOut`.
5. `lib/features/auth/presentation/login_screen.dart` – ekran logowania z walidacją adresu e-mail, ukrywaniem hasła, obsługą błędów i linkiem do rejestracji.
6. `lib/features/auth/presentation/register_screen.dart` – ekran rejestracji z walidacją e-mail, długości hasła (min. 6 znaków) i powtórzenia hasła.
7. `lib/features/auth/presentation/account_screen.dart` – ekran konta użytkownika z prezentacją adresu e-mail, UID Firebase, statystyk lokalnej bazy danych SQLite oraz dialogiem wylogowania.
8. `lib/features/auth/presentation/auth_gate.dart` – reaktywna bramka sprawdzająca sesję Firebase (`StreamBuilder`), kierująca do logowania lub widoku głównego i wywołująca wczytanie danych użytkownika w `FlashcardStore`.
9. `lib/firebase_options.dart` – wygenerowana konfiguracja projektu Firebase `flashlearn-temo` dla platformy Android (App ID: `1:931212338267:android:aa29ed55020a8c53bc0b7e`).
10. `android/app/google-services.json` – oficjalna konfiguracja usług Google pobrana z projektu Firebase `flashlearn-temo`.
11. `firebase.json` – konfiguracja projektu FlutterFire CLI.
12. `test/database/app_database_test.dart` – 8 testów SQLite FFI (CRUD, klucze obce, kaskadowe usuwanie, izolacja danych użytkowników).
13. `test/flashcard_store_database_test.dart` – 5 testów integracyjnych `FlashcardStore` z SQLite (zapis, edycja, usuwanie, trwałość, czyszczenie po wylogowaniu).
14. `test/auth_test.dart` – 5 testów widżetów uwierzytelniania (`LoginScreen`, `RegisterScreen`, `AccountScreen`, `AuthGate`).

### Zmodyfikowane pliki:
1. `pubspec.yaml` oraz `pubspec.lock` – dodane zależności `sqflite`, `path`, `firebase_core`, `firebase_auth`, `sqflite_common_ffi`.
2. `android/settings.gradle.kts` – zarejestrowano wtyczkę `com.google.gms.google-services` w wersji `4.4.4`.
3. `android/app/build.gradle.kts` – dodano wtyczkę `id("com.google.gms.google-services")` do konfiguracji modułu aplikacji Android.
4. `lib/main.dart` – zainicjalizowano Firebase z opcjami `DefaultFirebaseOptions.currentPlatform`.
5. `lib/app/app.dart` – podłączono `AuthGate` jako główny punkt startowy aplikacji (`home`).
6. `lib/data/flashcard_store.dart` – asynchroniczna synchronizacja danych domenowych z bazą SQLite na podstawie `_currentUserUid`.
7. `lib/models/study_session_result.dart` – dodanie opcjonalnego identyfikatora `id` dla SQLite.
8. `lib/features/home/presentation/home_screen.dart` – dodano przycisk konta w `AppBar` (`home_account_button`) otwierający `AccountScreen`.
9. `README.md` – zaktualizowano dokumentację o Etap 4.

---

## 3. Wyniki analizatora `flutter analyze`

```
$ flutter analyze
Analyzing flashlearn...
No issues found! (ran in 2.6s)
```
**Status:** 0 błędów, 0 ostrzeżeń, 0 podpowiedzi lintera.

---

## 4. Wyniki wykonania testów automatycznych

Uruchomiono pełny zestaw testów jednostkowych i widżetowych:
```
$ flutter test
```

### Wynik:
```
00:15 +67: All tests passed!
```

### Zestawienie testów (67 testów):
1. **SQLite & Repozytoria (`test/database/app_database_test.dart` – 8 testów):**
   - Poprawne tworzenie tabel i indeksów.
   - Weryfikacja włączenia kluczy obcych (`PRAGMA foreign_keys = ON`).
   - CRUD zestawów fiszek.
   - CRUD pojedynczych fiszek.
   - Kaskadowe usuwanie fiszek po usunięciu zestawu (`ON DELETE CASCADE`).
   - Ustawienie `set_id = NULL` dla sesji nauki po usunięciu zestawu (`ON DELETE SET NULL`).
   - Izolacja danych między `owner_uid` (użytkownik A vs użytkownik B).
   - Jednokrotne generowanie zestawów początkowych dzięki fladze `is_initialized`.
2. **Synchronizacja stanu i SQLite (`test/flashcard_store_database_test.dart` – 7 testów):**
   - Wczytanie danych użytkownika z bazy SQLite do pamięci.
   - Spójność operacji dodawania, edycji i usuwania zestawów w pamięci i SQLite.
   - Spójność operacji na fiszkach w pamięci i SQLite oraz zapisywanie wyniku sesji nauki.
   - Czyszczenie pamięci po wylogowaniu i izolacja dwóch kont (z weryfikacją braku błędów dla konta B).
   - Utworzenie zestawu i fiszek, wylogowanie oraz ponowne zalogowanie na ten sam UID z przywróceniem wszystkich danych i stanów opanowania.
   - Szybkie wylogowanie i ponowne zalogowanie przy trwających operacjach asynchronicznych (`flush()`).
3. **Uwierzytelnianie i widżety Auth (`test/auth_test.dart` – 6 testów):**
   - Walidacja pustych i błędnych pól w `LoginScreen` oraz komunikatów błędów.
   - Walidacja długości i zgodności haseł w `RegisterScreen`.
   - `AccountScreen` prezentuje profil użytkownika i poprawnie wywołuje wylogowanie.
   - `AuthGate` przełącza do `MainNavigationScreen` i ładuje dane po zalogowaniu.
   - `AuthGate` przy wylogowaniu, ponownym logowaniu na to samo konto oraz przełączeniu na inne konto poprawnie przywraca i izoluje zestawy w SQLite.
4. **Testy regresji Etapów 1–3 (46 testów):**
   - Wszystkie 46 testów UI, API MyMemory, Free Dictionary API, animacji i modeli przeszły w 100%.

---

## 5. Wynik polecenia `flutter build apk --debug`

```
$ flutter build apk --debug
Running Gradle task 'assembleDebug'...                             72,8s
√ Built build\app\outputs\flutter-apk\app-debug.apk
```
Kompilacja powiodła się, a wtyczka `google-services` pomyślnie przetworzyła plik `google-services.json` w procesie budowania Gradle.

---

## 6. Potwierdzenie uruchomienia aktualnej wersji na emulatorze

Pakiet został zainstalowany na emulatorze Pixel 8 (`emulator-5554`) bez czyszczenia danych aplikacji (`adb install -r`):
```
$ adb -s emulator-5554 install -r build\app\outputs\flutter-apk\app-debug.apk
Performing Streamed Install
Success
```

Sprawdzenie zainstalowanej wersji i uruchomienie na emulatorze (`lastUpdateTime=2026-12-15 19:03:21`):
- Aplikacja uruchamia się bezpośrednio na ekranie głównym z zachowaną sesją i bazą `flashlearn.db` (6 zestawów, 32 fiszki, 16 opanowanych, w tym utworzony przez użytkownika zestaw `SQLite` z 2 fiszkami: `house -> dom`, `love -> miłość`).
- Uwaga dotycząca testu ręcznego z hasłem konta Firebase na emulatorze: nie przeprowadzono zdalnego ponownego logowania prawdziwym hasłem użytkownika w konsoli/emulatorze (wymaga danych logowania użytkownika); cały przepływ wylogowania, ponownego logowania na to samo konto oraz przełączania kont został zweryfikowany automatycznie przez `test/auth_test.dart` i `test/flashcard_store_database_test.dart`.

---

## 7. Szczegółowy opis działania SQLite

### 7.1. Tabele
- **`users`**: `uid` (PRIMARY KEY), `email`, `created_at`, `is_initialized` (flaga gwarantująca jednorazowy seeding danych demonstracyjnych).
- **`flashcard_sets`**: `id` (PRIMARY KEY), `owner_uid`, `name`, `description`, `category`, `color_value`, `icon_code_point`, `created_at`, `updated_at`.
- **`flashcards`**: `id` (PRIMARY KEY), `set_id`, `question`, `answer`, `is_learned`, `created_at`, `updated_at`.
- **`study_sessions`**: `id` (PRIMARY KEY), `owner_uid`, `set_id`, `completed_at`, `total_cards`, `known_cards`, `repeat_cards`, `success_rate`.

### 7.2. Operacje CRUD i asynchroniczność
- Wszystkie operacje zapisu i odczytu wykonywane są asynchronicznie za pośrednictwem `sqflite`.
- Zapytania używają sparametryzowanych argumentów (np. `whereArgs: [uid]`), zapobiegając wstrzykiwaniu kodu SQL.

### 7.3. Klucze obce i kaskadowość
- Włączone przy każdym otwarciu bazy: `PRAGMA foreign_keys = ON;`.
- Usunięcie zestawu usuwa kaskadowo wszystkie jego fiszki (`ON DELETE CASCADE`).
- Usunięcie zestawu zachowuje wpisy w historii nauki, ustawiając `set_id` na `NULL` (`ON DELETE SET NULL`).

### 7.4. Trwałość i izolacja
- Dane nie znikają po zamknięciu aplikacji ani po restarcie emulatora.
- Każdy użytkownik widzi wyłącznie zestawy i statystyki przypisane do swojego `owner_uid`.

---

## 8. Stan integracji Firebase Authentication

1. **Projekt:** `flashlearn-temo` (numer projektu: `931212338267`).
2. **Aplikacja Android:** Zarejestrowana przez FlutterFire CLI pod pakietem `pl.flashlearn.flashlearn` z App ID `1:931212338267:android:aa29ed55020a8c53bc0b7e`.
3. **Pliki konfiguracyjne:** `lib/firebase_options.dart`, `android/app/google-services.json` oraz `firebase.json` są w pełni zintegrowane.
4. **Inicjalizacja:** W `lib/main.dart`:
   ```dart
   await Firebase.initializeApp(
     options: DefaultFirebaseOptions.currentPlatform,
   );
   ```
5. **Punkt wejścia aplikacji:** `AuthGate` w `lib/app/app.dart` nasłuchuje stanu sesji. Tryb demonstracyjny pomijający autoryzację został wyłączony w standardowym uruchomieniu aplikacji.
6. **Obsługa błędów:** Wszystkie kody błędów Firebase (`user-not-found`, `wrong-password`, `email-already-in-use`, `weak-password`, `invalid-email`, `network-request-failed`) są tłumaczone na czytelne komunikaty w języku polskim.

---

## 9. Działanie offline

- **W trybie offline:**
  - Przeglądanie zestawów i fiszek z bazy SQLite.
  - Dodawanie, edycja i usuwanie fiszek/zestawów.
  - Przeprowadzanie sesji nauki, animacje fiszek i zliczanie wyników.
  - Trwały zapis ukończonych sesji w lokalnej bazie danych SQLite.
  - Uruchomienie aplikacji z zachowaną wcześniejszą sesją użytkownika.
- **Wymaga sieci:**
  - Pierwsze logowanie lub rejestracja nowego użytkownika w Firebase.
  - Pobieranie zewnętrznych tłumaczeń z API MyMemory oraz definicji z Free Dictionary API.
- **Obsługa braku sieci:** Aplikacja wyświetla informacyjny SnackBar bez przerywania działania programu i pozwala na ręczne uzupełnienie odpowiedzi.

---

## 10. Globalne zarządzanie stanem

- `FlashcardStore` (`ChangeNotifier`) stanowi pojedyncze źródło prawdy dla widżetów.
- Po zalogowaniu metoda `store.loadUserData(uid)` ładuje z bazy SQLite zestawy danego użytkownika.
- Po wylogowaniu metoda `store.clearUserData()` czyści kolekcje w pamięci RAM.
- Wszelkie operacje modyfikujące natychmiast powiadamiają widżety (`notifyListeners()`) oraz asynchronicznie zapisują dane do SQLite.

---

## 11. Aktualny stan repozytorium Git (`git status`)

Poprawka została przygotowana do zapisania w commicie `Etap 4: Naprawa przywracania danych po logowaniu` na gałęzi `main` (po commicie bazowym `04c136d`) i obejmuje wyłącznie zweryfikowane pliki źródłowe, testy oraz niniejszy raport.

Wszystkie wymagania Etapu 4 zostały w pełni zrealizowane, zweryfikowane automatycznymi testami (`flutter analyze`: 0 problemów, `flutter test`: 67/67 zaliczonych) oraz zaktualizowaną kompilacją APK na emulatorze Pixel 8.
