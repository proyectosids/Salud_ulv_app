// CAMBIO (cálculos): pruebas de las fórmulas de actividades (archivo nuevo).
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:salud_ulv_app/src/core/services/exercise_services.dart';
import 'package:salud_ulv_app/src/core/services/motion_tracking/activity_distance.dart';
import 'package:salud_ulv_app/src/core/services/motion_tracking/location_track_filter.dart';
import 'package:salud_ulv_app/src/core/services/motion_tracking/recent_movement.dart';

void main() {
  const halfHour = Duration(minutes: 30);

  group('calorías', () {
    test('por MET: MET × 3.5 × kg / 200 por minuto', () {
      expect(
        calculateCalories(elapsed: halfHour, weightKg: 70, met: 3.5),
        closeTo(128.625, 0.001),
      );
    });

    test('caminata y running dependen de la velocidad', () {
      double kcal(double km, double k) => calculateCaloriesBySpeed(
        distanceMeters: km * 1000,
        elapsed: halfHour,
        weightKg: 70,
        k: k,
      );

      expect(kcal(1.5, walkingOxygenPerMeterMinute), closeTo(89.25, 0.001));
      expect(kcal(3, walkingOxygenPerMeterMinute), closeTo(141.75, 0.001));
      expect(kcal(4, runningOxygenPerMeterMinute), closeTo(316.75, 0.001));
      expect(kcal(6, runningOxygenPerMeterMinute), closeTo(456.75, 0.001));
    });

    test('MET de ciclismo según la velocidad', () {
      expect(
        [
          0.0,
          2.9,
          3.0,
          16.0,
          16.1,
          20.0,
          23.0,
          26.0,
          32.2,
          double.nan,
        ].map(cyclingMet),
        [1.3, 1.3, 4.0, 4.0, 6.8, 8.0, 10.0, 12.0, 16.8, 1.3],
      );
    });

    test('ciclismo: bajar la velocidad no resta calorías ya sumadas', () {
      final calories = CyclingCalories();
      calories.add(
        elapsed: const Duration(minutes: 20),
        speedKmh: 16.2,
        weightKg: 70,
      );
      expect(calories.total, closeTo(166.6, 0.001));

      calories.add(
        elapsed: const Duration(minutes: 21),
        speedKmh: 10,
        weightKg: 70,
      );
      expect(calories.total, closeTo(166.6 + 4.9, 0.001));
    });

    test('usa el peso registrado y 70 kg si no hay uno válido', () {
      expect(weightForCalories(82.5), 82.5);
      expect(weightForCalories(null), 70);
      expect(weightForCalories(0), 70);
    });
  });

  group('ritmo', () {
    test('admite ciclismo rápido y descarta valores imposibles', () {
      expect(
        calculatePace(const Duration(minutes: 12), 7000), // 35 km/h
        closeTo(1.714, 0.001),
      );
      expect(calculatePace(const Duration(seconds: 30), 1000), 0);
      expect(calculatePace(const Duration(minutes: 40), 1000), 0);
    });
  });

  group('cronómetro', () {
    test('mide con el reloj y no cuenta las pausas', () {
      var now = DateTime(2026, 1, 1, 8);
      final timer = ExerciseTimer(clock: () => now)..start();
      addTearDown(timer.dispose);

      // Pasa el tiempo sin que llegue ningún aviso del temporizador.
      now = now.add(const Duration(minutes: 10));
      expect(timer.elapsed, const Duration(minutes: 10));

      timer.pause();
      now = now.add(const Duration(minutes: 5));
      expect(timer.elapsed, const Duration(minutes: 10));

      timer.resume();
      now = now.add(const Duration(seconds: 90));
      expect(timer.elapsed, const Duration(minutes: 11, seconds: 30));
    });
  });

  group('distancia', () {
    test('al volver la señal no cuenta dos veces lo estimado', () {
      final distance = ActivityDistance()..addGps(100);
      distance.addEstimate(40);
      expect(distance.total, 140);

      distance.addGps(150);
      expect(distance.total, 150);
      distance.addGps(170);
      expect(distance.total, 170);
    });

    test('nunca disminuye', () {
      final distance = ActivityDistance()..addGps(100);
      distance.addEstimate(80);
      distance.addGps(110);
      expect(distance.total, 180);
      distance.addGps(130);
      expect(distance.total, 200);
    });

    test('tras una pausa no se descuenta lo estimado antes', () {
      final distance = ActivityDistance()..addGps(100);
      distance.addEstimate(30);
      distance.closeSegment();
      distance.addGps(120);
      expect(distance.total, 150);
    });
  });

  group('ventana reciente', () {
    test('mide solo los últimos 15 segundos', () {
      final recent = RecentMovement();
      // 30 s a 1 m/s y después 30 s a 3 m/s.
      for (var s = 2; s <= 60; s += 2) {
        recent.add(
          Duration(seconds: s),
          s <= 30 ? s.toDouble() : 30 + (s - 30) * 3,
        );
      }

      expect(recent.duration, const Duration(seconds: 16));
      expect(recent.speedKmh, closeTo(10.8, 0.001));
    });
  });

  group('filtro GPS', () {
    final start = DateTime(2026, 1, 1, 8);

    LocationTrackPoint point(
      double meters,
      int second, {
      double altitude = 0,
    }) => LocationTrackPoint(
      latitude: 20 + meters / 111194.9,
      longitude: -99,
      altitude: altitude,
      accuracy: 5,
      timestamp: start.add(Duration(seconds: second)),
      reportedSpeed: 3,
    );

    LocationTrackFilter filter() => LocationTrackFilter(
      minimumDisplacement: 2,
      maximumAccuracy: 25,
      maximumSpeed: 8.5,
    );

    test('cuenta una subida gradual', () {
      final track = filter();
      // 15 minutos a 3 m/s con 5 % de pendiente: 135 m de subida.
      for (var s = 0; s <= 900; s += 2) {
        track.update(point(s * 3, s, altitude: s * 3 * 0.05));
      }

      expect(track.elevationGain, closeTo(135, 6));
    });

    test('en plano el ruido de altitud casi no inventa desnivel', () {
      final track = filter();
      final random = math.Random(3);
      for (var s = 0; s <= 900; s += 2) {
        track.update(
          point(s * 3, s, altitude: 100 + (random.nextDouble() - 0.5) * 6),
        );
      }

      expect(track.elevationGain, lessThan(10));
    });

    test('lo recorrido en pausa no se suma', () {
      final track = filter()
        ..update(point(0, 0))
        ..update(point(30, 10));

      track.breakSegment(); // pausa y reanudación
      track.update(point(530, 600));
      track.update(point(540, 604));

      expect(track.distance, closeTo(40, 0.5));
    });
  });
}
