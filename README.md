# FlashLearn – Mobilne Fiszki do Nauki

> Projekt zaliczeniowy – **Technologie Mobilne**, studia informatyczne

---

## Opis aplikacji

**FlashLearn** to aplikacja mobilna na Androida służąca do nauki przy pomocy interaktywnych fiszek.  
Użytkownik może tworzyć własne zestawy fiszek, dodawać pytania i odpowiedzi, przeglądać je, uczyć się,  
oznaczać stopień opanowania materiału oraz analizować swoje postępy.

Aplikacja powstaje we frameworku **Flutter** i jest napisana w języku **Dart**.  
Interfejs jest w całości po polsku.

---

## Planowane funkcjonalności

| Funkcja | Status |
|---|---|
| Zarządzanie zestawami fiszek (tworzenie, edycja, usuwanie) | ⏳ Etap 3 |
| Zarządzanie fiszkami (dodawanie, edycja, usuwanie) | ⏳ Etap 3 |
| Tryb nauki – odwracanie fiszek, ocenianie | ⏳ Etap 3 |
| Statystyki i wykresy postępów | ⏳ Etap 9 |
| Integracja z Free Dictionary API | ⏳ Etap 4 |
| Lokalna baza danych SQLite | ⏳ Etap 5 |
| Logowanie Firebase Authentication | ⏳ Etap 7 |
| Obsługa akcelerometru (potrząśnięcie = tasowanie) | ⏳ Etap 8 |
| Tryb offline | ⏳ Etap 6 |
| Testy jednostkowe i widgetowe | ⏳ Etap 9 |

---

## Technologie

- **Flutter** 3.47.9 (stable)
- **Dart** 3.13.7
- **Material Design 3**
- SQLite *(planowane – Etap 5)*
- Riverpod *(planowane – Etap 6)*
- Firebase Authentication *(planowane – Etap 7)*
- Free Dictionary API *(planowane – Etap 4)*
- sensors_plus *(planowane – Etap 8)*

---

## Instrukcja uruchomienia

### Wymagania wstępne

- Flutter SDK ≥ 3.47.9 ([instalacja](https://docs.flutter.dev/get-started/install/windows/mobile))
- Android SDK + Android Studio lub fizyczne urządzenie Android
- Git

### Uruchomienie

```bash
# 1. Klonowanie repozytorium
git clone <url-repozytorium>
cd flashlearn

# 2. Pobranie zależności
flutter pub get

# 3. Uruchomienie na urządzeniu/emulatorze
flutter run

# 4. Uruchomienie testów
flutter test

# 5. Analiza statyczna kodu
flutter analyze
```

---

## Aktualny etap

### ✅ Etap 1 – Inicjalizacja projektu (ZAKOŃCZONY)

Wykonane zadania:
- Sprawdzono środowisko Flutter i Git.
- Utworzono projekt Flutter z org. `pl.flashlearn`.
- Przygotowano strukturę katalogów (`lib/app/`, `lib/core/`, `lib/features/`, `lib/models/`, itd.).
- Skonfigurowano Material Design 3 z motywem jasnym i ciemnym.
- Zaimplementowano ekran startowy z polskim interfejsem.
- Usunięto domyślny kod demonstracyjny Flutter.
- Dodano podstawowe testy widgetowe.
- Zainicjalizowano repozytorium Git.

---

## Plan dalszego rozwoju

| Etap | Zakres |
|---|---|
| **Etap 2** | Projekt interfejsu i nawigacja |
| **Etap 3** | Modele danych i podstawowa logika |
| **Etap 4** | Integracja z Free Dictionary API |
| **Etap 5** | Implementacja SQLite |
| **Etap 6** | Zarządzanie stanem (Riverpod) + tryb offline |
| **Etap 7** | Firebase Authentication |
| **Etap 8** | Obsługa akcelerometru |
| **Etap 9** | Statystyki, testy, dopracowanie |
| **Etap 10** | Prezentacja i dokumentacja końcowa |

---

## Struktura projektu

```
flashlearn/
├── lib/
│   ├── main.dart               # Punkt wejścia aplikacji
│   ├── app/
│   │   └── app.dart            # Główny widget MaterialApp
│   ├── core/
│   │   ├── theme/
│   │   │   └── app_theme.dart  # Motywy MD3: jasny i ciemny
│   │   └── constants/
│   │       └── app_constants.dart  # Stałe aplikacji
│   ├── models/                 # Modele danych (Etap 3)
│   ├── data/                   # Warstwa danych / repozytoria (Etap 5)
│   ├── services/               # Serwisy (API, sensor, auth) (Etap 4+)
│   └── features/
│       └── home/
│           └── presentation/
│               └── home_screen.dart  # Ekran startowy
├── test/
│   └── widget_test.dart        # Testy widgetowe
├── pubspec.yaml
└── README.md
```

---

*Aplikacja tworzona na zaliczenie przedmiotu Technologie Mobilne.*
