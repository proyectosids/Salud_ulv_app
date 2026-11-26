import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:salud_ulv_app/src/core/data/source/local/sqflite/anthro_repo.dart';
import 'package:salud_ulv_app/src/core/data/source/token/current_user_service.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics_history.dart';
import 'package:salud_ulv_app/src/core/usecase/anthropometrics/get_history_usecase.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_bloc.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_event.dart';
import 'package:salud_ulv_app/src/features/presentation/bloc/anthro_bloc/anthro_state.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/anthropometrics/anthro_records_page.dart';
import 'package:salud_ulv_app/src/features/presentation/screens/users/records/anthropometrics/empty_anthro_page.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/helpers/fomaters.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/activity_cards.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/activity_metric_chart.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/anthro_history_widgets.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/comparison_tiles.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/graphs.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/tab_bar.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/tabs_menu.dart';

// UC-304 · HISTORIAL COMPLETO DE ANTROPOMETRÍA
//
// CAMBIO: este archivo era un esqueleto sin uso ("Lista de caminatas"); ahora
// es el historial completo, con el diseño del historial de actividades
// (UC-204). Dos pestañas fijas, cada una con su propio scroll:
//  - Progreso: periodo (mes / año / todo), gráfica de cada dato (barras,
//    líneas o histograma) y porcentaje de cambio entre el primer y el último
//    registro del periodo, separados en básicos y avanzados.
//  - Registros: todos los registros agrupados por mes. Al tocar uno se abre la
//    pantalla de progreso en ese registro.
//
// El periodo cambia el progreso; el listado siempre está completo.
class AllAnthroRecordsPage extends StatelessWidget {
  const AllAnthroRecordsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) => AnthroHistoryBloc(
        historyUsecase: GetAnthroHistoryUsecase(
          AnthroLocalStorage(),
          CurrentUserSession(),
        ),
      ),
      child: AnthroFullHistoryView(
        progressPageBuilder: (anthropometricID) => AnthroRecordsPage(
          initialRecordID: anthropometricID,
          showHistoryButton: false,
        ),
      ),
    );
  }
}

/// Contenido del historial. Necesita un [AnthroHistoryBloc] en el árbol.
class AnthroFullHistoryView extends StatefulWidget {
  const AnthroFullHistoryView({super.key, required this.progressPageBuilder});

  /// Pantalla de progreso que abre al tocar un registro.
  final Widget Function(String anthropometricID) progressPageBuilder;

  @override
  State<AnthroFullHistoryView> createState() => _AnthroFullHistoryViewState();
}

enum _HistoryChart { bar, line, histogram }

const Map<String, IconData> _attributeIcons = {
  'Peso': Icons.monitor_weight_outlined,
  'IMC': Icons.calculate_outlined,
  'Altura': Icons.height,
  'Masa Músculo Esquelética': Icons.fitness_center,
  'Masa grasa': Icons.opacity,
  'Porcentaje grasa': Icons.percent,
  'ICC': Icons.straighten,
};

/// "70.5 kg"; sin unidad para índices como el ICC.
String _format(double value, AnthroAttribute attribute) =>
    formatMetricValue(value, attribute.decimals, attribute.unit);

class _AnthroFullHistoryViewState extends State<AnthroFullHistoryView> {
  AnthroHistoryPeriod _period = AnthroHistoryPeriod.all;
  _HistoryChart _chart = _HistoryChart.line;
  String? _attributeKey;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() =>
      context.read<AnthroHistoryBloc>().add(AnthroHistoryRequested(_period));

  void _selectPeriod(AnthroHistoryPeriod period) {
    _period = period;
    _load();
  }

