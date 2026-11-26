import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:latlong2/latlong.dart';
import 'package:salud_ulv_app/src/core/models/exercise_summaries.dart';
import 'package:salud_ulv_app/src/core/models/exercises.dart';
import 'package:salud_ulv_app/src/core/usecase/exercises/get_summart.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/exercise_bloc/exercise_state.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/exercise/empty_exercise_page.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/activity_formatters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/fomaters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/activity_cards.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/activity_metric_chart.dart';
// CAMBIO (UC-304): el encabezado de mes pasó a HistoryMonthHeader, compartido
// con el historial antropométrico.
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/anthro_history_widgets.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/data_tiles.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/exercise_list_widgets.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/graphs.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/snackbar.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/tab_bar.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/tabs_menu.dart';

// UC-204 · HISTORIAL COMPLETO DE LAS ACTIVIDADES AERÓBICAS (archivo nuevo)
//
// Dos pestañas fijas, cada una con su propio scroll:
//  - Sumatoria: periodo (semana / mes / año), progreso con gráfica y totales.
//  - Registros: listado de todas las actividades agrupado por mes.
//
// Igual que AerobicRecordsView, la comparten caminata, running y ciclismo: cada
// página (AllWalkRecordsPage / AllRunningRecordsPage / AllCyclingRecordsPage)
// conserva su MultiBlocProvider con su repositorio y solo indica:
//  - [title]: ejercicio, para el AppBar.
//  - [progressPageBuilder]: pantalla de progreso que abre al tocar un registro.
//
// El periodo cambia el progreso y los totales; el listado siempre está
// completo.
class AerobicFullHistoryView<T extends IAerobics> extends StatefulWidget {
  const AerobicFullHistoryView({
    super.key,
    required this.title,
    required this.progressPageBuilder,
  });

  final String title;
  final Widget Function(String activityID) progressPageBuilder;

  @override
  State<AerobicFullHistoryView<T>> createState() =>
      _AerobicFullHistoryViewState<T>();
}

/// Cómo se muestra cada dato del resumen. [scale] convierte la unidad guardada
/// (metros, segundos, m/s) a [unit].
typedef _MetricStyle = ({
  String label,
  String unit,
  IconData icon,
  double scale,
  int decimals,
});

const Map<String, _MetricStyle> _metricStyles = {
  'Pasos': (
    label: 'Pasos',
    unit: 'pasos',
    icon: Icons.directions_walk,
    scale: 1,
    decimals: 0,
  ),
  'Distancia': (
    label: 'Distancia',
    unit: 'km',
    icon: Icons.straighten,
    scale: 1 / 1000,
    decimals: 2,
  ),
  'Duración': (
    label: 'Tiempo',
    unit: 'min',
    icon: Icons.timer_outlined,
    scale: 1 / 60,
    decimals: 0,
  ),
  'Calorias quemadas': (
    label: 'Calorías',
    unit: 'kcal',
    icon: Icons.local_fire_department_outlined,
    scale: 1,
    decimals: 0,
  ),
  'Elevación': (
    label: 'Elevación',
    unit: 'm',
    icon: Icons.terrain,
    scale: 1,
    decimals: 0,
  ),
  'Ritmo': (
    label: 'Ritmo',
    unit: 'min/km',
    icon: Icons.timeline,
    scale: 1,
    decimals: 1,
  ),
  'Velocidad': (
    label: 'Velocidad',
    unit: 'km/h',
    icon: Icons.speed,
    scale: 3.6,
    decimals: 1,
  ),
  'Pasos por minuto': (
    label: 'Cadencia',
    unit: 'pasos/min',
    icon: Icons.bolt,
    scale: 1,
    decimals: 0,
  ),
};

enum _HistoryChart { bar, line, histogram }

