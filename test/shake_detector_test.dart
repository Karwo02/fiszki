import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:flashlearn/services/shake_detector.dart';

void main() {
  group('ShakeDetector – Wykrywanie potrząśnięcia z akcelerometru', () {
    test('Oblicza wypadkowe przyspieszenie sqrt(x*x + y*y + z*z)', () {
      expect(AccelerationSample.calculateMagnitude(3, 4, 0), closeTo(5.0, 1e-6));
      expect(AccelerationSample.calculateMagnitude(0, 0, 0), equals(0.0));
      expect(
        AccelerationSample.calculateMagnitude(6, 8, 10),
        closeTo(14.1421356, 1e-5),
      );
    });

    test('Ignoruje niewielkie ruchy oraz trzymanie telefonu w dłoni', () {
      var shakeCount = 0;
      final detector = ShakeDetector(onShake: () => shakeCount++);
      final t0 = DateTime(2026, 12, 15, 12, 0, 0);

      final samples = [
        AccelerationSample(x: 0.2, y: -0.3, z: 0.1, timestamp: t0),
        AccelerationSample(
          x: 2.5,
          y: 1.8,
          z: -1.2,
          timestamp: t0.add(const Duration(milliseconds: 120)),
        ),
        AccelerationSample(
          x: -3.0,
          y: 4.0,
          z: 2.0,
          timestamp: t0.add(const Duration(milliseconds: 260)),
        ),
        AccelerationSample(
          x: 6.0,
          y: 6.0,
          z: 5.0, // ~9.85 < 11.0
          timestamp: t0.add(const Duration(milliseconds: 400)),
        ),
      ];

      for (final s in samples) {
        expect(detector.processSample(s), isFalse);
      }
      expect(shakeCount, equals(0));
    });

    test('Pojedynczy przypadkowy impuls powyżej progu nie wyzwala tasowania', () {
      var shakeCount = 0;
      final detector = ShakeDetector(onShake: () => shakeCount++);
      final t0 = DateTime(2026, 12, 15, 12, 0, 0);

      // Jeden mocny impuls
      expect(
        detector.processSample(
          AccelerationSample(x: 14.0, y: 0.0, z: 0.0, timestamp: t0),
        ),
        isFalse,
      );
      // Po wygaśnięciu okna (700ms) kolejny pojedynczy impuls również resetuje licznik
      expect(
        detector.processSample(
          AccelerationSample(
            x: 15.0,
            y: 0.0,
            z: 0.0,
            timestamp: t0.add(const Duration(milliseconds: 850)),
          ),
        ),
        isFalse,
      );

      expect(shakeCount, equals(0));
    });

    test('Wykrywa wyraźne potrząśnięcie z dwóch impulsów X/Y/Z w oknie czasowym', () {
      var shakeCount = 0;
      final detector = ShakeDetector(onShake: () => shakeCount++);
      final t0 = DateTime(2026, 12, 15, 12, 0, 0);

      // Pierwszy impuls
      expect(
        detector.processSample(
          AccelerationSample(x: 12.0, y: 3.0, z: 2.0, timestamp: t0),
        ),
        isFalse,
      );
      // Drugi impuls po 180ms
      expect(
        detector.processSample(
          AccelerationSample(
            x: -11.0,
            y: 5.0,
            z: 4.0,
            timestamp: t0.add(const Duration(milliseconds: 180)),
          ),
        ),
        isTrue,
      );

      expect(shakeCount, equals(1));
    });

    test('Chroni przed wielokrotnym wywołaniem w ramach jednego impulsu i podczas cooldown', () {
      var shakeCount = 0;
      final detector = ShakeDetector(
        onShake: () => shakeCount++,
        cooldown: const Duration(milliseconds: 1500),
      );
      final t0 = DateTime(2026, 12, 15, 12, 0, 0);

      // Próbki z jednego impulsu co 20ms (< minPeakInterval 100ms) nie liczą się jako 2 szczyty
      expect(
        detector.processSample(
          AccelerationSample(x: 15.0, y: 0, z: 0, timestamp: t0),
        ),
        isFalse,
      );
      expect(
        detector.processSample(
          AccelerationSample(
            x: 16.0,
            y: 0,
            z: 0,
            timestamp: t0.add(const Duration(milliseconds: 40)),
          ),
        ),
        isFalse,
      );
      expect(shakeCount, equals(0));

      // Drugi wyraźny impuls po 150ms -> wykrywa 1 potrząśnięcie
      expect(
        detector.processSample(
          AccelerationSample(
            x: -15.0,
            y: 0,
            z: 0,
            timestamp: t0.add(const Duration(milliseconds: 150)),
          ),
        ),
        isTrue,
      );
      expect(shakeCount, equals(1));

      // Kolejne silne impulsy w trakcie cooldown (< 1500ms) są ignorowane
      expect(
        detector.processSample(
          AccelerationSample(
            x: 20.0,
            y: 0,
            z: 0,
            timestamp: t0.add(const Duration(milliseconds: 400)),
          ),
        ),
        isFalse,
      );
      expect(
        detector.processSample(
          AccelerationSample(
            x: -20.0,
            y: 0,
            z: 0,
            timestamp: t0.add(const Duration(milliseconds: 700)),
          ),
        ),
        isFalse,
      );
      expect(shakeCount, equals(1));

      // Po upływie cooldownu kolejne potrząśnięcie znów działa
      expect(
        detector.processSample(
          AccelerationSample(
            x: 14.0,
            y: 0,
            z: 0,
            timestamp: t0.add(const Duration(milliseconds: 1700)),
          ),
        ),
        isFalse,
      );
      expect(
        detector.processSample(
          AccelerationSample(
            x: -14.0,
            y: 0,
            z: 0,
            timestamp: t0.add(const Duration(milliseconds: 1900)),
          ),
        ),
        isTrue,
      );
      expect(shakeCount, equals(2));
    });

    test('Wyłączenie detektora ignoruje kolejne odczyty i resetuje stan', () {
      var shakeCount = 0;
      final detector = ShakeDetector(onShake: () => shakeCount++);
      final t0 = DateTime(2026, 12, 15, 12, 0, 0);

      detector.setEnabled(false);
      expect(detector.isEnabled, isFalse);

      expect(
        detector.processSample(
          AccelerationSample(x: 15.0, y: 0, z: 0, timestamp: t0),
        ),
        isFalse,
      );
      expect(
        detector.processSample(
          AccelerationSample(
            x: -15.0,
            y: 0,
            z: 0,
            timestamp: t0.add(const Duration(milliseconds: 150)),
          ),
        ),
        isFalse,
      );
      expect(shakeCount, equals(0));

      detector.setEnabled(true);
      expect(
        detector.processSample(
          AccelerationSample(
            x: 15.0,
            y: 0,
            z: 0,
            timestamp: t0.add(const Duration(milliseconds: 300)),
          ),
        ),
        isFalse,
      );
      expect(
        detector.processSample(
          AccelerationSample(
            x: -15.0,
            y: 0,
            z: 0,
            timestamp: t0.add(const Duration(milliseconds: 450)),
          ),
        ),
        isTrue,
      );
      expect(shakeCount, equals(1));
    });

    test('Zarządza subskrypcją strumienia i bezpiecznie obsługuje niedostępny sensor', () async {
      var shakeCount = 0;
      var unavailableCalled = false;
      final controller = StreamController<AccelerationSample>.broadcast();

      final detector = ShakeDetector(
        onShake: () => shakeCount++,
        streamFactory: () => controller.stream,
        onSensorUnavailable: () => unavailableCalled = true,
      );

      // Start i zabezpieczenie przed duplikacją subskrypcji
      detector.start();
      detector.start();
      expect(detector.isListening, isTrue);

      final t0 = DateTime(2026, 12, 15, 12, 0, 0);
      controller.add(AccelerationSample(x: 14, y: 0, z: 0, timestamp: t0));
      controller.add(
        AccelerationSample(
          x: -14,
          y: 0,
          z: 0,
          timestamp: t0.add(const Duration(milliseconds: 160)),
        ),
      );
      await Future<void>.delayed(Duration.zero);
      expect(shakeCount, equals(1));

      // Błąd sensora (np. NO_SENSOR na urządzeniu)
      controller.addError(StateError('NO_SENSOR'));
      await Future<void>.delayed(Duration.zero);

      expect(unavailableCalled, isTrue);
      expect(detector.isSensorAvailable, isFalse);
      expect(detector.isListening, isFalse);

      await detector.dispose();
      await controller.close();
    });
  });
}
