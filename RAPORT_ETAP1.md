# RAPORT KOŃCOWY – ETAP 1
## Projekt: FlashLearn – Mobilne Fiszki do Nauki
## Przedmiot: Technologie Mobilne

---

## 1. Wykonane zadania

| # | Zadanie | Status |
|---|---|---|
| 1 | Sprawdzenie środowiska (Flutter, Dart, Git, flutter doctor -v) | ✅ Zrealizowane |
| 2 | Utworzenie projektu Flutter `flashlearn` | ✅ Zrealizowane |
| 3 | Przygotowanie struktury katalogów | ✅ Zrealizowane |
| 4 | Konfiguracja Material Design 3 – motywy jasny i ciemny | ✅ Zrealizowane |
| 5 | Ekran startowy z polskim interfejsem | ✅ Zrealizowane |
| 6 | Usunięcie domyślnego kodu demonstracyjnego Flutter | ✅ Zrealizowane |
| 7 | Testy widgetowe | ✅ Zrealizowane (5/5 passed) |
| 8 | Plik README.md w języku polskim | ✅ Zrealizowane |
| 9 | Inicjalizacja repozytorium Git + commit | ✅ Zrealizowane |

---

## 2. Środowisko

```
Flutter : 3.47.9 (channel stable)
Dart    : 3.13.7
DevTools: 2.60.0
Git     : 2.56.0 (Windows)
System  : Windows 11 (25H2), locale pl-PL
```

### flutter doctor -v (skrót)

```
[✓] Flutter (Channel stable, 3.47.9)
[✓] Windows Version (Windows 11 or higher, 25H2)
[✗] Android toolchain – Android SDK nie zainstalowany *
[✓] Chrome – dostępny (web)
[✓] Connected device (3 dostępne: Windows, Chrome, Edge)
[✓] Network resources – OK

* Android SDK nie jest zainstalowany na tym komputerze.
  Aplikacja jest przygotowana pod Android, uruchomienie
  na emulatorze/urządzeniu będzie możliwe po instalacji
  Android Studio / SDK.
```

---

## 3. Struktura projektu

```
flashlearn/
├── lib/
│   ├── main.dart                              # Punkt wejścia, blokada orientacji
│   ├── app/
│   │   └── app.dart                           # MaterialApp, motywy MD3, lokalizacja PL
│   ├── core/
│   │   ├── theme/
│   │   │   └── app_theme.dart                 # AppColors + motywy jasny i ciemny
│   │   └── constants/
│   │       └── app_constants.dart             # Stałe: padding, radius, czas animacji
│   ├── models/                                # (placeholder – implementacja: Etap 3)
│   ├── data/                                  # (placeholder – implementacja: Etap 5)
│   ├── services/                              # (placeholder – implementacja: Etap 4+)
│   └── features/
│       └── home/
│           └── presentation/
│               └── home_screen.dart           # Ekran startowy
├── test/
│   └── widget_test.dart                       # 5 testów widgetowych
├── android/                                   # Konfiguracja Android (org: pl.flashlearn)
├── ios/                                       # Konfiguracja iOS
├── web/                                       # Konfiguracja Web
├── pubspec.yaml                               # Zależności
├── README.md                                  # Dokumentacja projektu (PL)
└── RAPORT_ETAP1.md                            # Ten raport
```

---

## 4. Opis kluczowych plików

### `lib/main.dart`
Punkt wejścia aplikacji. Inicjalizuje Flutter, ustawia blokadę orientacji pionowej (`portraitUp`, `portraitDown`), uruchamia `FlashLearnApp`.

### `lib/app/app.dart`
Główny widget `MaterialApp`. Konfiguruje:
- Motywy MD3 (jasny i ciemny, `ThemeMode.system`)
- Lokalizację polską (`Locale('pl', 'PL')`)
- Delegaty: `GlobalMaterialLocalizations`, `GlobalWidgetsLocalizations`, `GlobalCupertinoLocalizations`
- Routing do `HomeScreen`

### `lib/core/theme/app_theme.dart`
Kompletna konfiguracja wyglądu Material Design 3:
- **Paleta kolorów**: indygo (`#4F46E5`) jako kolor główny, cyan (`#06B6D4`) jako pomocniczy
- **`AppColors`** – statyczna klasa z całą paletą barw dla obu motywów
- **`AppTheme.lightTheme`** – motyw jasny: białe karty, jasne tło `#F1F5F9`
- **`AppTheme.darkTheme`** – motyw ciemny: tło `#0F0F1A`, karty `#252640`
- Skonfigurowane: `AppBar`, `Card`, `TextTheme`, `ElevatedButton`, `FloatingActionButton`, `InputDecoration`, `Chip`, `Divider`

