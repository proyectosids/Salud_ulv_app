// UC-208 · REPOSITORIO DE METAS (archivo nuevo)
//
// Persistencia de las metas de ejercicio de cada persona. Es local (SQLite),
// por lo que las metas están disponibles siempre, con o sin conexión.

import 'package:salud_ulv_app/src/core/models/exercise_goal.dart';

abstract class IExerciseGoalRepo {
  /// Metas que [userUUID] estableció (solo las propias, sin predeterminadas).
  Future<List<ExerciseGoal>> getAll(String userUUID);

  /// Crea la meta o reemplaza la que ya tenía ese ejercicio.
  Future<void> save(ExerciseGoal goal);
}
