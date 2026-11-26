// UC-202 · Fase 2: progreso de hoy en el Home del miembro (archivo nuevo)
//
// Solo aparece con el registro automático activado. Muestra lo que lleva el día
// (pasos, distancia, calorías y tiempo de caminata), sumando lo ya guardado y la
// caminata en curso en vivo. Reutiliza ActivitySectionCard + ActivitySummaryContent
// (el mismo anillo y filas de los registros de caminata).

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_today_walk_totals.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_state.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/today_walk_totals_bloc/today_walk_totals_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/today_walk_totals_bloc/today_walk_totals_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/today_walk_totals_bloc/today_walk_totals_state.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/walk_recording_mode_bloc/walk_recording_mode_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/walk_recording_mode_bloc/walk_recording_mode_state.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/fomaters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/activity_cards.dart';

/// Meta diaria de pasos del anillo.
const int dailyStepGoal = 10000;

class AutoWalkTodayCard extends StatelessWidget {
  const AutoWalkTodayCard({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WalkRecordingModeBloc, WalkRecordingModeState>(
      builder: (context, modeState) {
        if (!modeState.mode.isAutomatic) return const SizedBox.shrink();

        return BlocListener<ExerciseTrackingBloc, ExerciseTrackingState>(
          // Al terminar una actividad lo guardado cambia: se vuelve a leer.
          listenWhen: (previous, current) =>
              current is ExerciseSaved ||
              current is ExerciseAutoStopped ||
              current is ExerciseDiscarded,
          listener: (context, _) => context.read<TodayWalkTotalsBloc>().add(
            LoadTodayWalkTotalsEvent(),
          ),
          child: BlocBuilder<TodayWalkTotalsBloc, TodayWalkTotalsState>(
            builder: (context, totalsState) {
              final saved = totalsState is TodayWalkTotalsLoaded
                  ? totalsState.totals
                  : const TodayWalkTotals();

              return BlocBuilder<ExerciseTrackingBloc, ExerciseTrackingState>(
                builder: (context, trackingState) {
                  final live =
                      trackingState is ActiveExerciseState &&
                          trackingState.selectedType == ExerciseType.walk
                      ? trackingState
                      : null;
                  return TodayWalkProgress(saved: saved, live: live);
                },
              );
            },
          ),
        );
      },
    );
  }
}

/// Tarjeta de progreso. Recibe lo guardado y, si hay, la caminata en curso.
class TodayWalkProgress extends StatelessWidget {
  const TodayWalkProgress({super.key, required this.saved, this.live});

  final TodayWalkTotals saved;
  final ActiveExerciseState? live;

  @override
  Widget build(BuildContext context) {
    final steps = saved.steps + (live?.steps ?? 0);
    final meters = saved.distanceMeters + (live?.distance ?? 0);
    final calories = saved.calories + (live?.caloriesBurned ?? 0);
    final duration = saved.duration + (live?.timeElapsed ?? Duration.zero);
    final walks = saved.walks + (live == null ? 0 : 1);

    return ActivitySectionCard(
      title: live == null ? 'Hoy · registro automático' : 'Hoy · caminando',
      child: ActivitySummaryContent(
        ringAmount: steps,
        ringGoal: dailyStepGoal,
        ringLabel: 'pasos',
        headlineCaption: 'Llevas hoy',
        headline: '$steps pasos',
        rows: [
          (
            label: 'Distancia',
            value: '${(meters / 1000).toStringAsFixed(2)} km',
          ),
          (label: 'Calorías', value: '${calories.round()} kcal'),
          (label: 'Tiempo', value: formatDuration(duration)),
          (label: 'Caminatas', value: '$walks'),
        ],
      ),
    );
  }
}