  Future<void> _openRecord(Anthropometrics record) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => widget.progressPageBuilder(record.anthropometricID!),
      ),
    );
    // Desde la pantalla de progreso se pueden agregar datos.
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: context.colors.background,
      appBar: AppBar(
        elevation: 0,
        centerTitle: true,
        title: CustomTextWidget(
          label: 'Historial · Antropometría',
          fontSize: context.fontsSize.headline,
          fontWeight: FontWeight.w800,
        ),
      ),
      body: SafeArea(
        child: BlocBuilder<AnthroHistoryBloc, AnthroState>(
          builder: (context, state) {
            if (state is AnthroHistoryLoaded) {
              // Flujo en fallo: sin registros → pantalla informativa.
              final history = state.history;
              return history == null
                  ? const EmptyAnthroPage()
                  : _buildContent(history);
            }

            if (state is AnthroError) {
              return Center(
                child: CustomTextWidget(
                  label: state.message,
                  fontSize: context.fontsSize.body,
                ),
              );
            }

            return const Center(child: CircularProgressIndicator());
          },
        ),
      ),
    );
  }

  Widget _buildContent(AnthroHistory history) {
    final spacing = context.spacing;

    // Encabezado de mes (con su cantidad) seguido de sus registros.
    final months = <DateTime, List<Anthropometrics>>{};
    for (final record in history.records) {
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
          title: 'Progreso',
          child: SingleChildScrollView(
            key: const PageStorageKey('anthro-history-progress'),
            padding: EdgeInsets.all(spacing.sm),
            child: _buildProgressTab(history),
          ),
        ),
        TabPage(
          title: 'Registros',
          child: ListView.builder(
            key: const PageStorageKey('anthro-history-records'),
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
                          ? '1 Registro'
                          : '$count Registros',
                    ),
                  _ => AnthroHistoryCard(
                    key: ValueKey((item as Anthropometrics).anthropometricID!),
                    record: item,
                    onTap: () => _openRecord(item),
                  ),
                },
              );
            },
          ),
        ),
      ],
    );
  }

  /// Selector de periodo, gráfica del dato elegido y cambios de cada dato.
  Widget _buildProgressTab(AnthroHistory history) {
    final spacing = context.spacing;
    final series = history.series;
    final selected = series.isEmpty
        ? null
        : series.firstWhere(
            (s) => s.attribute.key == _attributeKey,
            orElse: () => series.first,
          );
    final count = history.periodRecordCount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CustomTabBar(
          initialIndex: _period.index,
          tabs: [
            TabItem(
              label: 'Mes',
              onTap: () => _selectPeriod(AnthroHistoryPeriod.month),
            ),
            TabItem(
              label: 'Año',
              onTap: () => _selectPeriod(AnthroHistoryPeriod.year),
            ),
            TabItem(
              label: 'Todo',
              onTap: () => _selectPeriod(AnthroHistoryPeriod.all),
            ),
          ],
        ),
        SizedBox(height: spacing.md),
        Center(
          child: CustomTextWidget(
            label:
                'Periodo: ${formatDate(history.startDate)} - '
                '${formatDate(history.endDate)}',
            fontSize: context.fontsSize.caption,
            fontWeight: FontWeight.w700,
          ),
        ),
        SizedBox(height: spacing.md),
        if (selected == null)
          ActivitySectionCard(
            title: 'Progreso',
            child: CustomTextWidget(
              label: 'No hay registros en este periodo',
              fontSize: context.fontsSize.body,
              color: context.colors.textSecondary,
            ),
          )
        else ...[
          ActivitySectionCard(
            title: 'Progreso',
            subtitle: count == 1 ? '1 registro' : '$count registros',
            child: _buildProgress(history, selected),
          ),
          ..._buildChanges(series, advanced: false),
          ..._buildChanges(series, advanced: true),
        ],
      ],
    );
  }

  Widget _buildProgress(AnthroHistory history, AnthroSeries selected) {
    final spacing = context.spacing;
    final colors = context.colors;
    final attribute = selected.attribute;
    final change = selected.change;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildChips(history.series, selected, advanced: false),
        SizedBox(height: spacing.sm),
        _buildChips(history.series, selected, advanced: true),
        SizedBox(height: spacing.md),
        CustomTextWidget(
          label: attribute.title,
          fontSize: context.fontsSize.caption,
          color: colors.textSecondary,
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: CustomTextWidget(
                label: '${_format(selected.last, attribute)} ',
                labelSuffix: 'último',
                fontSize: context.fontsSize.headline,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (change != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  TrendBadge(
                    trend: change.trend,
                    percentageChange: change.percentageChange,
                  ),
                  CustomTextWidget(
                    label: 'vs primer registro',
                    fontSize: context.fontsSize.details,
                    color: colors.textSecondary,
                  ),
                ],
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
        _buildChart(history, selected),
        SizedBox(height: spacing.md),
        ActivityStatsGrid(
          stats: [
            (label: 'Promedio', value: _format(selected.average, attribute)),
            (label: 'Mínimo', value: _format(selected.min, attribute)),
            (label: 'Máximo', value: _format(selected.max, attribute)),
          ],
        ),
      ],
    );
  }

  /// Datos que se pueden graficar, con su grupo (básicos o avanzados).
  Widget _buildChips(
    List<AnthroSeries> series,
    AnthroSeries selected, {
    required bool advanced,
  }) {
    final spacing = context.spacing;
    final group = [
      for (final s in series)
        if (s.attribute.isAdvanced == advanced) s.attribute,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomTextWidget(
          label: advanced ? 'Datos avanzados' : 'Datos básicos',
          fontSize: context.fontsSize.details,
          fontWeight: FontWeight.w700,
          color: context.colors.textSecondary,
        ),
        SizedBox(height: spacing.xs),
        if (group.isEmpty)
          CustomTextWidget(
            label: 'Sin datos en este periodo',
            fontSize: context.fontsSize.details,
            color: context.colors.textSecondary,
          )
        else
          // Wrap y no scroll horizontal: así ningún dato queda escondido.
          Wrap(
            spacing: spacing.sm,
            runSpacing: spacing.sm,
            children: [
              for (final attribute in group)
                MetricChip(
                  label: attribute.shortTitle,
                  icon: _attributeIcons[attribute.key]!,
                  selected: attribute.key == selected.attribute.key,
                  onTap: () => setState(() => _attributeKey = attribute.key),
                ),
            ],
          ),
      ],
    );
  }

  Widget _buildChart(AnthroHistory history, AnthroSeries selected) {
    final attribute = selected.attribute;
    // La llave reinicia la animación al cambiar de dato, tipo o periodo.
    final key = ValueKey((attribute.key, _chart, history.period));

    if (_chart == _HistoryChart.histogram) {
      return CustomDataChart(
        key: key,
        type: ChartType.histogram,
        height: 190,
        fitToData: true,
        showStatistics: false,
        xAxisTitle: attribute.unit.isEmpty
            ? attribute.shortTitle
            : attribute.unit,
        yAxisTitle: 'Registros',
        values: selected.values,
      );
    }

    final points = selected.points;
    final severalYears = points.first.date.year != points.last.date.year;

    return CustomDataChart(
      key: key,
      type: _chart == _HistoryChart.bar ? ChartType.bar : ChartType.line,
      height: 180,
      fitToData: true,
      xAxisTitle: '',
      yAxisTitle: '',
      // Una barra o punto por registro: no se promedian mediciones.
      maxPoints: points.length,
      maxLabels: 5,
      pointStyle: ChartPointStyle(
        isCurved: false,
        showDots: points.length <= 24,
        barChartWidth: (180 / points.length).clamp(2, 18).toDouble(),
      ),
      tooltipLabelBuilder: (value, time) =>
          '${_format(value.toDouble(), attribute)}\n$time',
      values: selected.values,
      // "día/mes", o "mes/año" cuando los registros abarcan varios años.
      times: [
        for (final point in points)
          severalYears
              ? '${point.date.month}/${point.date.year % 100}'
              : '${point.date.day}/${point.date.month}',
      ],
    );
  }

  /// Primer valor, último valor y porcentaje de cada dato de un grupo.
  List<Widget> _buildChanges(
    List<AnthroSeries> series, {
    required bool advanced,
  }) {
    final spacing = context.spacing;
    final group = [
      for (final s in series)
        if (s.attribute.isAdvanced == advanced) s,
    ];
    if (group.isEmpty) return const [];

    String dateOf(AnthroPoint point) => formatDate(point.date);

    return [
      SizedBox(height: spacing.md),
      ActivitySectionCard(
        title: advanced ? 'Cambios · Avanzados' : 'Cambios · Básicos',
        child: Column(
          children: [
            for (final s in group)
              Padding(
                padding: EdgeInsets.only(bottom: spacing.sm),
                child: s.change == null
                    ? SizedBox(
                        width: double.infinity,
                        child: CustomTextWidget(
                          labelPrefix: s.attribute.title,
                          label:
                              ': ${_format(s.last, s.attribute)}. Se necesitan '
                              '2 registros para calcular el cambio.',
                          fontSize: context.fontsSize.caption,
                        ),
                      )
                    : AnthroMetricComparisonCard(
                        metric: s.change!,
                        previousLabel: 'Primero\n${dateOf(s.points.first)}',
                        currentLabel: 'Último\n${dateOf(s.points.last)}',
                      ),
              ),
          ],
        ),
      ),
    ];
  }
}
