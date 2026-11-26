// RESUMEN DE UNA ACTIVIDAD AERÓBICA (archivo nuevo)
//
// Qué muestra la tarjeta "Resumen" para caminata, running y ciclismo. Estaba
// dentro de AerobicRecordsView; se movió aquí para que la pantalla de progreso
// y la actividad reciente del Home muestren lo mismo.

import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/activity_formatters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/goal_formatters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/activity_cards.dart';

class AerobicSummaryContent extends StatelessWidget {
  const AerobicSummaryContent({
    super.key,
    required this.activity,
    required this.categoryID,
    required this.goal,
    this.steps,
    this.averageSpeed,
    this.ringSize = 150,
  });

  final IAerobics activity;

  /// Ejercicio (ExerciseCategoryIds): decide la unidad de la meta.
  final int categoryID;

  /// Meta vigente de la persona.
  final double goal;

  /// Pasos (caminata). Si se indica, el anillo y el titular cuentan pasos y la
  /// distancia pasa a las filas.
  final int? steps;

  /// Velocidad promedio en m/s (running y ciclismo).
  final double? averageSpeed;

  final double ringSize;

  @override
  Widget build(BuildContext context) {
    final countsSteps = steps != null;
    final distanceMeters = activity.distance ?? 0;
    final duration = activity.duration ?? Duration.zero;

    return ActivitySummaryContent(
      ringSize: ringSize,
      ringAmount: countsSteps ? steps! : distanceMeters / 1000,
      ringGoal: goal,
      ringLabel: countsSteps ? 'Pasos' : 'km',
      ringDecimals: countsSteps ? 0 : 1,
      headlineCaption: countsSteps ? 'Has completado' : 'Has recorrido',
      headline: countsSteps
          ? '$steps pasos'
          : formatKilometers(distanceMeters),
      rows: [
        (label: 'Meta', value: formatGoalTarget(categoryID, goal)),
        (label: 'Tiempo', value: formatDurationLabel(duration)),
        if (countsSteps)
          (label: 'Distancia', value: formatKilometers(distanceMeters))
        else
          (label: 'Velocidad', value: formatSpeedKmh(averageSpeed)),
        (
          label: 'Calorías',
          value: '${(activity.caloriesBurned ?? 0).toStringAsFixed(1)} kcal',
        ),
      ],
    );
  }
}
