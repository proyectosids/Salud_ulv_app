// UC-208: bloc de metas de ejercicio.
//
// Es único para toda la app (se crea en main.dart): Perfil escribe en él y la
// sesión activa y las pantallas de progreso lo leen, así una meta modificada se
// ve al instante en todas partes. La pantalla solo envía eventos y pinta
// estados; las reglas viven en los casos de uso.

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/exercise_goal_usecases.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_state.dart';

class ExerciseGoalsBloc extends Bloc<ExerciseGoalsEvent, ExerciseGoalsState> {
  ExerciseGoalsBloc({
    required this.getGoalsUseCase,
    required this.setGoalUseCase,
  }) : super(ExerciseGoalsInitial()) {
    on<LoadExerciseGoalsEvent>(_onLoad);
    on<SetExerciseGoalEvent>(_onSet);
  }

  final IGetExerciseGoalsUseCase getGoalsUseCase;
  final ISetExerciseGoalUseCase setGoalUseCase;

  Future<void> _onLoad(
    LoadExerciseGoalsEvent event,
    Emitter<ExerciseGoalsState> emit,
  ) async {
    try {
      emit(ExerciseGoalsLoaded(goals: await getGoalsUseCase.execute()));
    } catch (error) {
      // Las metas deben estar siempre disponibles: si no se pueden leer, se
      // siguen usando las que ya había (o las predeterminadas).
      debugPrint('Could not read the exercise goals: $error');
      emit(ExerciseGoalsLoaded(goals: state.goals));
    }
  }

  Future<void> _onSet(
    SetExerciseGoalEvent event,
    Emitter<ExerciseGoalsState> emit,
  ) async {
    final previous = state.goals;
    emit(ExerciseGoalSaving(goals: previous));

    try {
      final updated = await setGoalUseCase.execute(
        event.categoryID,
        event.target,
      );
      emit(ExerciseGoalSaved(goals: updated, categoryID: event.categoryID));
      emit(ExerciseGoalsLoaded(goals: updated));
    } on ExerciseGoalInvalid catch (invalid) {
      emit(ExerciseGoalFailed(goals: previous, message: invalid.message));
      emit(ExerciseGoalsLoaded(goals: previous));
    } catch (error, stackTrace) {
      debugPrint('Saving the exercise goal failed: $error\n$stackTrace');
      emit(
        ExerciseGoalFailed(
          goals: previous,
          message: 'No se pudo guardar la meta. Inténtalo de nuevo.',
        ),
      );
      emit(ExerciseGoalsLoaded(goals: previous));
    }
  }
}
