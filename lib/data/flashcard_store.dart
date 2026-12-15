import 'package:flutter/material.dart';

import '../models/flashcard.dart';
import '../models/flashcard_set.dart';
import '../models/study_session_result.dart';
import 'database/flashcard_repository.dart';
import 'database/study_session_repository.dart';

/// Centralny magazyn danych aplikacji FlashLearn (Etap 4).
///
/// Implementuje `ChangeNotifier`, dzięki czemu wszelkie modyfikacje
/// zestawów, fiszek i wyników nauki natychmiast aktualizują wszystkie ekrany.
///
/// W Etapie 4 magazyn współpracuje z lokalną bazą danych SQLite
/// za pośrednictwem [FlashcardRepository] i [StudySessionRepository],
/// gwarantując trwałość danych oraz izolację użytkowników.
class FlashcardStore extends ChangeNotifier {
  FlashcardStore({
    List<FlashcardSet>? initialSets,
    FlashcardRepository? flashcardRepository,
    StudySessionRepository? studySessionRepository,
  })  : _flashcardRepo = flashcardRepository ?? FlashcardRepository(),
        _sessionRepo = studySessionRepository ?? StudySessionRepository(),
        _sets = initialSets ?? createDefaultSets();

  final FlashcardRepository _flashcardRepo;
  final StudySessionRepository _sessionRepo;

  List<FlashcardSet> _sets;
  StudySessionResult? _lastSessionResult;
  String? _currentUserUid;
  bool _isLoading = false;
  String? _error;
  Future<void>? _loadingFuture;

  /// Lista trwających asynchronicznych operacji zapisu SQLite.
  final List<Future<void>> _pendingOperations = [];

  void _trackOperation(Future<void> op) {
    _pendingOperations.add(op);
    op.whenComplete(() {
      _pendingOperations.remove(op);
    });
  }

  /// Czeka na zakończenie wszystkich bieżących operacji zapisu i ładowania w bazie danych SQLite.
  Future<void> flush() async {
    if (_loadingFuture != null) {
      await _loadingFuture;
    }
    if (_pendingOperations.isNotEmpty) {
      await Future.wait(List<Future<void>>.from(_pendingOperations));
    }
  }

  /// Wszystkie zestawy fiszek (niemutowalny widok).
  List<FlashcardSet> get sets => List.unmodifiable(_sets);

  /// Wynik ostatniej sesji nauki (jeśli przeprowadzono).
  StudySessionResult? get lastSessionResult => _lastSessionResult;

  /// UID aktualnie zalogowanego użytkownika (lub null, jeśli tryb gościa/niezalogowany).
  String? get currentUserUid => _currentUserUid;

  /// Czy trwa ładowanie danych z bazy.
  bool get isLoading => _isLoading;

  /// Ostatni komunikat błędu.
  String? get error => _error;

  /// Łączna liczba zestawów.
  int get totalSets => _sets.length;

  /// Łączna liczba fiszek we wszystkich zestawach.
  int get totalCards => _sets.fold(0, (sum, s) => sum + s.totalCards);

  /// Łączna liczba opanowanych fiszek.
  int get totalMastered => _sets.fold(0, (sum, s) => sum + s.masteredCards);

  /// Łączna liczba fiszek do powtórzenia.
  int get totalToRepeat => totalCards - totalMastered;

  /// Łączny procent opanowania materiału (0.0 – 1.0).
  double get overallMasteryPercent =>
      totalCards == 0 ? 0.0 : totalMastered / totalCards;

  /// Zaokrąglony ogólny procent opanowania (0 – 100).
  int get overallMasteryPercentRounded =>
      (overallMasteryPercent * 100).round();

  /// Zestaw ostatnio używany lub pierwszy na liście.
  FlashcardSet? get lastUsedSet {
    if (_sets.isEmpty) return null;
    final sorted = List<FlashcardSet>.from(_sets)
      ..sort((a, b) {
        if (a.lastStudied == null && b.lastStudied == null) return 0;
        if (a.lastStudied == null) return 1;
        if (b.lastStudied == null) return -1;
        return b.lastStudied!.compareTo(a.lastStudied!);
      });
    return sorted.first;
  }

  /// Zwraca zestaw o podanym [id], lub `null` jeśli nie istnieje.
  FlashcardSet? getSetById(String id) {
    try {
      return _sets.firstWhere((s) => s.id == id);
    } catch (_) {
      return null;
    }
  }

  // ── Zarządzanie sesją użytkownika w bazie SQLite ──────────────────────

