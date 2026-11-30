// TEXTOS DEL RESUMEN Y DE LA IMAGEN PARA COMPARTIR (archivo nuevo)
//
// Qué datos se muestran de cada ejercicio, ya formateados.

import 'package:salud_ulv_app/src/core/models/activity_summary.dart';
import 'package:salud_ulv_app/src/core/models/exercise_categories.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/activity_formatters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/fomaters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/activity_cards.dart';

String formatActivityName(int categoryID) => switch (categoryID) {
  ExerciseCategoryIds.walk => 'Caminata',
  ExerciseCategoryIds.running => 'Running',
  ExerciseCategoryIds.cycling => 'Ciclismo',
  _ => 'Actividad',
};

/// "Caminata · 27 Noviembre 2026".
String formatActivityTitle(ActivitySummary summary) {
  final date = summary.startedAt;
  final name = formatActivityName(summary.categoryID);
  return date == null ? name : '$name · ${formatDateWithWord(date)}';
}

String _steps(ActivitySummary summary) => '${summary.steps ?? 0}';

String _cadence(double? cadence) => cadence == null || !cadence.isFinite
    ? '--'
    : '${cadence.toStringAsFixed(0)} p/min';

/// Datos de la pantalla "Resumen de actividad".
List<ActivityStat> reviewStats(ActivitySummary summary) {
  final isWalk = summary.categoryID == ExerciseCategoryIds.walk;
  final isCycling = summary.categoryID == ExerciseCategoryIds.cycling;
  final elevation = summary.elevationGain;

  return [
    (label: 'Distancia', value: formatKilometers(summary.distanceMeters)),
    (label: 'Tiempo', value: formatDurationLabel(summary.duration)),
    (
      label: 'Calorías',
      value: '${(summary.calories ?? 0).toStringAsFixed(1)} kcal',
    ),
    if (isWalk) (label: 'Pasos', value: _steps(summary)),
    (label: 'Ritmo', value: formatPaceLabel(summary.avgPace)),
    if (isCycling)
      (label: 'Velocidad', value: formatSpeedKmh(summary.avgSpeed))
    else
      (label: 'Cadencia', value: _cadence(summary.cadence)),
    (
      label: 'Desnivel',
      value: elevation == null ? '--' : '${elevation.toStringAsFixed(0)} m',
    ),
  ];
}

/// Los tres datos de la imagen para compartir.
List<ActivityStat> shareStats(ActivitySummary summary) => [
  (label: 'Distancia', value: formatKilometers(summary.distanceMeters)),
  (label: 'Tiempo', value: formatDuration(summary.duration)),
  switch (summary.categoryID) {
    ExerciseCategoryIds.walk => (label: 'Pasos', value: _steps(summary)),
    ExerciseCategoryIds.cycling => (
      label: 'Velocidad',
      value: formatSpeedKmh(summary.avgSpeed),
    ),
    _ => (label: 'Ritmo', value: formatPaceLabel(summary.avgPace)),
  },
];