### `lib/core/constants/app_constants.dart`
Stałe aplikacji: nazwa (`FlashLearn`), wartości paddingów (8/16/24/32 dp), promienie zaokrągleń (8/12/16/24 dp), czasy animacji (150/300/500 ms).

### `lib/features/home/presentation/home_screen.dart`
Ekran startowy zawierający:
- `AppBar` z napisem „FlashLearn"
- **Baner powitalny** z gradientem (indygo → cyan), tekstem „Witaj w FlashLearn!" i „Ucz się skuteczniej dzięki własnym fiszkom.", animowaną ikoną książki (pulsowanie `ScaleTransition`)
- **Wiersz statystyk** – 3 kafelki: Zestawy / Fiszki / Opanowane (wartości: 0 – placeholder)
- **Placeholder zestawów** – kontener z ikoną i komunikatem „Twoje zestawy fiszek pojawią się tutaj."
- Pełna obsługa jasnego i ciemnego motywu

### `test/widget_test.dart`
5 testów widgetowych (`flutter_test`):
1. Aplikacja uruchamia się poprawnie (`MaterialApp` renderuje się bez błędów)
2. Widoczna jest nazwa aplikacji „FlashLearn"
3. Widoczny jest tekst powitalny „Witaj w FlashLearn!"
4. Widoczny jest opis „Ucz się skuteczniej dzięki własnym fiszkom."
5. Widoczna jest informacja o zestawach fiszek

---

## 5. Wyniki poleceń

### `flutter pub get`
```
Resolving dependencies...
+ flutter_localizations 0.0.0 from sdk flutter
+ intl 0.20.3
Changed 2 dependencies!
✅ Sukces
```

### `flutter analyze`
```
Analyzing flashlearn...
No issues found! (ran in 10.9s)
✅ Brak problemów
```

### `flutter test`
```
00:00 +0: loading widget_test.dart
00:00 +1: Aplikacja uruchamia się poprawnie
00:00 +2: Widoczna jest nazwa aplikacji "FlashLearn"
00:01 +3: Widoczny jest tekst powitalny
00:01 +4: Widoczny jest opis aplikacji
00:01 +5: Widoczna jest informacja o zestawach fiszek
00:01 +5: All tests passed!
✅ 5/5 testów zaliczonych
```

### Uruchomienie na Androidzie
```
⚠️ Niemożliwe – Android SDK nie jest zainstalowany na tym komputerze.
   Aplikacja jest gotowa do uruchomienia po instalacji Android Studio / SDK.
```

---

## 6. Napotkane problemy i rozwiązania

| Problem | Zastosowane rozwiązanie |
|---|---|
| `flutter` nie był dostępny w systemowym PATH | Ścieżka wskazana przez użytkownika: `C:\Users\adas2\develop\flutter\bin` |
| Pliki `README.dart` w katalogach-placeholderach naruszały regułę lintowania `file_names` | Usunięto pliki `.dart`, zastąpiono plikami `.gitkeep` (Git zachowuje puste katalogi) |
| Android SDK niedostępny na maszynie deweloperskiej | Odnotowane – nie blokuje Etapu 1; wymagane od momentu budowania/uruchamiania na Androidzie |

---

## 7. Informacje o repozytorium Git

```
Commit hash : 425f86b
Opis commita: Etap 1: Inicjalizacja projektu FlashLearn
Branch      : main
Status      : nothing to commit, working tree clean
Push        : nie wykonano (oczekiwanie na polecenie koordynatora)
```

`.gitignore` wyklucza: `/build/`, `.dart_tool/`, `.pub-cache/`, `.pub/`, pliki IDE (`.idea/`), artefakty kompilacji Android.

---

## 8. Zależności (pubspec.yaml)

```yaml
dependencies:
  flutter:                    sdk: flutter
  flutter_localizations:      sdk: flutter   # polska lokalizacja komponentów MD3
  cupertino_icons:            ^1.0.8

dev_dependencies:
  flutter_test:               sdk: flutter
  flutter_lints:              ^6.0.0
```

Żadnych zewnętrznych bibliotek wykraczających poza zakres Etapu 1.  
Riverpod, SQLite, Firebase, sensors_plus, http – zostaną dodane w odpowiednich etapach.

---

## 9. Status projektu

> **✅ ETAP 1 ZAKOŃCZONY POMYŚLNIE**

Aplikacja Flutter `flashlearn` jest poprawnie zainicjalizowana, skonfigurowana z Material Design 3, posiada polskojęzyczny ekran startowy, przechodzi analizę statyczną bez błędów oraz wszystkie testy widgetowe. Repozytorium Git jest czyste po pierwszym commicie.

**Projekt jest gotowy do realizacji Etapu 2.**
