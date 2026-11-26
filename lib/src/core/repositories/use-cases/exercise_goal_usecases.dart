// UC-208 · CONTRATOS DE LOS CASOS DE USO DE METAS (archivo nuevo)

import 'package:salud_ulv_app/src/core/models/exercise_goal.dart';

abstract class IGetExerciseGoalsUseCase {
  /// Metas vigentes de la persona con sesión (las suyas + predeterminadas).
  /// Sin sesión devuelve las predeterminadas.
  Future<ExerciseGoals> execute();
}

abstract class ISetExerciseGoalUseCase {
  /// Valida y guarda la meta de [categoryID]. Devuelve las metas ya
  /// actualizadas. Lanza [ExerciseGoalInvalid] si el valor no es válido.
  Future<ExerciseGoals> execute(int categoryID, double target);
}

/// El valor de la meta no cumple las reglas; [message] se puede mostrar tal cual.
class ExerciseGoalInvalid implements Exception {
  final String message;
  const ExerciseGoalInvalid(this.message);

  @override
  String toString() => 'ExerciseGoalInvalid: $message';
}
