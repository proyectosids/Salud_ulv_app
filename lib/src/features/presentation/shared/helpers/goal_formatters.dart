import 'package:salud_ulv_app/src/core/models/exercise_categories.dart';
import 'package:salud_ulv_app/src/core/models/exercise_goal.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_bloc.dart';

// UC-208 · TEXTOS DE LAS METAS (archivo nuevo)
// Formato de una meta y nombre del ejercicio, compartidos por Perfil, la
// sesión activa y las pantallas de progreso.

/// Id de categoría (ActivityCategory) del ejercicio que se está registrando.
extension ExerciseTypeGoalX on ExerciseType {
  int get categoryID => switch (this) {
    ExerciseType.walk => ExerciseCategoryIds.walk,
    ExerciseType.running => ExerciseCategoryIds.running,
    ExerciseType.cycling => ExerciseCategoryIds.cycling,
  };
}

/// Cantidad sin ceros sobrantes: 3 → "3", 2.5 → "2.5", 4000 → "4000".
String formatGoalAmount(double value) {
  if (value == value.roundToDouble()) return value.toInt().toString();
  return value.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
}

/// Unidad escrita: "pasos" o "km".
String goalUnitLabel(GoalUnit unit) =>
    unit == GoalUnit.steps ? 'pasos' : 'km';

/// Meta con su unidad: "4000 pasos", "3 km".
String formatGoalTarget(int categoryID, double target) =>
    '${formatGoalAmount(target)} ${goalUnitLabel(ExerciseGoalRules.unitFor(categoryID))}';

/// Nombre del ejercicio en plural, en minúsculas, para frases.
String goalExerciseName(int categoryID) => switch (categoryID) {
  ExerciseCategoryIds.walk => 'caminatas',
  ExerciseCategoryIds.running => 'running',
  ExerciseCategoryIds.cycling => 'ciclismo',
  _ => 'ejercicio',
};

/// Título de la meta: "Meta de caminatas".
String goalTitle(int categoryID) => 'Meta de ${goalExerciseName(categoryID)}';
