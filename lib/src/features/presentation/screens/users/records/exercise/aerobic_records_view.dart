import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/models/exercise_samples.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_state.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/exercise/empty_exercise_page.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/activity_formatters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/fomaters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/route_points.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/activity_cards.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/activity_metric_chart.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/exercise_list_widgets.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/route_map_card.dart';

// UC-203 · PANTALLA "ACTIVIDAD" PARA RUNNING Y CICLISMO (archivo nuevo)
//
// Mismo diseño que la pantalla de caminatas (mockup "Actividad"): paginador
// de fecha y tres tarjetas: Resumen, Ruta recorrida y Estadísticas.
//
// Running y ciclismo eran dos copias casi idénticas, así que comparten esta
// vista. Cada página (RunningRecordsPage / CyclingRecordsPage) conserva su
// propio MultiBlocProvider con su repositorio y solo indica lo que cambia:
//  - [averageSpeedOf]: la velocidad promedio vive en cada modelo por separado.
//  - [showCadence]: ciclismo no registra cadencia (el rastreador la guarda
//    siempre en 0), por lo que no se muestra ni su dato ni su gráfica.
//
// Diferencias con caminata: el anillo mide distancia (meta de 10 km, la misma
// de antes: 10000 m) en lugar de pasos, y se muestra velocidad.
class AerobicRecordsView<T extends IAerobics> extends StatefulWidget {
  const AerobicRecordsView({
    super.key,
    required this.averageSpeedOf,
    this.showCadence = true,
  });

  /// Velocidad promedio del registro en m/s.
  final double? Function(T activity) averageSpeedOf;

  final bool showCadence;

  @override
  State<AerobicRecordsView<T>> createState() => _AerobicRecordsViewState<T>();
}

class _AerobicRecordsViewState<T extends IAerobics>
    extends State<AerobicRecordsView<T>> {
  /// Meta del anillo en kilómetros (antes: 10000 m).
  static const _distanceGoalKm = 10;

  List<T> records = [];
  int? _index;

  bool get _hasPrevious => (_index ?? 0) > 0;
  bool get _hasNext => _index != null && _index! < records.length - 1;

  void _onRecordsLoaded(List<T> list) {
    records = list;
    // Se elige el más reciente solo la primera vez y se mantiene en rango.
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
          label: 'Actividad',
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
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(state.message)));
                }
              },
            ),
            BlocListener<ExerciseGetSamplesBLoc, ExerciseState>(
              listener: (context, state) {
                if (state is ExerciseError) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(state.message)));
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
    final averageSpeed = widget.averageSpeedOf(activity);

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

          // ── Resumen ──────────────────────────────────────────────
          ActivitySectionCard(
            title: 'Resumen',
            child: ActivitySummaryContent(
              ringAmount: distanceMeters / 1000,
              ringGoal: _distanceGoalKm,
              ringLabel: 'km',
              ringDecimals: 1,
              headlineCaption: 'Has recorrido',
              headline: formatKilometers(distanceMeters),
              rows: [
                (label: 'Tiempo', value: formatDurationLabel(duration)),
                (label: 'Velocidad', value: formatSpeedKmh(averageSpeed)),
                (
                  label: 'Calorías',
                  value:
                      '${(activity.caloriesBurned ?? 0).toStringAsFixed(1)} kcal',
                ),
              ],
            ),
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
      ActivityChartMetric(
        label: 'Velocidad',
        unit: 'km/h',
        icon: Icons.speed,
        summaryValue: formatSpeedKmh(widget.averageSpeedOf(activity)),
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
        ActivityChartMetric(
          label: 'Cadencia',
          unit: 'pasos/s',
          icon: Icons.bolt,
          decimals: 2,
          summaryValue:
              '${(activity.avgCadence ?? 0).toStringAsFixed(0)} pasos/min',
          values: data.map((s) => s.cadence).toList(),
          times: times,
        ),
    ];
  }
}
