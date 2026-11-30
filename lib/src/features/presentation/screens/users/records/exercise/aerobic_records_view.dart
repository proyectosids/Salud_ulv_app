import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/models/activity_summary.dart'; // compartir actividad
import 'package:salud_ulv_app/src/core/models/exercise_samples.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/exercise tracking/share_activity_page.dart'; // compartir actividad
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_state.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_bloc.dart'; // UC-208
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_event.dart'; // UC-208
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_goals_bloc/exercise_goals_state.dart'; // UC-208
import 'package:salud_ulv_app/src/features/presentation/screens/profile/profile_page.dart'; // UC-208
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/exercise/empty_exercise_page.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/activity_formatters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/fomaters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/aerobic_summary_content.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/route_points.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/activity_cards.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/activity_metric_chart.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/buttons.dart'; // UC-204
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/exercise_list_widgets.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/goal_widgets.dart'; // UC-208
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/route_map_card.dart';
// CAMBIO (rediseño de avisos): los avisos de esta vista usan CustomSnackBar.
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';

// UC-203 · PANTALLA "ACTIVIDAD" DE LAS ACTIVIDADES AERÓBICAS
//
// Diseño del mockup "Actividad": paginador de fecha y tres tarjetas: Resumen,
// Ruta recorrida y Estadísticas.
//
// Caminata, running y ciclismo comparten esta vista. Cada página
// (WalkRecordsPage / RunningRecordsPage / CyclingRecordsPage) conserva su
// propio MultiBlocProvider con su repositorio y solo indica lo que cambia:
//  - [title]: título del AppBar.
//  - [stepsOf]: solo caminata. El anillo mide pasos en lugar de distancia, el
//    resumen muestra la distancia y la gráfica ofrece los pasos.
//  - [averageSpeedOf]: running y ciclismo. La velocidad promedio vive en cada
//    modelo por separado; se muestra en el resumen y en la gráfica.
//  - [showCadence]: ciclismo no registra cadencia (el rastreador la guarda
//    siempre en 0), por lo que no se muestra ni su dato ni su gráfica.
//
// UC-208: la meta del anillo sale de las metas de la persona según
// [categoryID].
//
// CAMBIO: la caminata vuelve a usar esta vista (se agregó [stepsOf] y
// [averageSpeedOf] pasó a ser opcional) y el AppBar usa widget.title.
//
// CAMBIO (UC-204): botón "Historial completo" ([historyBuilder]) y apertura en
// un registro concreto ([initialActivityID]), usada al tocar uno del historial.
//
// CAMBIO (compartir actividad): botón "Compartir actividad" en la tarjeta
// "Ruta recorrida".
class AerobicRecordsView<T extends IAerobics> extends StatefulWidget {
  const AerobicRecordsView({
    super.key,
    required this.title,
    required this.categoryID, // UC-208
    this.stepsOf,
    this.averageSpeedOf,
    this.showCadence = true,
    this.historyBuilder, // UC-204
    this.initialActivityID, // UC-204
  }) : assert(
         (stepsOf == null) != (averageSpeedOf == null),
         'Indica stepsOf (caminata) o averageSpeedOf (running / ciclismo)',
       );

  /// Título del AppBar.
  final String title;

  /// UC-208: ejercicio (ExerciseCategoryIds): decide de cuál de las metas de la
  /// persona se toma la del anillo.
  final int categoryID;

  /// Pasos del registro. Si se indica, la pantalla se centra en los pasos.
  final int? Function(T activity)? stepsOf;

  /// Velocidad promedio del registro en m/s.
  final double? Function(T activity)? averageSpeedOf;

  final bool showCadence;

  /// UC-204: pantalla del historial completo. Sin ella no se muestra el botón
  /// (p. ej. cuando esta pantalla se abrió desde el propio historial).
  final WidgetBuilder? historyBuilder;

  /// UC-204: registro en el que abre la pantalla; por defecto, el más reciente.
  final String? initialActivityID;

