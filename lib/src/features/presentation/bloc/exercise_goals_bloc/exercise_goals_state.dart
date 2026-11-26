// UC-208: estados del bloc de metas de ejercicio.
//
// Todos llevan las metas vigentes ([goals]) —siempre completas, con las
// predeterminadas donde la persona no ha puesto una—, así quien solo necesita
// "la meta de este ejercicio" puede leerla de cualquier estado. Saved y Failed
// son avisos transitorios: el bloc los emite y enseguida vuelve a Loaded.

import 'package:salud_ulv_app/src/core/models/exercise_goal.dart';

abstract class ExerciseGoalsState {
  final ExerciseGoals goals;
  const ExerciseGoalsState({required this.goals});
}

/// Todavía no se leyeron las metas (se usan las predeterminadas).
class ExerciseGoalsInitial extends ExerciseGoalsState {
  ExerciseGoalsInitial() : super(goals: ExerciseGoals.defaults());
}

class ExerciseGoalsLoaded extends ExerciseGoalsState {
  const ExerciseGoalsLoaded({required super.goals});
}

class ExerciseGoalSaving extends ExerciseGoalsState {
  const ExerciseGoalSaving({required super.goals});
}

/// La meta del ejercicio [categoryID] quedó guardada (confirmación).
class ExerciseGoalSaved extends ExerciseGoalsState {
  final int categoryID;
  const ExerciseGoalSaved({required super.goals, required this.categoryID});
}

/// No se pudo guardar; las metas siguen como estaban.
class ExerciseGoalFailed extends ExerciseGoalsState {
  final String message;
  const ExerciseGoalFailed({required super.goals, required this.message});
}
