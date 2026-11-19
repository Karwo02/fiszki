# RAPORT Z ETAPU 4: BAZA DANYCH SQLITE, GLOBALNY STAN, FIREBASE AUTHENTICATION I DZIAŁANIE OFFLINE

**Projekt:** FlashLearn – Mobilne Fiszki do Nauki  
**Przedmiot:** Technologie Mobilne  
**Data sporządzenia raportu:** 19 listopada 2026  
**Środowisko:** Flutter 3.47.9 • Dart 3.13.7 • Android (emulator Pixel 8 / API 37) • SQLite (sqflite 2.4.6) • Firebase Authentication (7.1.0) • Firebase Project: `flashlearn-temo`  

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
No issues found! (ran in 3.7s)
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
00:19 +64: All tests passed!
```

### Zestawienie testów (64 testy):
1. **SQLite & Repozytoria (`test/database/app_database_test.dart` – 8 testów):**
   - Poprawne tworzenie tabel i indeksów.
   - Weryfikacja włączenia kluczy obcych (`PRAGMA foreign_keys = ON`).
   - CRUD zestawów fiszek.
   - CRUD pojedynczych fiszek.
   - Kaskadowe usuwanie fiszek po usunięciu zestawu (`ON DELETE CASCADE`).
   - Ustawienie `set_id = NULL` dla sesji nauki po usunięciu zestawu (`ON DELETE SET NULL`).
   - Izolacja danych między `owner_uid` (użytkownik A vs użytkownik B).
   - Jednokrotne generowanie zestawów początkowych dzięki fladze `is_initialized`.
2. **Synchronizacja stanu i SQLite (`test/flashcard_store_database_test.dart` – 5 testów):**
   - Wczytanie danych użytkownika z bazy SQLite do pamięci.
   - Spójność operacji dodawania, edycji i usuwania zestawów w pamięci i SQLite.
   - Spójność operacji na fiszkach w pamięci i SQLite.
   - Trwałe zachowywanie statusu opanowania fiszki.
   - Czyszczenie pamięci po wylogowaniu i przywrócenie po ponownym zalogowaniu.
3. **Uwierzytelnianie i widżety Auth (`test/auth_test.dart` – 5 testów):**
   - Walidacja pustych i błędnych pól w `LoginScreen`.
   - Walidacja długości i zgodności haseł w `RegisterScreen`.
   - `AuthGate` wyświetla `LoginScreen` przy braku sesji.
   - `AuthGate` przełącza do `MainNavigationScreen` i ładuje dane po zalogowaniu.
   - `AccountScreen` prezentuje profil użytkownika i poprawnie wywołuje wylogowanie.
4. **Testy regresji Etapów 1–3 (46 testów):**
   - Wszystkie 46 testów UI, API MyMemory, Free Dictionary API, animacji i modeli przeszły w 100%.

---

## 5. Wynik polecenia `flutter build apk --debug`

```
$ flutter build apk --debug
Running Gradle task 'assembleDebug'...                            199,7s
√ Built build\app\outputs\flutter-apk\app-debug.apk
```
Kompilacja powiodła się, a wtyczka `google-services` pomyślnie przetworzyła plik `google-services.json` w procesie budowania Gradle.

---

## 6. Potwierdzenie uruchomienia aktualnej wersji na emulatorze

Pakiet został zainstalowany na emulatorze Pixel 8 (`emulator-5554`):
```
$ adb -s emulator-5554 install -r build\app\outputs\flutter-apk\app-debug.apk
Performing Streamed Install
Success
```

Uruchomienie procesu aplikacji:
```
$ adb -s emulator-5554 shell am start -n pl.flashlearn.flashlearn/pl.flashlearn.flashlearn.MainActivity
Starting: Intent { cmp=pl.flashlearn.flashlearn/.MainActivity }
```

Logcat z uruchomienia aplikacji:
```
FirebaseApp: Device unlocked: initializing all Firebase APIs for app [DEFAULT]
flutter : [IMPORTANT:flutter/shell/platform/android/android_context_gl_impeller.cc(104)] Using the Impeller rendering backend (OpenGLES).
```

Zrzut hierarchii UI (`uiautomator dump`):
```xml
<node class="android.view.View" content-desc="FlashLearn" bounds="[377,888][703,975]" />
<node class="android.view.View" content-desc="Zaloguj się, aby kontynuować naukę" bounds="[236,990][844,1046]" />
<node class="android.widget.EditText" hint="Adres e-mail" bounds="[63,1140][1017,1282]" />
<node class="android.widget.EditText" hint="Hasło" password="true" bounds="[63,1324][1017,1466]" />
<node class="android.widget.Button" content-desc="Zaloguj się" bounds="[63,1529][1017,1665]" />
<node class="android.view.View" content-desc="Nie masz konta?" bounds="[247,1742][529,1798]" />
<node class="android.widget.Button" content-desc="Zarejestruj się" bounds="[529,1707][833,1833]" />
```
Aplikacja otwiera się bezpośrednio na ekranie logowania `LoginScreen`, a przejście do formularza rejestracji (`RegisterScreen`) działa poprawnie.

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

```
On branch main
Changes not staged for commit:
	modified:   README.md
	modified:   android/app/build.gradle.kts
	modified:   android/settings.gradle.kts
	modified:   lib/app/app.dart
	modified:   lib/data/flashcard_store.dart
	modified:   lib/features/home/presentation/home_screen.dart
	modified:   lib/main.dart
	modified:   lib/models/study_session_result.dart
	modified:   pubspec.lock
	modified:   pubspec.yaml

Untracked files:
	RAPORT_ETAP4.md
	android/app/google-services.json
	firebase.json
	lib/data/database/
	lib/features/auth/
	lib/firebase_options.dart
	lib/services/auth_service.dart
	test/auth_test.dart
	test/database/
	test/flashcard_store_database_test.dart
```

Wszystkie wymagania Etapu 4 zostały w pełni zrealizowane, zweryfikowane automatycznymi testami oraz sprawdzone na emulatorze Pixel 8.
