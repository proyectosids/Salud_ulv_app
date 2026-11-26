import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/services/motion_tracking/auto_walk_detector.dart';

// UC-202 · detector de caminata del modo automático (Dart puro, hora inyectada).

void main() {
  final t0 = DateTime(2026, 5, 10, 9, 0);

  // Camina `seconds` segundos a `perSecond` pasos por segundo y devuelve el
  // segundo en que se detectó la caminata (o null si nunca).
  int? walk(
    AutoWalkDetector detector, {
    required int seconds,
    int perSecond = 2,
    int startTotal = 0,
    DateTime? from,
  }) {
    var total = startTotal;
    final origin = from ?? t0;
    for (var second = 1; second <= seconds; second++) {
      total += perSecond;
      if (detector.observe(total, origin.add(Duration(seconds: second)))) {
        return second;
      }
    }
    return null;
  }

  group('AutoWalkDetector', () {
    late AutoWalkDetector detector;

    setUp(() {
      detector = AutoWalkDetector();
      detector.observe(0, t0); // referencia inicial del podómetro
    });

    test('la primera lectura solo fija la referencia', () {
      final fresh = AutoWalkDetector();
      expect(fresh.observe(5000, t0), isFalse);
    });

    test('caminar de verdad (2 pasos/s) se detecta en unos 10 segundos', () {
      expect(walk(detector, seconds: 30), 10);
    });

    test('justo antes del umbral todavía no se detecta', () {
      var total = 0;
      var detected = false;
      for (var second = 1; second <= 9; second++) {
        total += 2; // 18 pasos en 9 s
        detected = detector.observe(total, t0.add(Duration(seconds: second)));
      }
      expect(detected, isFalse);
    });

    test('pasos sueltos repartidos en minutos nunca lo disparan', () {
      var total = 0;
      var detected = false;
      for (var step = 1; step <= 40; step++) {
        total += 1; // un paso cada 20 s durante ~13 min
        detected =
            detected ||
            detector.observe(total, t0.add(Duration(seconds: step * 20)));
      }
      expect(detected, isFalse);
    });

    test('un paso lento (15 pasos en 30 s) no basta', () {
      var total = 0;
      var detected = false;
      for (var tick = 1; tick <= 60; tick++) {
        total += 1; // 1 paso cada 2 s
        detected =
            detected ||
            detector.observe(total, t0.add(Duration(seconds: tick * 2)));
      }
      expect(detected, isFalse);
    });

    test('un salto grande tras una pausa larga no cuenta', () {
      // Los pasos llegaron de golpe, pero no se sabe cuándo ocurrieron.
      expect(
        detector.observe(150, t0.add(const Duration(minutes: 5))),
        isFalse,
      );
    });

    test('un salto grande dentro de la ventana sí cuenta', () {
      expect(detector.observe(25, t0.add(const Duration(seconds: 8))), isTrue);
    });

    test('si el total del podómetro baja se toma como nueva referencia', () {
      walk(detector, seconds: 8); // 16 pasos
      expect(detector.observe(3, t0.add(const Duration(seconds: 9))), isFalse);
      // Hacen falta otros 20 pasos desde la nueva referencia.
      expect(
        walk(
          detector,
          seconds: 9,
          startTotal: 3,
          from: t0.add(const Duration(seconds: 9)),
        ),
        isNull,
      );
    });

    test('reset descarta el avance acumulado', () {
      walk(detector, seconds: 8); // 16 pasos, casi
      detector.reset();
      detector.observe(100, t0.add(const Duration(seconds: 9)));
      expect(
        walk(
          detector,
          seconds: 9,
          startTotal: 100,
          from: t0.add(const Duration(seconds: 9)),
        ),
        isNull,
        reason: '18 pasos desde la nueva referencia no alcanzan',
      );
    });

    test('tras detectar, vuelve a contar desde cero', () {
      expect(walk(detector, seconds: 30), 10);
      // Los siguientes 10 s (20 pasos más) vuelven a disparar solo si siguen.
      final again = walk(
        detector,
        seconds: 30,
        startTotal: 20,
        from: t0.add(const Duration(seconds: 10)),
      );
      expect(again, isNotNull);
    });

    test('el umbral y la ventana se pueden ajustar', () {
      final strict = AutoWalkDetector(
        requiredSteps: 40,
        window: const Duration(seconds: 60),
      )..observe(0, t0);
      expect(walk(strict, seconds: 60), 20);
    });
  });

  group('AutoWalkDetector · esperar calma tras detener a mano', () {
    late AutoWalkDetector detector;

    setUp(() {
      detector = AutoWalkDetector()..reset(requireCalm: true, now: t0);
      detector.observe(100, t0); // referencia del podómetro
    });

    test('si la persona sigue caminando no se inicia otra actividad', () {
      expect(walk(detector, seconds: 120, startTotal: 100), isNull);
    });

    test('tras 3 min sin pasos, caminar de nuevo sí la inicia', () {
      walk(detector, seconds: 30, startTotal: 100); // sigue caminando un rato
      final afterPause = t0.add(const Duration(minutes: 5));
      expect(
        walk(detector, seconds: 30, startTotal: 160, from: afterPause),
        10,
      );
    });

    test('una pausa corta (1 min) no basta', () {
      walk(detector, seconds: 30, startTotal: 100);
      final afterShortPause = t0.add(const Duration(seconds: 30 + 60));
      expect(
        walk(detector, seconds: 30, startTotal: 160, from: afterShortPause),
        isNull,
      );
    });

    test('si los primeros pasos llegan pasada la calma, se detecta normal', () {
      final late = t0.add(const Duration(minutes: 4));
      expect(walk(detector, seconds: 30, startTotal: 100, from: late), 10);
    });

    test('sin pedir calma, no hay espera', () {
      final plain = AutoWalkDetector()..reset();
      plain.observe(0, t0);
      expect(walk(plain, seconds: 30), 10);
    });
  });
}
