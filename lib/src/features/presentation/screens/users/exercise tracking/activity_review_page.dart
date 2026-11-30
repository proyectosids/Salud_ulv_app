// ============================================================
// RESUMEN DE ACTIVIDAD (archivo nuevo)
// ============================================================
//
// Se abre al tocar ✓ con la actividad en pausa: ruta recorrida, datos y meta,
// con "Guardar actividad" y "Descartar". "Atrás" regresa a la actividad en
// pausa sin perder nada. Las actividades demasiado cortas no llegan aquí: se
// descartan solas (ver finishActivity).
//
//  • Al guardar se abre directamente la imagen para compartir.
//  • Si el guardado falla, se descarta o la actividad se detiene sola
//    (medianoche), la pantalla se cierra y la de actividades muestra el aviso.

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/cycling_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/running_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/walk_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/models/activity_summary.dart';
import 'package:salud_ulv_app/src/core/models/exercise_categories.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/excercise_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/repos/exercise_sample_repo.dart';
import 'package:salud_ulv_app/src/core/repositories/services/activity_image_service.dart';
import 'package:salud_ulv_app/src/core/repositories/use-cases/excercise_usecases.dart';
import 'package:salud_ulv_app/src/core/services/activity_save_rules.dart';
import 'package:salud_ulv_app/src/core/services/exercise_services.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_all_samples.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_recent_exercise.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_recent_samples.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/activity_review_bloc/activity_review_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/activity_review_bloc/activity_review_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/activity_review_bloc/activity_review_state.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_state.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_tracking_bloc/exercise_tracking_state.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/exercise tracking/share_activity_page.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/activity_summary_formatters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/goal_formatters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/activity_cards.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/buttons.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/exercise_traker_widgets.dart'
    show confirmDiscardActivity;
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/goal_widgets.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/route_map_card.dart';
import 'package:salud_ulv_app/src/features/services/activity_image_service.dart';

/// Lo que hace el botón ✓: si la actividad es demasiado corta la manda a
/// guardar (el rastreador la descarta y explica por qué); si no, abre el
/// resumen.
void finishActivity(
  BuildContext context, {
  Widget Function(ActivitySummary summary)? reviewBuilder,
}) {
  final bloc = context.read<ExerciseTrackingBloc>();
  final state = bloc.state;
  if (state is! ActiveExerciseState) return;

  final categoryID = state.selectedType.categoryID;
  if (!isActivitySavable(
    categoryID: categoryID,
    elapsed: state.timeElapsed,
    steps: state.steps,
    distance: state.distance,
  )) {
    bloc.add(SaveExerciseEvent());
    return;
  }

  // En pausa automática la caminata se reanudaría sola al moverse, con el
  // resumen abierto: pasa a ser una pausa de la persona.
  if (state is ExercisePaused && state.pausedForInactivity) {
    bloc.add(PauseExerciseEvent());
  }

  final summary = activitySummaryFromTracking(state);
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) =>
          reviewBuilder?.call(summary) ?? ActivityReviewPage(summary: summary),
    ),
  );
}

/// Datos en vivo de la actividad en pausa, con las mismas cuentas que hace el
/// rastreador al guardar. La ruta y el desnivel los añade la pantalla.
ActivitySummary activitySummaryFromTracking(
  ActiveExerciseState state, {
  DateTime? now,
}) {
  final categoryID = state.selectedType.categoryID;
  final isWalk = categoryID == ExerciseCategoryIds.walk;
  final isCycling = categoryID == ExerciseCategoryIds.cycling;
  final elapsed = state.timeElapsed;
  final distance = state.distance ?? 0;

  return ActivitySummary(
    categoryID: categoryID,
    startedAt: now ?? DateTime.now(),
    duration: elapsed,
    distanceMeters: distance,
    calories: state.caloriesBurned,
    steps: isWalk ? state.steps : null,
    avgPace: calculatePace(elapsed, distance),
    cadence: isCycling ? null : state.cadence,
    avgSpeed: isWalk || elapsed.inSeconds == 0
        ? null
        : distance / elapsed.inSeconds,
  );
}

class ActivityReviewPage extends StatelessWidget {
  const ActivityReviewPage({
    super.key,
    required this.summary,
    this.currentSamples,
    this.savedActivity,
    this.savedSamples,
    this.imageService = const ActivityImageService(),
  });

  final ActivitySummary summary;

  /// Por defecto, SQLite; las pruebas pasan los suyos.
  final IGetRecentSamplesUseCase? currentSamples;
  final IGetRecentExerciseUseCase? savedActivity;
  final IGetSamplesUseCase? savedSamples;

  final IActivityImageService imageService;

  static (IExerciseLocalRepo, IActivitySampleRepo) _repos(int categoryID) =>
      switch (categoryID) {
        ExerciseCategoryIds.walk => (WalkRepo(), WalkSamplesRepo()),
        ExerciseCategoryIds.running => (RunningRepo(), RunningSamplesRepo()),
        _ => (CyclingRepo(), CyclingSamplesRepo()),
      };

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) {
        final (repo, samplesRepo) = _repos(summary.categoryID);
        final session = CurrentUserSession();
        return ActivityReviewBloc(
          summary: summary,
          currentSamples:
              currentSamples ??
              GetRecentSamplesUseCase(samplesRepo, repo, session),
          savedActivity:
              savedActivity ?? GetRecentExerciseUseCase(repo, session),
          savedSamples: savedSamples ?? GetSamplesUseCase(samplesRepo),
        )..add(const LoadActivityReviewEvent());
      },
      child: _ActivityReviewView(imageService: imageService),
    );
  }
}

