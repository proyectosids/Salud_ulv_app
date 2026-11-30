// DATOS DE UNA ACTIVIDAD PARA MOSTRARLA (archivo nuevo)
//
// Lo que necesitan la pantalla "Resumen de actividad" (antes de guardar) y la
// imagen para compartir (recién guardada o desde las pantallas de progreso).

import 'package:latlong2/latlong.dart';
import 'package:salud_ulv_app/src/core/models/exercise_categories.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';

class ActivitySummary {
  const ActivitySummary({
    required this.categoryID,
    required this.startedAt,
    required this.duration,
    required this.distanceMeters,
    this.calories,
    this.steps,
    this.avgPace,
    this.cadence,
    this.avgSpeed,
    this.elevationGain,
    this.route = const [],
  });

  /// De una actividad ya guardada.
  factory ActivitySummary.fromActivity(
    IAerobics activity, {
    List<LatLng> route = const [],
  }) {
    final (categoryID, steps, avgSpeed) = switch (activity) {
      Walk walk => (ExerciseCategoryIds.walk, walk.steps, null),
      Running run => (ExerciseCategoryIds.running, null, run.avgSpeed),
      Cycling ride => (ExerciseCategoryIds.cycling, null, ride.avgSpeed),
      _ => throw StateError('Ejercicio no admitido: $activity'),
    };

    return ActivitySummary(
      categoryID: categoryID,
      startedAt: activity.registeredAt,
      duration: activity.duration ?? Duration.zero,
      distanceMeters: activity.distance ?? 0,
      calories: activity.caloriesBurned,
      steps: steps,
      avgPace: activity.avgPace,
      cadence: activity.avgCadence,
      avgSpeed: avgSpeed,
      elevationGain: activity.elevationGain,
      route: route,
    );
  }

  /// ExerciseCategoryIds.
  final int categoryID;

  /// Cuándo empezó; null si todavía no se sabe.
  final DateTime? startedAt;

  final Duration duration;
  final double distanceMeters;
  final double? calories;

  /// Solo caminata.
  final int? steps;

  /// Minutos por kilómetro.
  final double? avgPace;

  /// Pasos por minuto.
  final double? cadence;

  /// Metros por segundo (running y ciclismo).
  final double? avgSpeed;

  /// Metros de subida.
  final double? elevationGain;

  /// Puntos GPS válidos del recorrido, en orden.
  final List<LatLng> route;

  ActivitySummary copyWith({
    DateTime? startedAt,
    double? elevationGain,
    List<LatLng>? route,
  }) {
    return ActivitySummary(
      categoryID: categoryID,
      startedAt: startedAt ?? this.startedAt,
      duration: duration,
      distanceMeters: distanceMeters,
      calories: calories,
      steps: steps,
      avgPace: avgPace,
      cadence: cadence,
      avgSpeed: avgSpeed,
      elevationGain: elevationGain ?? this.elevationGain,
      route: route ?? this.route,
    );
  }
}
