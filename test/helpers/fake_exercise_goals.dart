// UC-208: dobles de prueba para las metas de ejercicio.

import 'package:salud_ulv_app/src/core/models/exercise_goal.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/exercise_goal_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/current_user_session_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/exercise_goal_usecases.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_bloc.dart';

/// Repositorio en memoria (una "tabla" por usuario).
class FakeExerciseGoalRepo implements IExerciseGoalRepo {
  final Map<String, Map<int, ExerciseGoal>> rows = {};
  bool failOnSave = false;
  bool failOnRead = false;

  @override
  Future<List<ExerciseGoal>> getAll(String userUUID) async {
    if (failOnRead) throw Exception('read failed');
    return (rows[userUUID] ?? {}).values.toList();
  }

  @override
  Future<void> save(ExerciseGoal goal) async {
    if (failOnSave) throw Exception('save failed');
    (rows[goal.userUUID!] ??= {})[goal.categoryID] = goal;
  }
}

class FakeGoalUserSession implements ICurrentUserSession {
  FakeGoalUserSession(this.userUUID);
  String? userUUID;

  @override
  Future<String?> getCurrentUserUUID() async => userUUID;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Casos de uso que devuelven las metas dadas y no tocan almacenamiento.
class StaticGoalsUseCase implements IGetExerciseGoalsUseCase {
  StaticGoalsUseCase([ExerciseGoals? goals])
    : goals = goals ?? ExerciseGoals.defaults();
  ExerciseGoals goals;

  @override
  Future<ExerciseGoals> execute() async => goals;
}

class RejectingSetGoalUseCase implements ISetExerciseGoalUseCase {
  @override
  Future<ExerciseGoals> execute(int categoryID, double target) =>
      throw StateError('not expected');
}

/// Bloc con metas fijas, para pantallas que solo las leen.
ExerciseGoalsBloc goalsBlocWith([ExerciseGoals? goals]) => ExerciseGoalsBloc(
  getGoalsUseCase: StaticGoalsUseCase(goals),
  setGoalUseCase: RejectingSetGoalUseCase(),
);
