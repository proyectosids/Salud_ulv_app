// UC-208 · CASO DE USO: ESTABLECER / MODIFICAR UNA META (archivo nuevo)
//
// Sirve tanto para la primera vez como para modificarla después: la meta es una
// sola fila por persona y ejercicio, que se reemplaza.

import 'package:salud_ulv_app/src/core/models/exercise_goal.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/exercise_goal_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/exercise_goal_usecases.dart';

class SetExerciseGoalUseCase implements ISetExerciseGoalUseCase {
  final IExerciseGoalRepo goalRepo;
  final ICurrentUserSession currentUserSession;

  const SetExerciseGoalUseCase(this.goalRepo, this.currentUserSession);

  @override
  Future<ExerciseGoals> execute(int categoryID, double target) async {
    final problem = ExerciseGoalRules.validate(categoryID, target);
    if (problem != null) throw ExerciseGoalInvalid(problem);

    final userUUID = await currentUserSession.getCurrentUserUUID();
    if (userUUID == null) {
      // Sin sesión no hay a quién asignarle la meta.
      throw StateError('No hay una sesión activa para guardar la meta');
    }

    await goalRepo.save(
      ExerciseGoal(
        userUUID: userUUID,
        categoryID: categoryID,
        target: target,
        updatedAt: DateTime.now(),
      ),
    );

    // Se vuelve a leer para devolver lo que realmente quedó guardado.
    return ExerciseGoals.fromSaved(await goalRepo.getAll(userUUID));
  }
}
