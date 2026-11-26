// UC-208: eventos del bloc de metas de ejercicio.

abstract class ExerciseGoalsEvent {
  const ExerciseGoalsEvent();
}

/// Lee las metas de la persona con sesión (también al cambiar de cuenta).
class LoadExerciseGoalsEvent extends ExerciseGoalsEvent {
  const LoadExerciseGoalsEvent();
}

/// Establece o modifica la meta de un ejercicio.
class SetExerciseGoalEvent extends ExerciseGoalsEvent {
  final int categoryID;
  final double target;
  const SetExerciseGoalEvent({required this.categoryID, required this.target});
}