  /// Ładuje dane dla konkretnego użytkownika Firebase.
  ///
  /// Jeśli jest to pierwsze logowanie tego konta, zasiewa zestawy demonstracyjne
  /// w SQLite, a flaga `is_initialized` zapobiega ich ponownemu tworzeniu w przyszłości.
  Future<void> loadUserData(String uid, {String? email}) async {
    // Jeśli już ładujemy dane dokładnie tego samego użytkownika, zwracamy istniejący Future
    if (_isLoading && _currentUserUid == uid && _loadingFuture != null) {
      return _loadingFuture!;
    }

    _loadingFuture = _loadUserDataInternal(uid, email: email);
    return _loadingFuture!;
  }

  Future<void> _loadUserDataInternal(String uid, {String? email}) async {
    _isLoading = true;
    _error = null;
    _currentUserUid = uid;
    notifyListeners();

    try {
      await _flashcardRepo.ensureUser(uid, email: email);
      final isInitialized = await _flashcardRepo.isUserInitialized(uid);

      if (!isInitialized) {
        // Nowe konto – zapisujemy zestawy początkowe w SQLite z unikalnym prefiksem UID,
        // aby nie wystąpił konflikt klucza głównego między różnymi kontami na tym samym urządzeniu.
        final defaults = createDefaultSetsForUser(uid);
        for (final set in defaults) {
          await _flashcardRepo.insertSet(set, uid);
        }
        await _flashcardRepo.setUserInitialized(uid);
      }

      final loadedSets = await _flashcardRepo.getSetsForUser(uid);
      final lastSession = await _sessionRepo.getLastSessionForUser(uid);

      // Zabezpieczenie przed wyścigiem: upewniamy się, że użytkownik nie zmienił się w trakcie asynchronicznego odczytu
      if (_currentUserUid != uid) {
        return;
      }

      _sets = loadedSets;
      _lastSessionResult = lastSession;
      _isLoading = false;
      _error = null;
    } catch (e) {
      if (_currentUserUid == uid) {
        _error = 'Błąd podczas ładowania danych: $e';
        _isLoading = false;
      }
    } finally {
      _loadingFuture = null;
    }

    notifyListeners();
  }

  /// Czyści dane poprzedniej sesji z pamięci po wylogowaniu.
  void clearUserData() {
    _sets = [];
    _lastSessionResult = null;
    _currentUserUid = null;
    _isLoading = false;
    _loadingFuture = null;
    _error = null;
    notifyListeners();
  }

  // ── Operacje na zestawach ──────────────────────────────────────────────

  /// Dodaje nowy zestaw fiszek.
  Future<void> addSet(FlashcardSet set) async {
    _sets.insert(0, set);
    notifyListeners();

    if (_currentUserUid != null) {
      final uid = _currentUserUid!;
      final op = _flashcardRepo.insertSet(set, uid);
      _trackOperation(op);
      try {
        await op;
        _error = null;
      } catch (e) {
        _error = 'Błąd zapisu zestawu: $e';
        notifyListeners();
        rethrow;
      }
    }
  }

  /// Aktualizuje istniejący zestaw.
  Future<void> updateSet(FlashcardSet updatedSet) async {
    final index = _sets.indexWhere((s) => s.id == updatedSet.id);
    if (index != -1) {
      _sets[index] = updatedSet;
      notifyListeners();
    }

    if (_currentUserUid != null) {
      final uid = _currentUserUid!;
      final op = _flashcardRepo.updateSet(updatedSet, ownerUid: uid);
      _trackOperation(op);
      try {
        await op;
        _error = null;
      } catch (e) {
        _error = 'Błąd aktualizacji zestawu: $e';
        notifyListeners();
        rethrow;
      }
    }
  }

  /// Usuwa zestaw o podanym [setId].
  Future<void> deleteSet(String setId) async {
    _sets.removeWhere((s) => s.id == setId);
    if (_lastSessionResult?.setId == setId) {
      _lastSessionResult = null;
    }
    notifyListeners();

    if (_currentUserUid != null) {
      final uid = _currentUserUid!;
      final op = _flashcardRepo.deleteSet(setId, ownerUid: uid);
      _trackOperation(op);
      try {
        await op;
        _error = null;
      } catch (e) {
        _error = 'Błąd usuwania zestawu: $e';
        notifyListeners();
        rethrow;
      }
    }
  }

  // ── Operacje na fiszkach ───────────────────────────────────────────────

