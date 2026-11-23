import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/walk_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/models/exercise_samples.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_all_exercise.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_all_samples.dart';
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

// UC-203 · PANTALLA "ACTIVIDAD" DE CAMINATAS (archivo reescrito)
//
// Qué cambió respecto a la versión anterior (mapa a pantalla completa con
// hoja deslizable y pestañas):
//  - Ahora sigue el mockup "Actividad": paginador de fecha y tres tarjetas
//    en una lista vertical: Resumen, Ruta recorrida y Estadísticas.
//  - Resumen y datos de la ruta salen del registro (Walk), por lo que se
//    ven aunque la actividad no tenga muestras; mapa y gráfica sí las
//    necesitan y muestran un aviso si faltan (antes el spinner no terminaba
//    y se perdía el paginador).
//  - El mapa en la tarjeta es de solo lectura (para no bloquear el scroll);
//    al tocarlo abre un mapa interactivo a pantalla completa. Ese mapa ya
//    aplica el estilo elegido (el botón de capas anterior no lo conectaba).
//  - Las gráficas apiladas se sustituyeron por ActivityMetricChart (el
//    usuario elige qué dato observar).
//  - Se muestra la cadencia en la ruta (el flujo del UC la pide).
//  - Los formateadores (km, tiempo, ritmo) y el aviso de sección ahora son
//    compartidos con running y ciclismo (activity_formatters.dart).
//  - Se conserva: carga de registros, paginador, petición de muestras por
//    registro, filtrado de puntos GPS inválidos y la pantalla sin registros.
class WalkRecordsPage extends StatelessWidget {
  const WalkRecordsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: [
        BlocProvider(
          create: (context) => ExerciseGetAllBLoc(
            allExerciseUseCase: GetAllExerciseUseCase(
              WalkRepo(),
              CurrentUserSession(),
            ),
          ),
        ),

        BlocProvider(
          create: (context) => ExerciseGetSamplesBLoc(
            getRecentSamplesUseCase: GetSamplesUseCase(WalkSamplesRepo()),
          ),
        ),
      ],

      child: const _WalkRecordsPage(),
    );
  }
}

class _WalkRecordsPage extends StatefulWidget {
  const _WalkRecordsPage();

  @override
  State<_WalkRecordsPage> createState() => _WalkRecordsPageState();
}

class _WalkRecordsPageState extends State<_WalkRecordsPage> {
  /// Meta diaria de pasos del anillo de progreso (mismo valor de antes).
  static const _stepsGoal = 10000;

  List<Walk> records = [];
  int? _index;

  bool get _hasPrevious => (_index ?? 0) > 0;
  bool get _hasNext => _index != null && _index! < records.length - 1;

  void _onWalksLoaded(List<Walk> list) {
    records = list;
    // Solo la primera vez se elige el más reciente; después se conserva y se
    // asegura que siga dentro del rango si la lista cambió.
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
                  _onWalksLoaded(state.data!.cast<Walk>());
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
                // Flujo alterno: sin registros se muestra la pantalla
                // informativa (incluye "Agregue más registros para ver datos").
                if (data == null || data.isEmpty) {
                  return const EmptyExercisePage();
                }

                _onWalksLoaded(data.cast<Walk>());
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

  Widget _buildContent(Walk walk) {
    final spacing = context.spacing;
    final registeredAt = walk.registeredAt ?? DateTime.now();
    final duration = walk.duration ?? Duration.zero;
    final steps = walk.steps ?? 0;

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
              ringAmount: steps,
              ringGoal: _stepsGoal,
              ringLabel: 'Pasos',
              headlineCaption: 'Has completado',
              headline: '$steps pasos',
              rows: [
                (label: 'Tiempo', value: formatDurationLabel(duration)),
                (label: 'Distancia', value: formatKilometers(walk.distance)),
                (
                  label: 'Calorías',
                  value:
                      '${(walk.caloriesBurned ?? 0).toStringAsFixed(1)} kcal',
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
                      // Registros antiguos pudieron guardar (0, 0) antes del
                      // primer GPS válido: se descartan para que la ruta no
                      // se estire hacia otro continente.
                      final points = validRoutePoints(
                        (samplesState.data ?? const <IActivitySample>[])
                            .whereType<WalkActivitySample>()
                            .toList(),
                      );
                      return RouteMapCard(
                        key: ValueKey(walk.activityID),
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
                      value: formatKilometers(walk.distance),
                    ),
                    (label: 'Ritmo', value: formatPaceLabel(walk.avgPace)),
                    (
                      label: 'Cadencia',
                      value:
                          '${(walk.avgCadence ?? 0).toStringAsFixed(0)} pasos/min',
                    ),
                    (
                      label: 'Desnivel',
                      value:
                          '${(walk.elevationGain ?? 0).toStringAsFixed(0)} m',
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
                  final samples = (samplesState.data ?? const [])
                      .whereType<WalkActivitySample>()
                      .toList();
                  if (samples.isEmpty) {
                    return const ActivitySectionPlaceholder(isLoading: false);
                  }
                  return ActivityMetricChart(
                    metrics: _chartMetrics(walk, samples),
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
    Walk walk,
    List<WalkActivitySample> data,
  ) {
    final times = data.map((s) => s.timestampMs).toList();

    return [
      ActivityChartMetric(
        label: 'Pasos',
        unit: 'pasos',
        icon: Icons.directions_walk,
        decimals: 0,
        summaryValue: walk.steps?.toString(),
        values: data.map((s) => s.steps?.toDouble()).toList(),
        times: times,
      ),
      ActivityChartMetric(
        label: 'Distancia',
        unit: 'm',
        icon: Icons.straighten,
        summaryValue: formatKilometers(walk.distance),
        values: data.map((s) => s.distance).toList(),
        times: times,
      ),
      ActivityChartMetric(
        label: 'Elevación',
        unit: 'm',
        icon: Icons.terrain,
        summaryValue: '${(walk.elevationGain ?? 0).toStringAsFixed(1)} m',
        values: data.map((s) => s.elevation).toList(),
        times: times,
      ),
      ActivityChartMetric(
        label: 'Ritmo',
        unit: 'min/km',
        icon: Icons.timeline,
        summaryValue: formatPaceLabel(walk.avgPace),
        values: data.map((s) => s.pace).toList(),
        times: times,
      ),
      ActivityChartMetric(
        label: 'Cadencia',
        unit: 'pasos/s',
        icon: Icons.bolt,
        decimals: 2,
        summaryValue: '${(walk.avgCadence ?? 0).toStringAsFixed(0)} pasos/min',
        values: data.map((s) => s.cadence).toList(),
        times: times,
      ),
    ];
  }
}
