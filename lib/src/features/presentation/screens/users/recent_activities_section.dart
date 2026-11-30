// ACTIVIDAD RECIENTE DEL HOME (archivo nuevo; reemplaza "Caminata reciente")
//
// Una tarjeta "Resumen" por ejercicio (caminata, running y ciclismo), con el
// anillo más pequeño y la fecha en que se hizo la actividad, de la más reciente
// a la más antigua. Los ejercicios sin registros no aparecen. Al tocar una
// tarjeta se abre la pantalla de progreso de ese ejercicio, que muestra su
// registro más reciente.
//
// CAMBIO (vista vacía): sin actividades se muestra la ilustración empty.svg, el
// mensaje y el botón "Comenzar actividad" (antes un icono y "Desliza a la
// derecha").

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/models/exercise_categories.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_state.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_state.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_state.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/exercise/cycling/cycling_records_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/exercise/running/running_records_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/exercise/walk/walk_records_page.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/fomaters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/activity_cards.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/aerobic_summary_content.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/start_activity_button.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/svg_widget.dart';

/// Anillo de las tarjetas del Home (en la pantalla de progreso mide 150).
const double recentActivityRingSize = 110;

class RecentActivitiesSection extends StatelessWidget {
  const RecentActivitiesSection({super.key, this.onOpenProgress});

  /// Qué hacer al tocar una tarjeta. Por defecto abre la pantalla de progreso
  /// del ejercicio.
  final void Function(BuildContext context, IAerobics activity)? onOpenProgress;

  @override
  Widget build(BuildContext context) {
    return BlocListener<ExerciseTrackingBloc, ExerciseTrackingState>(
      // Al guardar una actividad cambia lo reciente (también si una caminata
      // automática se detiene sola mientras se ve el Home).
      listenWhen: (previous, current) =>
          current is ExerciseSaved ||
          current is ExerciseAutoStopped ||
          current is ExerciseDiscarded,
      listener: (context, _) => context
          .read<ExerciseGetRecentActivitiesBloc>()
          .add(ExerciseGetRecentActivitiesEvent()),
      child: BlocBuilder<ExerciseGetRecentActivitiesBloc, ExerciseState>(
        builder: (context, state) {
          if (state is ExerciseLoading) {
            return const CircularProgressIndicator();
          }
          if (state is! ExerciseRecentActivitiesLoaded) {
            return const SizedBox.shrink();
          }

          final activities = state.data.whereType<IAerobics>().toList();
          if (activities.isEmpty) return const _NoActivities();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CustomTextWidget(
                label: 'Actividad reciente',
                fontSize: context.fontsSize.body,
                fontWeight: FontWeight.w700,
              ),
              for (final activity in activities) ...[
                SizedBox(height: context.spacing.md),
                _RecentActivityCard(
                  activity: activity,
                  onTap: () => (onOpenProgress ?? _openProgress)(
                    context,
                    activity,
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  static void _openProgress(BuildContext context, IAerobics activity) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => switch (activity) {
          Walk() => const WalkRecordsPage(),
          Running() => const RunningRecordsPage(),
          _ => const CyclingRecordsPage(),
        },
      ),
    );
  }
}

class _RecentActivityCard extends StatelessWidget {
  const _RecentActivityCard({required this.activity, required this.onTap});

  final IAerobics activity;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Lo propio de cada ejercicio.
    final (title, categoryID, steps, speed) = switch (activity) {
      Walk walk => ('Caminata', ExerciseCategoryIds.walk, walk.steps ?? 0, null),
      Running run => (
        'Running',
        ExerciseCategoryIds.running,
        null,
        run.avgSpeed,
      ),
      Cycling ride => (
        'Ciclismo',
        ExerciseCategoryIds.cycling,
        null,
        ride.avgSpeed,
      ),
      _ => throw StateError('Ejercicio no admitido: $activity'),
    };
    final date = activity.registeredAt;

    return Semantics(
      button: true,
      child: GestureDetector(
        key: ValueKey('recent-activity-$categoryID'),
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: BlocBuilder<ExerciseGoalsBloc, ExerciseGoalsState>(
          builder: (context, goalsState) => ActivitySectionCard(
            title: title,
            subtitle: date == null
                ? null
                : '${formatDateWithWord(date)} · ${formatTime(date)}',
            child: AerobicSummaryContent(
              activity: activity,
              categoryID: categoryID,
              goal: goalsState.goals.targetFor(categoryID),
              steps: steps,
              averageSpeed: speed,
              ringSize: recentActivityRingSize,
            ),
          ),
        ),
      ),
    );
  }
}

/// Invitación cuando todavía no hay ninguna actividad guardada.
class _NoActivities extends StatelessWidget {
  const _NoActivities();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        // El morado de la ilustración toma el color de la paleta.
        ExcludeSemantics(
          child: SvgColorAsset(
            assetPath: 'assets/images/empty.svg',
            // Mismo tamaño que en EmptyExercisePage.
            size: 125,
            color: context.colors.tertiary,
          ),
        ),
        SizedBox(height: context.spacing.md),
        CustomTextWidget(
          label: 'Al parecer no hay actividades recientes',
          fontSize: context.fontsSize.body,
          fontWeight: FontWeight.w700,
          textAlign: TextAlign.center,
        ),
        SizedBox(height: context.spacing.lg),
        const StartActivityButton(),
      ],
    );
  }
}
