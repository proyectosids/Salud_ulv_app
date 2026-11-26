
import 'package:salud_ulv_app/src/core/models/exercise_summaries.dart';

abstract class ExerciseEvent {}

// class LoadExerciseEvent extends ExerciseEvent {}


class ExerciseGetRecentEvent extends ExerciseEvent {}
class ExerciseGetRecentSamplesEvent extends ExerciseEvent {}

class ExerciseGetSamplesEvent extends ExerciseEvent{
  final String activityID;
  ExerciseGetSamplesEvent(this.activityID);
}

class ExerciseGetAllEvent extends ExerciseEvent {}

/// UC-204: pide la ruta de una actividad del historial completo.
class ExerciseLoadRouteEvent extends ExerciseEvent {
  final String activityID;
  ExerciseLoadRouteEvent(this.activityID);
}

/// Home: pide (o refresca) la actividad reciente de cada ejercicio.
class ExerciseGetRecentActivitiesEvent extends ExerciseEvent {}

class ExerciseGetSummary extends ExerciseEvent {
  final SummaryPeriod period;
  ExerciseGetSummary(this.period);
}


class ExerciseSyncPending extends ExerciseEvent{}