class _AerobicFullHistoryViewState<T extends IAerobics>
    extends State<AerobicFullHistoryView<T>> {
  SummaryPeriod _period = SummaryPeriod.week;
  _HistoryChart _chart = _HistoryChart.bar;
  String? _metric;

  @override
  void initState() {
    super.initState();
    context.read<ExerciseGetAllBLoc>().add(ExerciseGetAllEvent());
    context.read<ExerciseSummaryBloc>().add(ExerciseGetSummary(_period));
  }

  void _selectPeriod(SummaryPeriod period) {
    setState(() => _period = period);
    context.read<ExerciseSummaryBloc>().add(ExerciseGetSummary(period));
  }

  void _showError(BuildContext context, ExerciseState state) {
    if (state is ExerciseError) {
      CustomSnackBar.showError(context, state.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(
        elevation: 0,
        centerTitle: true,
        title: CustomTextWidget(
          label: 'Historial · ${widget.title}',
          fontSize: context.fontsSize.headline,
          fontWeight: FontWeight.w800,
        ),
      ),
      body: SafeArea(
        child: MultiBlocListener(
          listeners: [
            BlocListener<ExerciseGetAllBLoc, ExerciseState>(
              listener: _showError,
            ),
            BlocListener<ExerciseSummaryBloc, ExerciseState>(
              listener: _showError,
            ),
          ],
          child: BlocBuilder<ExerciseGetAllBLoc, ExerciseState>(
            builder: (context, state) {
              if (state is ExerciseListLoaded) {
                // Solo registros válidos: con identificador y fecha.
                final records =
                    (state.data ?? const [])
                        .cast<T>()
                        .where(
                          (r) => r.activityID != null && r.registeredAt != null,
                        )
                        .toList()
                      ..sort(
                        (a, b) => b.registeredAt!.compareTo(a.registeredAt!),
                      );

                if (records.isEmpty) return const EmptyExercisePage();
                return _buildContent(records);
              }

              if (state is ExerciseError) return const EmptyExercisePage();

              return const Center(child: CircularProgressIndicator());
            },
          ),
        ),
      ),
    );
  }

  Widget _buildContent(List<T> records) {
    final spacing = context.spacing;

    // Encabezado de mes (con su cantidad) seguido de sus actividades.
    final months = <DateTime, List<T>>{};
    for (final record in records) {
      final date = record.registeredAt!;
      (months[DateTime(date.year, date.month)] ??= []).add(record);
    }
    final items = <Object>[
      for (final entry in months.entries) ...[
        (month: entry.key, count: entry.value.length),
        ...entry.value,
      ],
    ];

    // PageStorageKey: cada pestaña recuerda dónde iba su scroll.
    return TabbedContainer(
      expandPage: true,
      pages: [
        TabPage(
          title: 'Sumatoria',
          child: SingleChildScrollView(
            key: const PageStorageKey('history-summary'),
            padding: EdgeInsets.all(spacing.sm),
            child: _buildSummarySection(),
          ),
        ),
        TabPage(
          title: 'Registros',
          // Lista perezosa: solo las tarjetas visibles piden su ruta.
          child: ListView.builder(
            key: const PageStorageKey('history-records'),
            padding: EdgeInsets.symmetric(horizontal: spacing.sm),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              return Padding(
                padding: EdgeInsets.only(bottom: spacing.sm),
                child: switch (item) {
                  (month: final DateTime month, count: final int count) =>
                    HistoryMonthHeader(
                      month: month,
                      countLabel: count == 1
                          ? '1 Actividad'
                          : '$count Actividades',
                    ),
                  _ => _HistoryItem(
                    key: ValueKey((item as T).activityID!),
                    activity: item,
                    onTap: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            widget.progressPageBuilder(item.activityID!),
                      ),
                    ),
                  ),
                },
              );
            },
          ),
        ),
      ],
    );
  }

  /// Selector de periodo, progreso con gráfica y totales.
  Widget _buildSummarySection() {
    final spacing = context.spacing;

    return Column(
      children: [
        CustomTabBar(
          initialIndex: _period.index,
          tabs: [
            TabItem(
              label: 'Semana',
              onTap: () => _selectPeriod(SummaryPeriod.week),
            ),
            TabItem(
              label: 'Mes',
              onTap: () => _selectPeriod(SummaryPeriod.month),
            ),
            TabItem(
              label: 'Año',
              onTap: () => _selectPeriod(SummaryPeriod.year),
            ),
          ],
        ),
        SizedBox(height: spacing.md),
        BlocBuilder<ExerciseSummaryBloc, ExerciseState>(
          builder: (context, state) {
            if (state is ExerciseSummaryLoaded && state.summary != null) {
              return _buildSummary(state.summary!);
            }
            return ActivitySectionPlaceholder(
              isLoading:
                  state is ExerciseInitial || state is ExerciseLoading,
            );
          },
        ),
      ],
    );
  }

  Widget _buildSummary(IExerciseSummary summary) {
    final spacing = context.spacing;
    final start = summary.startDate!;
    final end = summary.endDate!;
    final lastDay = DateTime(end.year, end.month, end.day - 1);
    final available = [
      for (final entry in summary.metrics.entries)
        if (_metricStyles.containsKey(entry.key) &&
            entry.value.count > 0 &&
            (entry.value.max ?? 0) > 0)
          entry.key,
    ];
    final count = summary.recordCount;

    return Column(
      children: [
        CustomTextWidget(
          label: 'Periodo: ${formatDate(start)} - ${formatDate(lastDay)}',
          fontSize: context.fontsSize.caption,
          fontWeight: FontWeight.w700,
        ),
        SizedBox(height: spacing.md),
        if (available.isEmpty)
          ActivitySectionCard(
            title: 'Progreso',
            child: CustomTextWidget(
              label: 'No hay actividades en este periodo',
              fontSize: context.fontsSize.body,
              color: context.colors.textSecondary,
            ),
          )
        else ...[
          ActivitySectionCard(
            title: 'Progreso',
            subtitle: count == 1 ? '1 actividad' : '$count actividades',
            child: _buildProgress(
              summary,
              available,
              available.contains(_metric) ? _metric! : available.first,
            ),
          ),
          SizedBox(height: spacing.md),
          ActivitySectionCard(
            title: 'Totales',
            child: Column(
              children: [
                for (final key in available)
                  Padding(
                    padding: EdgeInsets.only(bottom: spacing.sm),
                    child: _buildMetricCard(key, summary.metrics[key]!),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildProgress(
    IExerciseSummary summary,
    List<String> available,
    String selected,
  ) {
    final spacing = context.spacing;
    final colors = context.colors;
    final style = _metricStyles[selected]!;
    final averaged = averagedSummaryMetrics.contains(selected);
    final metric = summary.metrics[selected]!;
    final previous = summary.previousMetrics[selected];

    final current = averaged ? metric.average ?? 0 : metric.sum;
    final before = previous == null || previous.count == 0
        ? 0.0
        : averaged
        ? previous.average ?? 0
        : previous.sum;
    final change = before > 0 ? (current - before) / before * 100 : null;

    final headline = selected == 'Duración'
        ? formatDurationFromSeconds(current)
        : '${(current * style.scale).toStringAsFixed(style.decimals)} '
              '${style.unit}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final key in available) ...[
                MetricChip(
                  label: _metricStyles[key]!.label,
                  icon: _metricStyles[key]!.icon,
                  selected: key == selected,
                  onTap: () => setState(() => _metric = key),
                ),
                SizedBox(width: spacing.sm),
              ],
            ],
          ),
        ),
        SizedBox(height: spacing.md),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: CustomTextWidget(
                label: headline,
                labelSuffix: averaged ? 'promedio' : 'total',
                fontSize: context.fontsSize.headline,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (change != null)
              _ChangeBadge(
                percent: change,
                comparedTo: switch (_period) {
                  SummaryPeriod.week => 'vs semana anterior',
                  SummaryPeriod.month => 'vs mes anterior',
                  SummaryPeriod.year => 'vs año anterior',
                },
              ),
          ],
        ),
        SizedBox(height: spacing.md),
        CustomTabBar(
          initialIndex: _chart.index,
          selectedColor: colors.secondary.withAlpha(36),
          tabs: [
            TabItem(
              label: 'Barras',
              onTap: () => setState(() => _chart = _HistoryChart.bar),
            ),
            TabItem(
              label: 'Líneas',
              onTap: () => setState(() => _chart = _HistoryChart.line),
            ),
            TabItem(
              label: 'Histograma',
              onTap: () => setState(() => _chart = _HistoryChart.histogram),
            ),
          ],
        ),
        SizedBox(height: spacing.md),
        _buildChart(summary, selected, style),
      ],
    );
  }

  Widget _buildChart(
    IExerciseSummary summary,
    String selected,
    _MetricStyle style,
  ) {
    // La llave reinicia la animación al cambiar de dato, tipo o periodo.
    final key = ValueKey((selected, _chart, summary.startDate, summary.endDate));

    if (_chart == _HistoryChart.histogram) {
      return CustomDataChart(
        key: key,
        type: ChartType.histogram,
        height: 190,
        showStatistics: false,
        xAxisTitle: style.unit,
        yAxisTitle: 'Actividades',
        values: [
          for (final value in summary.samples[selected] ?? const <double>[])
            value * style.scale,
        ],
      );
    }

    // El periodo se toma del resumen mostrado (cantidad de tramos).
    final buckets = summary.buckets;
    final isWeek = buckets.length <= 7;
    final isYear = buckets.length == 12;

    return CustomDataChart(
      key: key,
      type: _chart == _HistoryChart.bar ? ChartType.bar : ChartType.line,
      height: 180,
      xAxisTitle: '',
      yAxisTitle: '',
      maxPoints: buckets.length,
      maxLabels: isWeek ? 7 : 6,
      pointStyle: ChartPointStyle(
        isCurved: false,
        showDots: isWeek || isYear,
        barChartWidth: isWeek
            ? 18
            : isYear
            ? 12
            : 5,
      ),
      values: [
        for (final bucket in buckets)
          (bucket.values[selected] ?? 0) * style.scale,
      ],
      times: [
        for (final bucket in buckets)
          isWeek
              ? formatShortWeekday(bucket.start.weekday)
              : isYear
              ? formatShortMonth(bucket.start.month)
              : '${bucket.start.day}',
      ],
    );
  }

  Widget _buildMetricCard(String key, MetricSummary metric) {
    final style = _metricStyles[key]!;

    if (key == 'Duración') {
      return DurationMetricCard(label: style.label, metric: metric);
    }

    final averaged = averagedSummaryMetrics.contains(key);
    return MetricSummaryCard(
      label: style.label,
      // "Pasos (pasos)" sería repetitivo.
      titleSuffix: key == 'Pasos' ? null : '(${style.unit})',
      metric: scaleMetric(metric, style.scale),
      showTotal: !averaged,
      totalDecimals: style.decimals,
      averageDecimals: style.decimals == 0 ? 1 : style.decimals,
      minDecimals: style.decimals,
      maxDecimals: style.decimals,
    );
  }
}