  @override
  State<AerobicRecordsView<T>> createState() => _AerobicRecordsViewState<T>();
}

class _AerobicRecordsViewState<T extends IAerobics>
    extends State<AerobicRecordsView<T>> {
  List<T> records = [];
  int? _index;


  bool get _hasPrevious => (_index ?? 0) > 0;
  bool get _hasNext => _index != null && _index! < records.length - 1;

  // String get title => 'Actividad';

  void _onRecordsLoaded(List<T> list) {
    records = list;
    // Se elige el pedido (UC-204) o el más reciente solo la primera vez y se
    // mantiene en rango.
    if (_index == null && widget.initialActivityID != null) {
      final found = list.indexWhere(
        (r) => r.activityID == widget.initialActivityID,
      );
      if (found >= 0) _index = found;
    }
    _index = (_index ?? list.length - 1).clamp(0, list.length - 1);
  }

  void _goPrevious() {
    if (!_hasPrevious) return;
    setState(() => _index = _index! - 1);
    _requestSamplesForCurrent(records[_index!].activityID!);
  }

  void _goNext() {
    if (!_hasNext) return;
    setState(() => _index = _index! + 1);
    _requestSamplesForCurrent(records[_index!].activityID!);
  }

  void _requestSamplesForCurrent(String activityID) {
    context.read<ExerciseGetSamplesBLoc>().add(
      ExerciseGetSamplesEvent(activityID),
    );
  }

  @override
  void initState() {
    super.initState();
    context.read<ExerciseGoalsBloc>().add(const LoadExerciseGoalsEvent()); // UC-208
    context.read<ExerciseGetAllBLoc>().add(ExerciseGetAllEvent());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(
        elevation: 0,
        centerTitle: true,
        title: CustomTextWidget(
          label: widget.title,
          fontSize: context.fontsSize.headline,
          fontWeight: FontWeight.w800,
        ),
      ),

      body: SafeArea(
        child: MultiBlocListener(
          listeners: [
            BlocListener<ExerciseGetAllBLoc, ExerciseState>(
              listener: (context, state) {
                if (state is ExerciseListLoaded &&
                    (state.data?.isNotEmpty ?? false)) {
                  _onRecordsLoaded(state.data!.cast<T>());
                  _requestSamplesForCurrent(records[_index!].activityID!);
                }

                if (state is ExerciseError) {
                  CustomSnackBar.showError(context, state.message);
                }
              },
            ),
            BlocListener<ExerciseGetSamplesBLoc, ExerciseState>(
              listener: (context, state) {
                if (state is ExerciseError) {
                  CustomSnackBar.showError(context, state.message);
                }
              },
            ),
          ],
          child: BlocBuilder<ExerciseGetAllBLoc, ExerciseState>(
            builder: (context, state) {
              if (state is ExerciseLoading) {
                return const Center(child: CircularProgressIndicator());
              }

              if (state is ExerciseListLoaded) {
                final data = state.data;
                // Flujo alterno: sin registros → pantalla informativa
                // ("Agregue más registros para ver datos").
                if (data == null || data.isEmpty) {
                  return const EmptyExercisePage();
                }

                _onRecordsLoaded(data.cast<T>());
                return _buildContent(records[_index!]);
              }

              if (state is ExerciseError) {
                return const EmptyExercisePage();
              }

              return const Center(child: CircularProgressIndicator());
            },
          ),
        ),
      ),
    );
  }

  Widget _buildContent(T activity) {
    final spacing = context.spacing;
    final registeredAt = activity.registeredAt ?? DateTime.now();
    final duration = activity.duration ?? Duration.zero;
    final distanceMeters = activity.distance ?? 0;
    // CAMBIO: con stepsOf (caminata) el anillo y el titular cuentan pasos.
    final countsSteps = widget.stepsOf != null;
    final steps = widget.stepsOf?.call(activity) ?? 0;

    return SingleChildScrollView(
      padding: EdgeInsets.all(spacing.md),
      child: Column(
        children: [
          RecordListPaginator(
            title: formatDateWithWord(registeredAt),
            subtitle: formatTime(registeredAt),
            amountItems: 'Registro ${_index! + 1} de ${records.length}',
            hasPrevious: _hasPrevious,
            hasNext: _hasNext,
            onPrevious: _goPrevious,
            onNext: _goNext,
          ),
          SizedBox(height: spacing.lg),

          // ── Historial completo (UC-204) ──────────────────────────
          if (widget.historyBuilder != null) ...[
            SimpleButton(
              label: 'Historial completo',
              fontWeight: FontWeight.w700,
              sameColorAsBorder: true,
              color: context.colors.tertiary,
              textColor: context.colors.textAlt,
              fullWidth: true,
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: widget.historyBuilder!),
              ),
            ),
            SizedBox(height: spacing.lg),
          ],

          // ── Meta (UC-208) ────────────────────────────────────────
          // Invita a establecer una meta propia mientras se usa la
          // predeterminada, y el resumen usa la meta vigente.
          BlocBuilder<ExerciseGoalsBloc, ExerciseGoalsState>(
            builder: (context, goalsState) {
              final goals = goalsState.goals;
              final goal = goals.targetFor(widget.categoryID);

              return Column(
                children: [
                  if (!goals.isCustom(widget.categoryID)) ...[
                    GoalIncentiveBanner(
                      categoryID: widget.categoryID,
                      currentTarget: goal,
                      onSetGoal: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const ProfileMainPage(),
                        ),
                      ),
                    ),
                    SizedBox(height: spacing.lg),
                  ],

                  // ── Resumen ──────────────────────────────────────────
                  // CAMBIO: el contenido pasó a AerobicSummaryContent, que
                  // también usa la actividad reciente del Home.
                  ActivitySectionCard(
                    title: 'Resumen',
                    child: AerobicSummaryContent(
                      activity: activity,
                      categoryID: widget.categoryID,
                      goal: goal,
                      steps: countsSteps ? steps : null,
                      averageSpeed: widget.averageSpeedOf?.call(activity),
                    ),
                  ),
                ],
              );
            },
          ),
          SizedBox(height: spacing.lg),

          // ── Ruta recorrida ───────────────────────────────────────
          ActivitySectionCard(
            title: 'Ruta recorrida',
            child: Column(
              children: [
                BlocBuilder<ExerciseGetSamplesBLoc, ExerciseState>(
                  builder: (context, samplesState) {
                    if (samplesState is ExerciseSamplesLoaded) {
                      // Se descartan coordenadas inválidas, como (0, 0)
                      // guardadas antes del primer GPS válido.
                      final points = validRoutePoints(
                        samplesState.data ?? const <IActivitySample>[],
                      );
                      return RouteMapCard(
                        key: ValueKey(activity.activityID),
                        points: points,
                      );
                    }
                    return ActivitySectionPlaceholder(
                      isLoading:
                          samplesState is ExerciseInitial ||
                          samplesState is ExerciseLoading,
                    );
                  },
                ),
                SizedBox(height: spacing.md),
                Divider(color: context.colors.border),
                SizedBox(height: spacing.sm),
                ActivityStatsGrid(
                  stats: [
                    (
                      label: 'Distancia',
                      value: formatKilometers(distanceMeters),
                    ),
                    (label: 'Ritmo', value: formatPaceLabel(activity.avgPace)),
                    if (widget.showCadence)
                      (
                        label: 'Cadencia',
                        value:
                            '${(activity.avgCadence ?? 0).toStringAsFixed(0)} pasos/min',
                      ),
                    (
                      label: 'Desnivel',
                      value:
                          '${(activity.elevationGain ?? 0).toStringAsFixed(0)} m',
                    ),
                    (label: 'Tiempo', value: formatDurationLabel(duration)),
                  ],
                ),
                // CAMBIO (compartir actividad): imagen con la ruta y datos de
                // este registro. Aparece cuando ya se leyó su ruta.
                BlocBuilder<ExerciseGetSamplesBLoc, ExerciseState>(
                  builder: (context, samplesState) {
                    if (samplesState is! ExerciseSamplesLoaded) {
                      return const SizedBox.shrink();
                    }
                    return Padding(
                      padding: EdgeInsets.only(top: spacing.md),
                      child: SimpleButton(
                        label: 'Compartir actividad',
                        fontWeight: FontWeight.w700,
                        sameColorAsBorder: true,
                        color: context.colors.secondary,
                        textColor: context.colors.textAlt,
                        fullWidth: true,
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ShareActivityPage(
                              summary: ActivitySummary.fromActivity(
                                activity,
                                route: validRoutePoints(
                                  samplesState.data ??
                                      const <IActivitySample>[],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          SizedBox(height: spacing.lg),

          // ── Estadísticas ─────────────────────────────────────────
          ActivitySectionCard(
            title: 'Estadísticas',
            child: BlocBuilder<ExerciseGetSamplesBLoc, ExerciseState>(
              builder: (context, samplesState) {
                if (samplesState is ExerciseSamplesLoaded) {
                  final samples =
                      samplesState.data ?? const <IActivitySample>[];
                  if (samples.isEmpty) {
                    return const ActivitySectionPlaceholder(isLoading: false);
                  }
                  return ActivityMetricChart(
                    metrics: _chartMetrics(activity, samples),
                  );
                }
                return ActivitySectionPlaceholder(
                  isLoading:
                      samplesState is ExerciseInitial ||
                      samplesState is ExerciseLoading,
                );
              },
            ),
          ),
          SizedBox(height: spacing.lg),
        ],
      ),
    );
  }

  /// Datos que el usuario puede elegir para observar en la gráfica.
  List<ActivityChartMetric> _chartMetrics(
    T activity,
    List<IActivitySample> data,
  ) {
    final times = data.map((s) => s.timestampMs).toList();

    return [
      // CAMBIO: la primera gráfica es Pasos (caminata) o Velocidad (resto).
      if (widget.stepsOf != null)
        ActivityChartMetric(
          label: 'Pasos',
          unit: 'pasos',
          icon: Icons.directions_walk,
          decimals: 0,
          summaryValue: widget.stepsOf!(activity)?.toString(),
          values: data.map((s) => s.steps?.toDouble()).toList(),
          times: times,
        )
      else
        ActivityChartMetric(
          label: 'Velocidad',
          unit: 'km/h',
          icon: Icons.speed,
          summaryValue: formatSpeedKmh(widget.averageSpeedOf!(activity)),
          // Las muestras guardan m/s.
          values: data
              .map((s) => s.speed == null ? null : s.speed! * 3.6)
              .toList(),
          times: times,
        ),
      ActivityChartMetric(
        label: 'Distancia',
        unit: 'm',
        icon: Icons.straighten,
        summaryValue: formatKilometers(activity.distance),
        values: data.map((s) => s.distance).toList(),
        times: times,
      ),
      ActivityChartMetric(
        label: 'Elevación',
        unit: 'm',
        icon: Icons.terrain,
        summaryValue: '${(activity.elevationGain ?? 0).toStringAsFixed(1)} m',
        values: data.map((s) => s.elevation).toList(),
        times: times,
      ),
      ActivityChartMetric(
        label: 'Ritmo',
        unit: 'min/km',
        icon: Icons.timeline,
        summaryValue: formatPaceLabel(activity.avgPace),
        values: data.map((s) => s.pace).toList(),
        times: times,
      ),
      if (widget.showCadence)
        // CAMBIO (cadencia): la gráfica va en pasos/min como el resumen. Las
        // muestras guardan pasos por segundo.
        ActivityChartMetric(
          label: 'Cadencia',
          unit: 'pasos/min',
          icon: Icons.bolt,
          decimals: 0,
          summaryValue:
              '${(activity.avgCadence ?? 0).toStringAsFixed(0)} pasos/min',
          values: data
              .map((s) => s.cadence == null ? null : s.cadence! * 60)
              .toList(),
          times: times,
        ),
    ];
  }
}
