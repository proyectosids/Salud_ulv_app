import 'package:salud_ulv_app/src/core/models/walk_session.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_bloc.dart';

abstract class ExerciseTrackingEvent {}

class SelectExerciseTypeEvent extends ExerciseTrackingEvent {
  final ExerciseType type;
  SelectExerciseTypeEvent(this.type);
}

class StartExerciseEvent extends ExerciseTrackingEvent {}

class OpenExercisePermissionSettingsEvent extends ExerciseTrackingEvent {}

class PauseExerciseEvent extends ExerciseTrackingEvent {}

class ResumeExerciseEvent extends ExerciseTrackingEvent {}

class StopExerciseEvent extends ExerciseTrackingEvent {}

class SaveExerciseEvent extends ExerciseTrackingEvent {}

class DiscardExerciseEvent extends ExerciseTrackingEvent {}

// UC-202: la app se abrió; pregunta si ya hay una actividad en curso en el
// servicio en segundo plano (Android) para retomarla en pantalla.
class SyncExerciseEvent extends ExerciseTrackingEvent {}

// UC-202: la supervisión pausó, reanudó o detuvo la caminata sin que nadie
// tocara nada (también ocurre con la app cerrada).
class ExerciseSessionChangedEvent extends ExerciseTrackingEvent {
  final ExerciseType type;
  final WalkSessionEvent change;
  ExerciseSessionChangedEvent(this.type, this.change);
}