class _ActivityReviewView extends StatefulWidget {
  const _ActivityReviewView({required this.imageService});

  final IActivityImageService imageService;

  @override
  State<_ActivityReviewView> createState() => _ActivityReviewViewState();
}

class _ActivityReviewViewState extends State<_ActivityReviewView> {
  // La pantalla ya decidió cómo cerrarse: los estados que sigan no cuentan.
  bool _finished = false;

  // Quita lo que haya encima (el aviso de descartar o el mapa completo) y deja
  // esta pantalla al frente, para cerrarla o reemplazarla a ella.
  void _popUntilThis(NavigatorState navigator) {
    final route = ModalRoute.of(context);
    navigator.popUntil((other) => other == route);
  }

  void _onTrackingState(BuildContext context, ExerciseTrackingState state) {
    if (_finished) return;

    if (state is ExerciseSaved) {
      _finished = true;
      context.read<ActivityReviewBloc>().add(const ActivityReviewSavedEvent());
    } else if (state is ExerciseError ||
        state is ExerciseDiscarded ||
        state is ExerciseAutoStopped) {
      _finished = true;
      final navigator = Navigator.of(context);
      _popUntilThis(navigator);
      navigator.pop();
    }
  }

  void _openShare(ActivitySummary saved) {
    final navigator = Navigator.of(context);
    _popUntilThis(navigator);
    navigator.pushReplacement(
      MaterialPageRoute(
        builder: (_) => ShareActivityPage(
          summary: saved,
          showContinue: true,
          imageService: widget.imageService,
        ),
      ),
    );
  }

  void _save() {
    context.read<ActivityReviewBloc>().add(const ActivityReviewSavingEvent());
    context.read<ExerciseTrackingBloc>().add(SaveExerciseEvent());
  }

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final colors = context.colors;

    return MultiBlocListener(
      listeners: [
        BlocListener<ExerciseTrackingBloc, ExerciseTrackingState>(
          listener: _onTrackingState,
        ),
        BlocListener<ActivityReviewBloc, ActivityReviewState>(
          listenWhen: (previous, current) =>
              previous.savedSummary == null && current.savedSummary != null,
          listener: (_, state) => _openShare(state.savedSummary!),
        ),
      ],
      child: BlocBuilder<ActivityReviewBloc, ActivityReviewState>(
        builder: (context, state) {
          final summary = state.summary;

          // Mientras se guarda no se puede salir ni descartar.
          return PopScope(
            canPop: !state.saving,
            child: Scaffold(
              backgroundColor: colors.background,
              appBar: AppBar(
                elevation: 0,
                centerTitle: true,
                title: CustomTextWidget(
                  label: 'Resumen de actividad',
                  fontSize: context.fontsSize.headline,
                  fontWeight: FontWeight.w800,
                ),
              ),
              body: SafeArea(
                child: Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.all(spacing.md),
                        child: Column(
                          children: [
                            CustomTextWidget(
                              label: formatActivityTitle(summary),
                              fontSize: context.fontsSize.body,
                              color: colors.textSecondary,
                            ),
                            SizedBox(height: spacing.md),
                            ActivitySectionCard(
                              title: 'Ruta recorrida',
                              child: state.loadingRoute
                                  ? const ActivitySectionPlaceholder(
                                      isLoading: true,
                                    )
                                  : RouteMapCard(points: summary.route),
                            ),
                            SizedBox(height: spacing.lg),
                            ActivitySectionCard(
                              title: 'Resumen',
                              child: Column(
                                children: [
                                  ActivityStatsGrid(
                                    stats: reviewStats(summary),
                                  ),
                                  SizedBox(height: spacing.md),
                                  _ReviewGoal(summary: summary),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Padding(
                      padding: EdgeInsets.fromLTRB(
                        spacing.md,
                        spacing.sm,
                        spacing.md,
                        spacing.sm,
                      ),
                      child: state.saving
                          ? Padding(
                              padding: EdgeInsets.all(spacing.md),
                              child: const CircularProgressIndicator(),
                            )
                          : Column(
                              children: [
                                SimpleButton(
                                  label: 'Guardar actividad',
                                  fontWeight: FontWeight.w700,
                                  sameColorAsBorder: true,
                                  color: colors.secondary,
                                  textColor: colors.textAlt,
                                  fullWidth: true,
                                  onPressed: _save,
                                ),
                                TextButton(
                                  onPressed: () =>
                                      confirmDiscardActivity(context),
                                  style: TextButton.styleFrom(
                                    foregroundColor: colors.danger,
                                  ),
                                  child: const Text('Descartar'),
                                ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Avance hacia la meta del ejercicio (UC-208).
class _ReviewGoal extends StatelessWidget {
  const _ReviewGoal({required this.summary});

  final ActivitySummary summary;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ExerciseGoalsBloc, ExerciseGoalsState>(
      builder: (context, goalsState) => GoalProgressBar(
        categoryID: summary.categoryID,
        amount: summary.categoryID == ExerciseCategoryIds.walk
            ? (summary.steps ?? 0).toDouble()
            : summary.distanceMeters / 1000,
        target: goalsState.goals.targetFor(summary.categoryID),
      ),
    );
  }
}
