import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:sensors_plus/sensors_plus.dart';

/// Pojedynczy odczyt przyspieszenia liniowego w osiach X, Y i Z (w m/s²).
@immutable
class AccelerationSample {
  const AccelerationSample({
    required this.x,
    required this.y,
    required this.z,
    required this.timestamp,
  });

  final double x;
  final double y;
  final double z;
  final DateTime timestamp;

  /// Wypadkowa wartość przyspieszenia: `sqrt(x*x + y*y + z*z)`.
  double get magnitude => calculateMagnitude(x, y, z);

  /// Oblicza wartość wypadkowego wektora przyspieszenia w trzech osiach.
  static double calculateMagnitude(double x, double y, double z) {
    return math.sqrt(x * x + y * y + z * z);
  }
}

/// Detektor potrząśnięcia urządzeniem mobilnym oparty na akcelerometrze (`sensors_plus`).
///
/// Oddziela logikę przetwarzania odczytów X/Y/Z od warstwy interfejsu Fluttera,
/// dzięki czemu może być w pełni testowany jednostkowo na kontrolowanych próbkach.
class ShakeDetector {
  ShakeDetector({
    required this.onShake,
    this.shakeThreshold = defaultShakeThreshold,
    this.minShakeCount = defaultMinShakeCount,
    this.shakeWindow = defaultShakeWindow,
    this.minPeakInterval = defaultMinPeakInterval,
    this.cooldown = defaultCooldown,
    this.samplingPeriod = SensorInterval.gameInterval,
    this.streamFactory,
    this.onSensorUnavailable,
    bool enabled = true,
  }) : _isEnabled = enabled;

  /// Domyślny próg przyspieszenia wypadkowego bez grawitacji (m/s²).
  static const double defaultShakeThreshold = 11.0;

  /// Domyślna minimalna liczba szczytów przyspieszenia wymaganych do uznania ruchu za potrząśnięcie.
  static const int defaultMinShakeCount = 2;

  /// Domyślne okno czasowe zbierania impulsów jednego potrząśnięcia.
  static const Duration defaultShakeWindow = Duration(milliseconds: 700);

  /// Domyślny minimalny odstęp między kolejnymi impulsami, zapobiegający liczeniu jednego długiego ruchu wielokrotnie.
  static const Duration defaultMinPeakInterval = Duration(milliseconds: 100);

  /// Domyślny czas blokady po wykryciu potrząśnięcia.
  static const Duration defaultCooldown = Duration(milliseconds: 1500);

  /// Wywołanie zwrotne po wykryciu potrząśnięcia.
  final VoidCallback onShake;

  /// Wywołanie zwrotne, gdy sensor okaże się niedostępny na urządzeniu.
  final VoidCallback? onSensorUnavailable;

  /// Konfigurowalny próg przyspieszenia wypadkowego w m/s².
  final double shakeThreshold;

  /// Minimalna liczba wyraźnych impulsów w oknie [shakeWindow].
  final int minShakeCount;

  /// Maksymalny czas między pierwszym a kolejnym impulsem jednego potrząśnięcia.
  final Duration shakeWindow;

  /// Minimalny odstęp czasu między dwoma kolejnymi impulsami.
  final Duration minPeakInterval;

  /// Czas blokady po wykryciu potrząśnięcia.
  final Duration cooldown;

  /// Okres próbkowania akcelerometru.
  final Duration samplingPeriod;

  /// Opcjonalna fabryka strumienia próbek (do wstrzykiwania kontrolowanych danych w testach).
  final Stream<AccelerationSample> Function()? streamFactory;

  StreamSubscription<AccelerationSample>? _subscription;
  bool _isEnabled;
  bool _isDisposed = false;
  bool _isSensorAvailable = true;

  int _peakCount = 0;
  DateTime? _lastPeakAt;
  DateTime? _lastShakeAt;

  /// Czy detektor aktualnie nasłuchuje strumienia sensora.
  bool get isListening => _subscription != null && !_isDisposed;

  /// Czy wykrywanie potrząśnięcia jest włączone.
  bool get isEnabled => _isEnabled;

  /// Czy sensor jest dostępny (nie zgłosił błędu braku sprzętu).
  bool get isSensorAvailable => _isSensorAvailable;

  /// Włącza lub wyłącza detekcję potrząśnięcia.
  void setEnabled(bool enabled) {
    _isEnabled = enabled;
    if (!enabled) {
      _resetPeakState();
    }
  }

  /// Rozpoczyna nasłuchiwanie strumienia akcelerometru (zapobiega dublowaniu subskrypcji).
  void start() {
    if (_isDisposed || !_isEnabled || _subscription != null) return;

    try {
      final stream = streamFactory != null
          ? streamFactory!()
          : userAccelerometerEventStream(samplingPeriod: samplingPeriod).map(
              (event) => AccelerationSample(
                x: event.x,
                y: event.y,
                z: event.z,
                timestamp: event.timestamp,
              ),
            );

      _subscription = stream.listen(
        processSample,
        onError: (Object error, StackTrace stackTrace) {
          _isSensorAvailable = false;
          stop();
          onSensorUnavailable?.call();
        },
        cancelOnError: true,
      );
    } catch (_) {
      _isSensorAvailable = false;
      _subscription = null;
      onSensorUnavailable?.call();
    }
  }

  /// Zatrzymuje nasłuchiwanie strumienia i czyści stan bieżącego potrząśnięcia.
  Future<void> stop() async {
    _resetPeakState();
    final sub = _subscription;
    _subscription = null;
    if (sub != null) {
      await sub.cancel();
    }
  }

  /// Trwale zwalnia zasoby detektora przy zamykaniu ekranu.
  Future<void> dispose() async {
    _isDisposed = true;
    await stop();
  }

  /// Analizuje pojedynczy odczyt X, Y, Z. Zwraca `true`, jeśli wykryto potrząśnięcie.
  @visibleForTesting
  bool processSample(AccelerationSample sample) {
    if (_isDisposed || !_isEnabled) return false;

    final timestamp = sample.timestamp;

    // Okres blokady (cooldown) po ostatnim wykrytym potrząśnięciu
    if (_lastShakeAt != null &&
        timestamp.difference(_lastShakeAt!) < cooldown) {
      _resetPeakState();
      return false;
    }

    final magnitude = sample.magnitude;
    if (magnitude < shakeThreshold) {
      // Jeśli okno czasowe wygasło między impulsami, zerujemy licznik
      if (_lastPeakAt != null &&
          timestamp.difference(_lastPeakAt!) > shakeWindow) {
        _resetPeakState();
      }
      return false;
    }

    if (_lastPeakAt != null) {
      final sinceLastPeak = timestamp.difference(_lastPeakAt!);
      if (sinceLastPeak > shakeWindow) {
        _peakCount = 0;
      } else if (sinceLastPeak < minPeakInterval) {
        // Ignorujemy kolejne próbki z tego samego pojedynczego impulsu
        return false;
      }
    }

    _peakCount += 1;
    _lastPeakAt = timestamp;

    if (_peakCount >= minShakeCount) {
      _resetPeakState();
      _lastShakeAt = timestamp;
      onShake();
      return true;
    }

    return false;
  }

  void _resetPeakState() {
    _peakCount = 0;
    _lastPeakAt = null;
  }
}
