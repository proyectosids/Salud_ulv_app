import 'package:flutter/cupertino.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:latlong2/latlong.dart'; // UC-204
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_event.dart';

import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_state.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/route_points.dart'; // UC-204

class ExerciseGetRecentBloc extends Bloc<ExerciseEvent, ExerciseState> {
  final IGetRecentExerciseUseCase recentExerciseUseCase;

  ExerciseGetRecentBloc({required this.recentExerciseUseCase})
    : super(ExerciseInitial()) {
    on<ExerciseGetRecentEvent>((event, emit) async {
      try {
        emit(ExerciseLoading());
        final data = await recentExerciseUseCase.execute();
        debugPrint('Data in bloc $data');
        emit(ExerciseRecentLoaded(data));
      } catch (e) {
        debugPrint(e.toString());
        emit(ExerciseError("Error in bloc"));
      }
    });
  }
}



class ExerciseGetRecentSamplesBloc extends Bloc<ExerciseEvent, ExerciseState> {
  final IGetRecentSamplesUseCase getRecentSamplesUseCase ;

  ExerciseGetRecentSamplesBloc({required this.getRecentSamplesUseCase})
    : super(ExerciseInitial()) {
    on<ExerciseGetRecentSamplesEvent>((event, emit) async {
      try {
        emit(ExerciseLoading());
        final data = await getRecentSamplesUseCase.execute();
        debugPrint('Data in bloc $data');
        emit(ExerciseRecentSampleLoaded(data));
      } catch (e) {
        debugPrint(e.toString());
        emit(ExerciseError("Error in bloc"));
      }
    });
  }
}






/// Home: actividad reciente de cada ejercicio.
class ExerciseGetRecentActivitiesBloc
    extends Bloc<ExerciseEvent, ExerciseState> {
  final IGetRecentActivitiesUseCase recentActivitiesUseCase;

  ExerciseGetRecentActivitiesBloc({required this.recentActivitiesUseCase})
    : super(ExerciseInitial()) {
    on<ExerciseGetRecentActivitiesEvent>((event, emit) async {
      try {
        // Al refrescar se conserva lo que ya se ve (sin parpadeo).
        if (state is! ExerciseRecentActivitiesLoaded) emit(ExerciseLoading());
        final data = await recentActivitiesUseCase.execute();
        emit(ExerciseRecentActivitiesLoaded(data));
      } catch (e) {
        debugPrint(e.toString());
        emit(ExerciseError('No se pudo cargar la actividad reciente'));
      }
    });
  }
}

class ExerciseGetSamplesBLoc extends Bloc<ExerciseEvent, ExerciseState> {
  final IGetSamplesUseCase getRecentSamplesUseCase;

  ExerciseGetSamplesBLoc({required this.getRecentSamplesUseCase})
    : super(ExerciseInitial()) {
    on<ExerciseGetSamplesEvent>((event, emit) async {
      try {
        emit(ExerciseLoading());
        final data = await getRecentSamplesUseCase.execute(event.activityID);
        debugPrint('in bloc: $data');
        emit(ExerciseSamplesLoaded(data));
      } catch (e) {
        emit(ExerciseError("Error getting samples data"));
      }
    });
  }
}

class ExerciseGetAllBLoc extends Bloc<ExerciseEvent, ExerciseState> {
  final IGetAllExerciseUseCase allExerciseUseCase;

  ExerciseGetAllBLoc({required this.allExerciseUseCase})
    : super(ExerciseInitial()) {
    on<ExerciseGetAllEvent>((event, emit) async {
      try {
        emit(ExerciseLoading());
        final data = await allExerciseUseCase.execute();
        debugPrint('In bloc exercise list: $data');
        emit(ExerciseListLoaded(data));
      } catch (e) {
        emit(ExerciseError("Error getting data in bloc"));
      }
    });
  }
}

/// UC-204: rutas de las miniaturas del historial completo. Cada tarjeta pide la
/// suya al aparecer; solo se guardan unas pocas coordenadas por actividad.
class ExerciseRoutesBloc extends Bloc<ExerciseEvent, ExerciseState> {
  final IGetSamplesUseCase getSamplesUseCase;
  final Set<String> _requested = {};

  static const _maxPoints = 120;

  ExerciseRoutesBloc({required this.getSamplesUseCase})
    : super(ExerciseRoutesLoaded(const {})) {
    on<ExerciseLoadRouteEvent>((event, emit) async {
      if (!_requested.add(event.activityID)) return;

      var points = <LatLng>[];
      try {
        final samples = await getSamplesUseCase.execute(event.activityID);
        points = _thin(validRoutePoints(samples ?? const []));
      } catch (e) {
        // La tarjeta muestra su icono de "sin ruta".
        debugPrint(e.toString());
      }

      final current = (state as ExerciseRoutesLoaded).routes;
      emit(ExerciseRoutesLoaded({...current, event.activityID: points}));
    });
  }

  static List<LatLng> _thin(List<LatLng> points) {
    if (points.length <= _maxPoints) return points;
    final step = (points.length / _maxPoints).ceil();
    return [
      for (var i = 0; i < points.length - 1; i += step) points[i],
      points.last,
    ];
  }
}

class ExerciseSummaryBloc extends Bloc<ExerciseEvent, ExerciseState> {
  final IGetExerciseSummary getExerciseSummary;

  ExerciseSummaryBloc({required this.getExerciseSummary})
    : super(ExerciseInitial()) {
    on<ExerciseGetSummary>((event, emit) async {
      try {
        emit(ExerciseLoading());
        final summary = await getExerciseSummary.execute(event.period);
        debugPrint('in bloc: $summary');
        emit(ExerciseSummaryLoaded(summary));
      } catch (e) {
        emit(ExerciseError("Error getting samples data"));
      }
    });
  }
}