  /// Dodaje nową fiszkę do wskazanego zestawu.
  Future<void> addCard(String setId, Flashcard card) async {
    final set = getSetById(setId);
    if (set != null) {
      set.cards.add(card);
      notifyListeners();
    }

    if (_currentUserUid != null) {
      final uid = _currentUserUid!;
      final op = _flashcardRepo.insertCard(setId, card, ownerUid: uid);
      _trackOperation(op);
      try {
        await op;
        _error = null;
      } catch (e) {
        _error = 'Błąd dodawania fiszki: $e';
        notifyListeners();
        rethrow;
      }
    }
  }

  /// Aktualizuje dane fiszki w zestawie.
  Future<void> updateCard(String setId, Flashcard updatedCard) async {
    final set = getSetById(setId);
    if (set != null) {
      final index = set.cards.indexWhere((c) => c.id == updatedCard.id);
      if (index != -1) {
        set.cards[index] = updatedCard;
        notifyListeners();
      }
    }

    if (_currentUserUid != null) {
      final uid = _currentUserUid!;
      final op = _flashcardRepo.updateCard(updatedCard, ownerUid: uid);
      _trackOperation(op);
      try {
        await op;
        _error = null;
      } catch (e) {
        _error = 'Błąd aktualizacji fiszki: $e';
        notifyListeners();
        rethrow;
      }
    }
  }

  /// Usuwa fiszkę o podanym [cardId] z zestawu.
  Future<void> deleteCard(String setId, String cardId) async {
    final set = getSetById(setId);
    if (set != null) {
      set.cards.removeWhere((c) => c.id == cardId);
      notifyListeners();
    }

    if (_currentUserUid != null) {
      final uid = _currentUserUid!;
      final op = _flashcardRepo.deleteCard(cardId, ownerUid: uid);
      _trackOperation(op);
      try {
        await op;
        _error = null;
      } catch (e) {
        _error = 'Błąd usuwania fiszki: $e';
        notifyListeners();
        rethrow;
      }
    }
  }

  /// Przełącza stan opanowania pojedynczej fiszki.
  Future<void> toggleCardMastery(String setId, String cardId) async {
    final set = getSetById(setId);
    if (set != null) {
      final card = set.cards.firstWhere((c) => c.id == cardId);
      card.isMastered = !card.isMastered;
      notifyListeners();

      if (_currentUserUid != null) {
        final uid = _currentUserUid!;
        final op = _flashcardRepo.updateCardMastery(
          cardId,
          card.isMastered,
          ownerUid: uid,
        );
        _trackOperation(op);
        try {
          await op;
          _error = null;
        } catch (e) {
          _error = 'Błąd zmiany statusu fiszki: $e';
          notifyListeners();
        }
      }
    }
  }

  // ── Rejestracja wyniku nauki ───────────────────────────────────────────

  /// Zapisuje wynik ukończonej sesji nauki i aktualizuje stan opanowania fiszek.
  Future<void> recordSessionResult(
    StudySessionResult result,
    Map<String, bool> cardMasteryUpdates,
  ) async {
    _lastSessionResult = result;
    final set = getSetById(result.setId);
    if (set != null) {
      set.lastStudied = result.completedAt;
      cardMasteryUpdates.forEach((cardId, isMastered) {
        try {
          final card = set.cards.firstWhere((c) => c.id == cardId);
          card.isMastered = isMastered;
        } catch (_) {}
      });
    }
    notifyListeners();

    if (_currentUserUid != null) {
      final uid = _currentUserUid!;
      final op = () async {
        await _sessionRepo.insertSession(result, uid);
        await _flashcardRepo.updateCardsMastery(
          cardMasteryUpdates,
          ownerUid: uid,
        );
        await _flashcardRepo.updateSetLastStudied(
          result.setId,
          result.completedAt,
          ownerUid: uid,
        );
      }();
      _trackOperation(op);
      try {
        await op;
        _error = null;
      } catch (e) {
        _error = 'Błąd zapisu wyniku sesji: $e';
        notifyListeners();
      }
    }
  }

  // ── Domyślne dane demonstracyjne ───────────────────────────────────────

  /// Tworzy zestawy demonstracyjne z unikalnymi identyfikatorami dla konta [uid].
  static List<FlashcardSet> createDefaultSetsForUser(String uid) {
    final prefix = '${uid}_';
    return createDefaultSets()
        .map(
          (set) => set.copyWith(
            id: '$prefix${set.id}',
            cards: set.cards
                .map((card) => card.copyWith(id: '$prefix${card.id}'))
                .toList(),
          ),
        )
        .toList();
  }

