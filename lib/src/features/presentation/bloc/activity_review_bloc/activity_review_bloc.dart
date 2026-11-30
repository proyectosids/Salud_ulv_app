// RESUMEN DE ACTIVIDAD · bloc de la pantalla previa al guardado (archivo nuevo).
//
// No guarda ni descarta (eso sigue siendo de ExerciseTrackingBloc): solo reúne
// lo que se muestra. La ruta y el desnivel salen de las muestras ya escritas en
// SQLite; en Android la caminata corre en el servicio, pero la base es la misma.
// El desnivel se suma igual que al guardar (totalElevationGain).

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/models/activity_summary.dart';
import 'package:salud_ulv_app/src/core/models/exercise_samples.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/services/exercise_services.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/activity_review_bloc/activity_review_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/activity_review_bloc/activity_review_state.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/route_points.dart';

class ActivityReviewBloc
    extends Bloc<ActivityReviewEvent, ActivityReviewState> {
  ActivityReviewBloc({
    required ActivitySummary summary,
    required this.currentSamples,
    required this.savedActivity,
    required this.savedSamples,
  }) : super(ActivityReviewState(summary: summary)) {
    on<LoadActivityReviewEvent>(_onLoad);
    on<ActivityReviewSavingEvent>(
      (_, emit) => emit(state.copyWith(saving: true)),
    );
    on<ActivityReviewSavedEvent>(_onSaved);
  }

  /// Muestras de la actividad en curso (la fila más reciente).
  final IGetRecentSamplesUseCase currentSamples;

  /// La última actividad guardada del ejercicio y sus muestras.
  final IGetRecentExerciseUseCase savedActivity;
  final IGetSamplesUseCase savedSamples;

  Future<void> _onLoad(
    LoadActivityReviewEvent event,
    Emitter<ActivityReviewState> emit,
  ) async {
    try {
      final samples =
          await currentSamples.execute() ?? const <IActivitySample>[];
      final elevation = [
        for (final sample in samples) ?sample.elevation,
      ];
      emit(
        state.copyWith(
          loadingRoute: false,
          summary: state.summary.copyWith(
            route: validRoutePoints(samples),
            elevationGain: totalElevationGain(elevation),
          ),
        ),
      );
    } catch (error) {
      // Sin ruta la actividad se puede guardar igual.
      debugPrint('No se pudo leer la ruta de la actividad: $error');
      emit(state.copyWith(loadingRoute: false));
    }
  }

  Future<void> _onSaved(
    ActivityReviewSavedEvent event,
    Emitter<ActivityReviewState> emit,
  ) async {
    var saved = state.summary;
    try {
      final activity = await savedActivity.execute();
      if (activity is IAerobics) {
        final samples = await savedSamples.execute(activity.activityID!);
        saved = ActivitySummary.fromActivity(
          activity,
          route: validRoutePoints(samples ?? const <IActivitySample>[]),
        );
      }
    } catch (error) {
      // La actividad ya está guardada: se comparte con lo que se veía.
      debugPrint('No se pudo releer la actividad guardada: $error');
    }
    emit(state.copyWith(savedSummary: saved));
  }
}
