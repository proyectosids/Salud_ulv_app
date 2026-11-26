// UC-208 · CASO DE USO: CONSULTAR LAS METAS (archivo nuevo)

import 'package:salud_ulv_app/src/core/models/exercise_goal.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/exercise_goal_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/exercise_goal_usecases.dart';

class GetExerciseGoalsUseCase implements IGetExerciseGoalsUseCase {
  final IExerciseGoalRepo goalRepo;
  final ICurrentUserSession currentUserSession;

  const GetExerciseGoalsUseCase(this.goalRepo, this.currentUserSession);

  @override
  Future<ExerciseGoals> execute() async {
    final userUUID = await currentUserSession.getCurrentUserUUID();
    if (userUUID == null) return ExerciseGoals.defaults();

    return ExerciseGoals.fromSaved(await goalRepo.getAll(userUUID));
  }
}
