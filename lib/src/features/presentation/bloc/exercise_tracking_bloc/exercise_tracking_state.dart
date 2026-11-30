import 'package:salud_ulv_app/src/core/repositories/repos/sensors_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/exercise_permission.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_bloc.dart';

// import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_type.dart';

abstract class ExerciseTrackingState {
  final ExerciseType selectedType;
  const ExerciseTrackingState({required this.selectedType});
}

class ExerciseInitial extends ExerciseTrackingState {
  const ExerciseInitial({super.selectedType = ExerciseType.walk});
}

class ExercisePermissionsDenied extends ExerciseTrackingState {
  const ExercisePermissionsDenied({
    required super.selectedType,
    required this.issue,
    required this.message,
    required this.canOpenSettings,
  });

  final ExercisePermissionIssue issue;
  final String message;
  final bool canOpenSettings;
}

class ActiveExerciseState extends ExerciseTrackingState {
  final double? distance;
  final int? steps;
  final double? speed;

  // UC-203: calorías quemadas (kcal) y cadencia promedio (pasos/min). La
  // cadencia es null en actividades sin pasos (ciclismo) y en los primeros
  // segundos, cuando todavía no es un dato confiable.
  final double? caloriesBurned;
  final double? cadence;

  final Duration timeElapsed;
  final Coordinates? startLocation;
  final Coordinates? currentLocation;

  // UC-202: recorrido de una actividad retomada al reabrir la app (la que siguió
  // registrándose en el servicio con la app cerrada). Null en una actividad
  // iniciada en esta sesión de la app.
  final List<Coordinates>? restoredRoute;

  const ActiveExerciseState({
    required super.selectedType,
    required this.timeElapsed,
    this.steps,
    this.speed,
    this.caloriesBurned,
    this.cadence,
    this.distance,
    this.startLocation,
    this.currentLocation,
    this.restoredRoute,
  });
}

class TrackingExercise extends ActiveExerciseState {
  const TrackingExercise({
    required super.selectedType,
    required super.timeElapsed,
    super.steps,
    super.speed,
    super.caloriesBurned,
    super.cadence,
    super.distance,
    super.startLocation,
    super.currentLocation,
    super.restoredRoute,
  });
}

class ExercisePaused extends ActiveExerciseState {
  // UC-202: true = la pausó la supervisión por falta de movimiento (se
  // reanudará sola); false = la pausó la persona.
  final bool pausedForInactivity;

  const ExercisePaused({
    required super.selectedType,
    required super.timeElapsed,
    super.steps,
    super.speed,
    super.caloriesBurned,
    super.cadence,
    super.distance,
    super.startLocation,
    super.currentLocation,
    super.restoredRoute,
    this.pausedForInactivity = false,
  });
}

class ExerciseResumed extends ExerciseTrackingState {
  const ExerciseResumed({required super.selectedType});
}

class ExerciseSaved extends ExerciseTrackingState {
  // CAMBIO: null si la actividad se guardó sin GPS. Antes, sin ubicación, no se
  // emitía este estado y no había forma de saber que se había guardado.
  final Coordinates? endLocation;
  const ExerciseSaved({required super.selectedType, this.endLocation});
}

class ExerciseDiscarded extends ExerciseTrackingState {
  const ExerciseDiscarded({required super.selectedType});
}

// UC-202: la supervisión detuvo la actividad por su cuenta (inactividad larga o
// cambio de día). [saved] false = no se guardó (era muy corta); [message] es el
// aviso para mostrar.
class ExerciseAutoStopped extends ExerciseTrackingState {
  final bool saved;
  final String message;
  const ExerciseAutoStopped({
    required super.selectedType,
    required this.saved,
    required this.message,
  });
}

class ExerciseError extends ExerciseTrackingState {
  final String message;
  const ExerciseError({required super.selectedType, required this.message});
}
