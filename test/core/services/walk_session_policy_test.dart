import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/models/walk_session.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/sensors_repo.dart';
import 'package:salud_ulv_app/src/core/services/motion_tracking/walk_movement_monitor.dart';
import 'package:salud_ulv_app/src/core/services/motion_tracking/walk_session_policy.dart';

// UC-202 · reglas de la sesión de caminata y detector de movimiento (Dart
// puro, con la hora inyectada: no se espera ningún minuto real).

void main() {
  final start = DateTime(2026, 5, 10, 9, 0);

  group('WalkSessionPolicy', () {
    late WalkSessionPolicy policy;

    setUp(() {
      policy = WalkSessionPolicy()..begin(start);
    });

    test('sin sesión no decide nada', () {
      policy.end();
      expect(
        policy.evaluate(start.add(const Duration(hours: 3))),
        WalkPolicyAction.none,
      );
    });

    test('en marcha: se pausa justo a los 5 min sin movimiento', () {
      expect(
        policy.evaluate(start.add(const Duration(minutes: 4, seconds: 59))),
        WalkPolicyAction.none,
      );
      expect(
        policy.evaluate(start.add(const Duration(minutes: 5))),
        WalkPolicyAction.pauseForInactivity,
      );
    });

    test('el movimiento reinicia la cuenta de inactividad', () {
      policy.markMovement(start.add(const Duration(minutes: 4)));
      expect(
        policy.evaluate(start.add(const Duration(minutes: 8))),
        WalkPolicyAction.none,
      );
      expect(
        policy.evaluate(start.add(const Duration(minutes: 9))),
        WalkPolicyAction.pauseForInactivity,
      );
    });

    group('pausada por inactividad', () {
      setUp(() => policy.pausedForInactivity());

      test('una ráfaga de pasos la reanuda', () {
        expect(
          policy.evaluate(
            start.add(const Duration(minutes: 10)),
            movementWhilePaused: true,
          ),
          WalkPolicyAction.resume,
        );
      });

      test('sin ráfaga espera', () {
        expect(
          policy.evaluate(start.add(const Duration(minutes: 20))),
          WalkPolicyAction.none,
        );
      });

      test('a los 30 min del último movimiento se detiene', () {
        expect(
          policy.evaluate(start.add(const Duration(minutes: 30))),
          WalkPolicyAction.stopForInactivity,
        );
      });

      test('la detención manda sobre la reanudación', () {
        expect(
          policy.evaluate(
            start.add(const Duration(minutes: 31)),
            movementWhilePaused: true,
          ),
          WalkPolicyAction.stopForInactivity,
        );
      });

      test('el movimiento en pausa no mueve el reloj de inactividad', () {
        policy.markMovement(start.add(const Duration(minutes: 20)));
        expect(
          policy.evaluate(start.add(const Duration(minutes: 30))),
          WalkPolicyAction.stopForInactivity,
        );
      });

      test('al reanudar, el conteo vuelve a empezar', () {
        policy.resumed(start.add(const Duration(minutes: 12)));
        expect(policy.pauseReason, WalkPauseReason.none);
        expect(
          policy.evaluate(start.add(const Duration(minutes: 16))),
          WalkPolicyAction.none,
        );
        expect(
          policy.evaluate(start.add(const Duration(minutes: 17))),
          WalkPolicyAction.pauseForInactivity,
        );
      });
    });

    group('pausa del usuario', () {
      setUp(() => policy.pausedByUser());

      test('es firme: ni reanuda ni se detiene por inactividad', () {
        final later = start.add(const Duration(hours: 5));
        expect(
          policy.evaluate(later, movementWhilePaused: true),
          WalkPolicyAction.none,
        );
      });

      test('el cambio de día sí la cierra', () {
        expect(
          policy.evaluate(DateTime(2026, 5, 11, 0, 0)),
          WalkPolicyAction.stopAtMidnight,
        );
      });
    });

    group('medianoche', () {
      test('a las 00:00 del día siguiente cierra la actividad', () {
        final late = WalkSessionPolicy()..begin(DateTime(2026, 5, 10, 23, 50));
        late.markMovement(DateTime(2026, 5, 10, 23, 59, 59));
        expect(
          late.evaluate(DateTime(2026, 5, 10, 23, 59, 59)),
          WalkPolicyAction.none,
        );
        expect(
          late.evaluate(DateTime(2026, 5, 11, 0, 0, 0)),
          WalkPolicyAction.stopAtMidnight,
        );
      });

      test('prevalece sobre las demás reglas', () {
        policy.pausedForInactivity();
        expect(
          policy.evaluate(
            DateTime(2026, 5, 11, 0, 5),
            movementWhilePaused: true,
          ),
          WalkPolicyAction.stopAtMidnight,
        );
      });

      test('cambiar de mes también cuenta como otro día', () {
        final endOfMonth = WalkSessionPolicy()
          ..begin(DateTime(2026, 5, 31, 23));
        expect(
          endOfMonth.evaluate(DateTime(2026, 6, 1, 0, 1)),
          WalkPolicyAction.stopAtMidnight,
        );
      });
    });

    test('los tiempos se pueden ajustar', () {
      final custom = WalkSessionPolicy(
        rules: const WalkSessionRules(
          pauseAfterInactivity: Duration(minutes: 1),
          stopAfterInactivity: Duration(minutes: 2),
        ),
      )..begin(start);
      expect(
        custom.evaluate(start.add(const Duration(minutes: 1))),
        WalkPolicyAction.pauseForInactivity,
      );
    });
  });

  group('WalkMovementMonitor', () {
    test('la primera lectura solo fija la referencia', () {
      final monitor = WalkMovementMonitor();
      expect(monitor.observe(steps: 500, distanceMeters: 300), isFalse);
    });

    test('pasos nuevos cuentan como movimiento', () {
      final monitor = WalkMovementMonitor()..reset();
      expect(monitor.observe(steps: 1, distanceMeters: 0), isTrue);
      expect(monitor.observe(steps: 1, distanceMeters: 0), isFalse);
    });

    test('avanzar en distancia cuenta aunque no haya pasos', () {
      final monitor = WalkMovementMonitor()..reset();
      expect(monitor.observe(steps: 0, distanceMeters: 3), isTrue);
    });

    test('un avance menor al mínimo es ruido de GPS', () {
      final monitor = WalkMovementMonitor()..reset();
      expect(monitor.observe(steps: 0, distanceMeters: 0.4), isFalse);
    });

    test('reset con totales previos no cuenta lo acumulado', () {
      final monitor = WalkMovementMonitor()
        ..reset(steps: 800, distanceMeters: 600);
      expect(monitor.observe(steps: 800, distanceMeters: 600), isFalse);
    });

    group('ráfaga con la actividad pausada', () {
      test('10 pasos en menos de 15 s es una ráfaga', () {
        final monitor = WalkMovementMonitor();
        var now = start;
        var steps = 100; // el podómetro ya traía pasos acumulados
        expect(monitor.observePausedSteps(steps, now), isFalse);
        var detected = false;
        for (var second = 1; second <= 10; second++) {
          now = now.add(const Duration(seconds: 1));
          steps += 1;
          detected = monitor.observePausedSteps(steps, now);
        }
        expect(detected, isTrue);
      });

      test('pasos aislados repartidos en el tiempo no lo son', () {
        final monitor = WalkMovementMonitor();
        var now = start;
        var steps = 0;
        var detected = false;
        for (var minute = 0; minute < 10; minute++) {
          for (var second = 0; second < 60; second += 5) {
            now = now.add(const Duration(seconds: 5));
            if (second == 0) steps += 3; // 3 pasos por minuto
            detected = detected || monitor.observePausedSteps(steps, now);
          }
        }
        expect(detected, isFalse);
      });

      test('clearBurst descarta lo anterior', () {
        final monitor = WalkMovementMonitor();
        monitor.observePausedSteps(0, start);
        monitor.observePausedSteps(8, start.add(const Duration(seconds: 5)));
        monitor.clearBurst();
        expect(
          monitor.observePausedSteps(12, start.add(const Duration(seconds: 6))),
          isFalse,
          reason: 'tras limpiar, 12 es la nueva referencia',
        );
      });
    });
  });

  group('limitRoutePoints', () {
    List<Coordinates> route(int count) => [
      for (var i = 0; i < count; i++)
        Coordinates(latitude: i.toDouble(), longitude: -i.toDouble()),
    ];

    test('una ruta corta no se toca', () {
      final points = route(100);
      expect(limitRoutePoints(points), same(points));
    });

    test('una ruta larga se reduce al máximo y conserva inicio y final', () {
      final points = route(18000); // ~10 h de muestras cada 2 s
      final limited = limitRoutePoints(points);

      expect(limited, hasLength(1500));
      expect(limited.first.latitude, 0);
      expect(limited.last.latitude, 17999);
    });

    test('conserva el orden de la ruta', () {
      final limited = limitRoutePoints(route(5000), maxPoints: 100);
      for (var i = 1; i < limited.length; i++) {
        expect(limited[i].latitude, greaterThan(limited[i - 1].latitude));
      }
    });

    test('un máximo inválido devuelve la ruta tal cual', () {
      final points = route(10);
      expect(limitRoutePoints(points, maxPoints: 1), same(points));
    });
  });

  group('WalkSessionSnapshot', () {
    test('toMap / fromMap conservan los datos, incluida la ruta', () {
      const original = WalkSessionSnapshot(
        phase: WalkSessionPhase.paused,
        pauseReason: WalkPauseReason.inactivity,
        elapsed: Duration(minutes: 12, seconds: 5),
        distanceMeters: 1432.5,
        steps: 1900,
        caloriesBurned: 61.2,
        route: [],
      );
      final copy = WalkSessionSnapshot.fromMap(original.toMap());
      expect(copy.phase, WalkSessionPhase.paused);
      expect(copy.pauseReason, WalkPauseReason.inactivity);
      expect(copy.elapsed, const Duration(minutes: 12, seconds: 5));
      expect(copy.distanceMeters, 1432.5);
      expect(copy.steps, 1900);
      expect(copy.route, isEmpty);
    });

    test('valores no finitos no rompen el envío (JSON no admite NaN)', () {
      final map = const WalkSessionSnapshot(
        distanceMeters: double.nan,
        caloriesBurned: double.infinity,
      ).toMap();
      expect(map['distanceMeters'], isNull);
      expect(map['caloriesBurned'], isNull);
    });

    test('un mensaje incompleto no lanza excepción', () {
      final snapshot = WalkSessionSnapshot.fromMap({});
      expect(snapshot.phase, WalkSessionPhase.idle);
      expect(snapshot.isActive, isFalse);
    });
  });
}