/// "↓ 8% vs semana anterior". Sin color de bueno/malo: en el ritmo, por
/// ejemplo, bajar es mejorar.
class _ChangeBadge extends StatelessWidget {
  const _ChangeBadge({required this.percent, required this.comparedTo});

  final double percent;
  final String comparedTo;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final rounded = percent.round();
    // Flecha como icono: el carácter no existe en todas las fuentes.
    final arrow = rounded == 0
        ? Icons.drag_handle
        : rounded > 0
        ? Icons.arrow_upward
        : Icons.arrow_downward;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: spacing.sm,
            vertical: spacing.xs,
          ),
          decoration: BoxDecoration(
            color: colors.secondary.withAlpha(36),
            borderRadius: BorderRadius.circular(spacing.radiusLg),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                arrow,
                size: context.iconSize.sm,
                color: colors.textPrimary,
                semanticLabel: rounded == 0
                    ? 'Sin cambio'
                    : rounded < 0
                    ? 'Bajó'
                    : 'Subió',
              ),
              SizedBox(width: spacing.xs),
              Text(
                '${rounded.abs()}%',
                style: TextStyle(
                  color: colors.textPrimary,
                  fontSize: context.fontsSize.body,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        CustomTextWidget(
          label: comparedTo,
          fontSize: context.fontsSize.details,
          color: colors.textSecondary,
        ),
      ],
    );
  }
}

/// Tarjeta del listado: pide su ruta al aparecer en pantalla.
class _HistoryItem extends StatefulWidget {
  const _HistoryItem({super.key, required this.activity, required this.onTap});

  final IAerobics activity;
  final VoidCallback onTap;

  @override
  State<_HistoryItem> createState() => _HistoryItemState();
}

class _HistoryItemState extends State<_HistoryItem> {
  @override
  void initState() {
    super.initState();
    context.read<ExerciseRoutesBloc>().add(
      ExerciseLoadRouteEvent(widget.activity.activityID!),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocSelector<ExerciseRoutesBloc, ExerciseState, List<LatLng>?>(
      selector: (state) => state is ExerciseRoutesLoaded
          ? state.routes[widget.activity.activityID]
          : null,
      builder: (context, route) => ActivityHistoryCard(
        activity: widget.activity,
        route: route,
        onTap: widget.onTap,
      ),
    );
  }
}