  static List<FlashcardSet> createDefaultSets() {
    return [
      FlashcardSet(
        id: '1',
        name: 'Angielski – Poziom B2',
        description: 'Zaawansowane słownictwo i przydatne idiomy na poziomie B2.',
        category: FlashcardCategory.languages,
        color: const Color(0xFF4F46E5),
        icon: Icons.translate_rounded,
        lastStudied: DateTime.now().subtract(const Duration(hours: 2)),
        cards: [
          Flashcard(
            id: '101',
            question: 'Co oznacza idiom „hit the nail on the head”?',
            answer: 'Trafić w samo sedno sprawy lub idealnie opisać problem.',
            isMastered: true,
          ),
          Flashcard(
            id: '102',
            question: 'Jak przetłumaczysz słowo „resilience”?',
            answer: 'Odporność psychiczna, sprężystość, zdolność do szybkiej regeneracji po trudnościach.',
            isMastered: true,
          ),
          Flashcard(
            id: '103',
            question: 'Co oznacza przymiotnik „ambiguous”?',
            answer: 'Niejednoznaczny, dwuznaczny, trudny do jednoznacznej interpretacji.',
            isMastered: false,
          ),
          Flashcard(
            id: '104',
            question: 'Jaka jest różnica w użyciu między „advice” a „advise”?',
            answer: '„Advice” to rzeczownik niepoliczalny (rada), a „advise” to czasownik (radzić, doradzać).',
            isMastered: true,
          ),
          Flashcard(
            id: '105',
            question: 'Co oznacza zwrot „bite the bullet”?',
            answer: 'Zacisnąć zęby i zmierzyć się z nieuniknioną, trudną sytuacją.',
            isMastered: false,
          ),
          Flashcard(
            id: '106',
            question: 'Jak przetłumaczysz przysłówek „comprehensively”?',
            answer: 'Kompleksowo, wyczerpująco, wszechstronnie.',
            isMastered: false,
          ),
        ],
      ),
      FlashcardSet(
        id: '2',
        name: 'Matematyka – Wzory',
        description: 'Kluczowe wzory z geometrii, algebry i analizy matematycznej.',
        category: FlashcardCategory.science,
        color: const Color(0xFF059669),
        icon: Icons.functions_rounded,
        lastStudied: DateTime.now().subtract(const Duration(days: 1)),
        cards: [
          Flashcard(
            id: '201',
            question: 'Jaki jest wzór na pole koła?',
            answer: 'P = π * r²',
            isMastered: true,
          ),
          Flashcard(
            id: '202',
            question: 'Jak brzmi twierdzenie Pitagorasa?',
            answer: 'W trójkącie prostokątnym: a² + b² = c² (suma kwadratów przyprostokątnych równa się kwadratowi przeciwprostokątnej).',
            isMastered: true,
          ),
          Flashcard(
            id: '203',
            question: 'Podaj wzór na wyróżnik równania kwadratowego (deltę).',
            answer: 'Δ = b² - 4ac',
            isMastered: true,
          ),
          Flashcard(
            id: '204',
            question: 'Jaki jest wzór na pole trójkąta dowolnego?',
            answer: 'P = (a * h) / 2',
            isMastered: true,
          ),
          Flashcard(
            id: '205',
            question: 'Ile wynosi suma kątów wewnętrznych w dowolnym trójkącie?',
            answer: '180 stopni (π radianów)',
            isMastered: false,
          ),
          Flashcard(
            id: '206',
            question: 'Ile wynosi pochodna funkcji f(x) = x²?',
            answer: 'f\'(x) = 2x',
            isMastered: false,
          ),
        ],
      ),
      FlashcardSet(
        id: '3',
        name: 'Historia Polski',
        description: 'Najważniejsze daty i wydarzenia od początków państwa do XX wieku.',
        category: FlashcardCategory.history,
        color: const Color(0xFFDC2626),
        icon: Icons.history_edu_rounded,
        lastStudied: DateTime.now().subtract(const Duration(days: 3)),
        cards: [
          Flashcard(
            id: '301',
            question: 'W którym roku odbył się Chrzest Polski?',
            answer: '966 rok (przyjęty przez Mieszka I)',
            isMastered: true,
          ),
          Flashcard(
            id: '302',
            question: 'Kiedy rozegrała się słynna Bitwa pod Grunwaldem?',
            answer: '15 lipca 1410 roku (zwycięstwo wojsk polsko-litewskich nad Krzyżakami)',
            isMastered: true,
          ),
          Flashcard(
            id: '303',
            question: 'W którym roku Sejm Czteroletni uchwalił Konstytucję 3 Maja?',
            answer: '1791 rok (pierwsza w Europie, druga na świecie nowoczesna konstytucja)',
            isMastered: false,
          ),
          Flashcard(
            id: '304',
            question: 'Kiedy Polska odzyskała niepodległość po 123 latach zaborów?',
            answer: '11 listopada 1918 roku',
            isMastered: true,
          ),
          Flashcard(
            id: '305',
            question: 'Kto był pierwszym koronowanym królem Polski i w którym roku?',
            answer: 'Bolesław I Chrobry, koronowany w 1025 roku w Gnieźnie.',
            isMastered: false,
          ),
          Flashcard(
            id: '306',
            question: 'Kiedy wybuchło Powstanie Warszawskie?',
            answer: '1 sierpnia 1944 roku o godzinie 17:00 (Godzina „W”).',
            isMastered: false,
          ),
        ],
      ),
      FlashcardSet(
        id: '4',
        name: 'Informatyka – Podstawy',
        description: 'Fundamenty programowania, sieci, architektury i baz danych.',
        category: FlashcardCategory.it,
        color: const Color(0xFF7C3AED),
        icon: Icons.code_rounded,
        lastStudied: DateTime.now().subtract(const Duration(days: 5)),
        cards: [
          Flashcard(
            id: '401',
            question: 'Co oznacza skrót CPU i jaka jest jego rola?',
            answer: 'Central Processing Unit – jednostka centralna odpowiedzialna za wykonywanie instrukcji programów.',
            isMastered: true,
          ),
          Flashcard(
            id: '402',
            question: 'Czym różni się pamięć RAM od pamięci masowej (SSD/HDD)?',
            answer: 'RAM to pamięć operacyjna, ulotna i szybka. Dysk SSD/HDD przechowuje dane w sposób trwały.',
            isMastered: true,
          ),
          Flashcard(
            id: '403',
            question: 'Co oznacza notacja O(1) w analizie złożoności algorytmów?',
            answer: 'Złożoność stała – czas wykonania operacji nie zależy od rozmiaru danych wejściowych.',
            isMastered: false,
          ),
          Flashcard(
            id: '404',
            question: 'Czym jest StatelessWidget we frameworku Flutter?',
            answer: 'Widgetem niezmiennym, który nie przechowuje mutowalnego stanu i opisuje część interfejsu wyłącznie na podstawie konfiguracji.',
            isMastered: true,
          ),
          Flashcard(
            id: '405',
            question: 'Co oznacza protokół HTTP i do czego służy?',
            answer: 'Hypertext Transfer Protocol – protokół warstwy aplikacji służący do przesyłania dokumentów hipertekstowych w sieci Web.',
            isMastered: false,
          ),
          Flashcard(
            id: '406',
            question: 'Jaką rolę pełnią indeksy w relacyjnych bazach danych?',
            answer: 'Przyspieszają operacje wyszukiwania i filtrowania danych kosztem dodatkowego miejsca na dysku oraz dłuższego zapisu.',
            isMastered: false,
          ),
        ],
      ),
      FlashcardSet(
        id: '5',
        name: 'Geografia – Stolice świata',
        description: 'Stolice państw ze wszystkich kontynentów.',
        category: FlashcardCategory.geography,
        color: const Color(0xFF0891B2),
        icon: Icons.public_rounded,
        lastStudied: DateTime.now().subtract(const Duration(days: 7)),
        cards: [
          Flashcard(
            id: '501',
            question: 'Jaka jest stolica Kanady?',
            answer: 'Ottawa',
            isMastered: true,
          ),
          Flashcard(
            id: '502',
            question: 'Jaka jest stolica Australii?',
            answer: 'Canberra (nie Sydney ani Melbourne)',
            isMastered: false,
          ),
          Flashcard(
            id: '503',
            question: 'Jaka jest stolica Japonii?',
            answer: 'Tokio',
            isMastered: true,
          ),
          Flashcard(
            id: '504',
            question: 'Jaka jest stolica Brazylii?',
            answer: 'Brasília (nie Rio de Janeiro ani São Paulo)',
            isMastered: false,
          ),
          Flashcard(
            id: '505',
            question: 'Jaka jest stolica Islandii?',
            answer: 'Reykjavík',
            isMastered: false,
          ),
          Flashcard(
            id: '506',
            question: 'Jaka jest stolica Egiptu?',
            answer: 'Kair',
            isMastered: true,
          ),
        ],
      ),
    ];
  }
}
