

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:path/path.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';

/// Tipos de gráfica soportados por [CustomDataChart].
///
/// `circular` y `donut` representan la variante de anillo; `pie` representa
/// el pastel completo. Se conserva `line` y `bar` para no romper los usos
/// existentes del widget.
enum ChartType {
  line,
  bar,
  pie,
  circular,
  donut,
  histogram,
  regression,
  normality,
  boxPlot,
}

/// Datos para una categoría del diagrama de cajas.
/// Cada instancia representa una muestra independiente.
class BoxPlotSeries {
  final String label;
  final List<num> values;
  final Color? color;

  const BoxPlotSeries({
    required this.label,
    required this.values,
    this.color,
  });
}

/// Widget de gráficas reutilizable.
///
/// DATOS POR TIPO:
/// - line / bar: `values` y opcionalmente `times`.
/// - pie / circular / donut: `values`; `times` se usa como nombre de sector.
/// - histogram: `values` contiene las observaciones originales, no frecuencias.
/// - regression: `values` contiene Y y `xValues` contiene X. Si `xValues` es
///   null, se utiliza el índice de cada observación como X.
/// - normality: `values` contiene la muestra original. Se construye un Q-Q plot.
/// - boxPlot: usa `boxPlots`; si es null, se crea un grupo a partir de `values`.
///
/// Los tipos estadísticos usan los datos completos: no se aplica downsampling,
/// porque promediar observaciones alteraría la distribución y sus estadísticas.
class CustomDataChart extends StatelessWidget {
  final List<num> values;
  final List<dynamic>? times;
  final ChartType type;
  final double height;
  final double? width;

  // Header.
  final String? title;
  final double? titleSize;
  final String? valueData;
  final double? valueDataSize;

  // Ejes.
  final String? xAxisTitle;
  final String? yAxisTitle;
  final double? axisTitleSize;
  final bool grid;
  final Color? gridColor;

  // Apariencia compartida.
  final bool fill;
  final bool inverted;
  final String Function(num value, dynamic time)? tooltipLabelBuilder;
  final Color? tooltipBackgroundColor;
  final int maxPoints;
  final int maxLabels;
  final ChartPointStyle pointStyle;

  // Estadística / nuevos tipos.
  final List<num>? xValues;
  final List<BoxPlotSeries>? boxPlots;
  final int histogramBins;
  final bool histogramShowCurve;
  final bool showPieLabels;
  final bool showLegend;
  final String? centerText;
  final bool showStatistics;
  final bool showRegressionLine;
  final bool showNormalityReferenceLine;

  /// CAMBIO (UC-304): ajusta los ejes a datos que varían poco o son menores a 1
  /// (peso, índice cintura-cadera). Las líneas no parten de 0 (las barras sí),
  /// los ejes admiten decimales y las frecuencias del histograma son enteras.
  /// Sin él las gráficas se ven como antes.
  final bool fitToData;

  // Layout y animación.
  final double unboundedWidth;
  final Duration animationDuration;
  final Curve animationCurve;

  const CustomDataChart({
    super.key,
    required this.values,
    this.times,
    this.type = ChartType.line,
    this.height = 150,
    this.width,
    this.title,
    this.titleSize,
    this.valueData,
    this.valueDataSize,
    this.xAxisTitle,
    this.yAxisTitle,
    this.axisTitleSize = 12,
    this.grid = true,
    this.gridColor,
    this.fill = true,
    this.inverted = false,
    this.tooltipLabelBuilder,
    this.tooltipBackgroundColor,
    this.maxPoints = 15,
    this.maxLabels = 10,
    this.pointStyle = const ChartPointStyle(),
    this.xValues,
    this.boxPlots,
    this.histogramBins = 0,
    this.histogramShowCurve = false,
    this.showPieLabels = true,
    this.showLegend = true,
    this.centerText,
    this.showStatistics = true,
    this.showRegressionLine = true,
    this.showNormalityReferenceLine = true,
    this.fitToData = false,
    this.unboundedWidth = 320,
    this.animationDuration = const Duration(milliseconds: 650),
    this.animationCurve = Curves.easeInOutCubic,
  });

  bool get _swap => inverted && type == ChartType.line;

  bool get _isCircular =>
      type == ChartType.circular || type == ChartType.donut;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final rawData = <_ChartPoint>[];

    for (var i = 0; i < values.length; i++) {
      final value = values[i].toDouble();
      if (!value.isFinite) continue;
      rawData.add(
        _ChartPoint(
          value: value,
          time: times != null && i < times!.length ? times![i] : i,
        ),
      );
    }

    final resolvedBoxPlots = _resolveBoxPlots();
    final hasData = switch (type) {
      ChartType.boxPlot => resolvedBoxPlots.isNotEmpty,
      ChartType.regression => _hasRegressionData(),
      ChartType.normality => _hasNormalityData(rawData),
      ChartType.pie || ChartType.circular || ChartType.donut =>
        rawData.any((point) => point.value > 0),
      _ => rawData.isNotEmpty,
    };

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenWidth = MediaQuery.sizeOf(context).width;
        final double preferredWidth = width ??
            (constraints.hasBoundedWidth
                ? constraints.maxWidth
                : math.max(1.0, math.min(unboundedWidth, screenWidth)).toDouble());
        final double resolvedWidth = constraints.hasBoundedWidth
            ? math.min(preferredWidth, constraints.maxWidth).toDouble()
            : preferredWidth;

        return SizedBox(
          width: resolvedWidth,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (title != null || valueData != null) _buildHeader(context),
              if (!hasData)
                SizedBox(
                  height: height,
                  child: Center(
                    child: Text(
                      _emptyMessage(),
                      style: TextStyle(color: colors.textPrimary),
                    ),
                  ),
                )
              else
                _buildChart(context, rawData, resolvedBoxPlots),
            ],
          ),
        );
      },
    );
  }

  String _emptyMessage() {
    if (type == ChartType.regression) return 'Se necesitan al menos 2 valores X diferentes';
    if (type == ChartType.normality) return 'La muestra necesita al menos 3 valores con variación';
    if (type == ChartType.pie || _isCircular) return 'Sin valores positivos';
    return 'Sin datos';
  }

  List<BoxPlotSeries> _resolveBoxPlots() {
    if (boxPlots != null) {
      return boxPlots!
          .map((group) => BoxPlotSeries(
                label: group.label,
                values: group.values.where((v) => v.toDouble().isFinite).toList(),
                color: group.color,
              ))
          .where((group) => group.values.isNotEmpty)
          .toList();
    }
    final clean = values.where((v) => v.toDouble().isFinite).toList();
    if (clean.isEmpty) return const [];
    return [BoxPlotSeries(label: title ?? 'Datos', values: clean)];
  }

  List<Offset> _regressionPoints() {
    final points = <Offset>[];
    for (var i = 0; i < values.length; i++) {
      final y = values[i].toDouble();
      final x = xValues != null && i < xValues!.length
          ? xValues![i].toDouble()
          : i.toDouble();
      if (x.isFinite && y.isFinite) points.add(Offset(x, y));
    }
    return points;
  }

  bool _hasRegressionData() {
    final points = _regressionPoints();
    if (points.length < 2) return false;
    final firstX = points.first.dx;
    return points.any((point) => (point.dx - firstX).abs() > 1e-12);
  }

  bool _hasNormalityData(List<_ChartPoint> data) {
    if (data.length < 3) return false;
    final clean = data.map((point) => point.value).toList();
    final first = clean.first;
    return clean.any((value) => (value - first).abs() > 1e-12);
  }

  Widget _buildChart(
    BuildContext context,
    List<_ChartPoint> rawData,
    List<BoxPlotSeries> resolvedBoxPlots,
  ) {
    final colors = context.colors;

    switch (type) {
      case ChartType.line:
      case ChartType.bar:
        final validData = _downsample(rawData, maxPoints);
        final maxValue = validData.map((p) => p.value).reduce((a, b) => math.max(a, b).toDouble());
        var minY = 0.0;
        var maxY = maxValue <= 0 ? 1.0 : maxValue;
        var interval = _calculateNiceInterval(maxY);
        if (fitToData) {
          // CAMBIO (UC-304)
          (minY, maxY, interval) = _fittedRange(
            validData,
            fromZero: type == ChartType.bar || _swap,
          );
        }
        final chart = type == ChartType.line
            ? _buildLineChart(colors, validData, maxY, interval, minY)
            : _buildBarChart(colors, validData, maxY, interval);
        return SizedBox(height: height, child: chart);

      case ChartType.pie:
      case ChartType.circular:
      case ChartType.donut:
        return _buildPieChart(context, rawData);

      case ChartType.histogram:
      case ChartType.regression:
      case ChartType.normality:
      case ChartType.boxPlot:
        return SizedBox(
          height: height,
          width: double.infinity,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: animationDuration,
            curve: animationCurve,
            builder: (context, progress, child) {
              return CustomPaint(
                painter: _StatisticalChartPainter(
                  type: type,
                  values: rawData.map((point) => point.value).toList(),
                  regressionPoints: _regressionPoints(),
                  boxPlots: resolvedBoxPlots,
                  colors: _ChartColors(
                    primary: colors.primary,
                    secondary: colors.secondary,
                    tertiary: colors.tertiary,
                    onTertiary: colors.onTertiary,
                    text: colors.textPrimary,
                    surface: colors.surface,
                    grid: gridColor ?? colors.textPrimary.withOpacity(0.2),
                  ),
                  grid: grid,
                  fill: fill,
                  histogramBins: histogramBins,
                  histogramShowCurve: histogramShowCurve,
                  showStatistics: showStatistics,
                  showRegressionLine: showRegressionLine,
                  showNormalityReferenceLine: showNormalityReferenceLine,
                  xAxisTitle: xAxisTitle,
                  yAxisTitle: yAxisTitle,
                  axisTitleSize: axisTitleSize ?? 11,
                  maxLabels: maxLabels,
                  boxWidth: pointStyle.barChartWidth * 2,
                  lineWidth: pointStyle.lineWidth,
                  dotRadius: pointStyle.dotRadius,
                  progress: progress,
                  fitToData: fitToData, // CAMBIO (UC-304)
                ),
                child: const SizedBox.expand(),
              );
            },
          ),
        );
    }
  }

  // ------------------------------------------------------------
  // HEADER: conserva la presentación del widget original.
  // ------------------------------------------------------------

  Widget _buildHeader(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final fontSize = context.fontsSize;
    final titleText = title?.trim();
    final valueText = valueData?.trim();
    final hasTitle = titleText != null && titleText.isNotEmpty;
    final hasValue = valueText != null && valueText.isNotEmpty;

    if (!hasTitle && !hasValue) return const SizedBox();

    return Padding(
      padding: EdgeInsets.only(bottom: spacing.lg),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (hasTitle)
            Expanded(
              child: CustomTextWidget(
                label: titleText!,
                textAlign: TextAlign.left,
                color: colors.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: titleSize ?? fontSize.body,
              ),
            )
          else
            const Spacer(),
          if (hasValue) ...[
            if (hasTitle) SizedBox(width: spacing.md),
            Container(
              padding: EdgeInsets.symmetric(
                horizontal: spacing.md,
                vertical: spacing.xs,
              ),
              decoration: BoxDecoration(
                color: colors.primary.withOpacity(0.12),
                borderRadius: BorderRadius.circular(20),
              ),
              child: CustomTextWidget(
                label: valueText!,
                color: colors.secondary,
                fontWeight: FontWeight.w700,
                fontSize: valueDataSize ?? fontSize.body,
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ------------------------------------------------------------
  // PIE / CIRCULAR / DONUT
  // ------------------------------------------------------------

  Widget _buildPieChart(BuildContext context, List<_ChartPoint> data) {
    final colors = context.colors;
    final valid = data.where((point) => point.value > 0).toList();
    final total = valid.fold<double>(0, (sum, point) => sum + point.value);
    final palette = _palette(colors);
    final isRing = _isCircular;

    final sections = <PieChartSectionData>[];
    for (var i = 0; i < valid.length; i++) {
      final point = valid[i];
      final percentage = total == 0 ? 0 : point.value / total * 100;
      sections.add(
        PieChartSectionData(
          value: point.value,
          color: palette[i % palette.length],
          title: showPieLabels ? '${percentage.toStringAsFixed(0)}%' : '',
          titleStyle: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
          radius: math.min(height * 0.40, 82).toDouble(),
        ),
      );
    }

    final pie = SizedBox(
      height: height,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          PieChart(
            PieChartData(
              sections: sections,
              centerSpaceRadius: isRing ? math.min(height * 0.19, 38).toDouble() : 0.0,
              sectionsSpace: 3,
              pieTouchData: PieTouchData(enabled: true),
              borderData: FlBorderData(show: false),
            ),
            duration: animationDuration,
            curve: animationCurve,
          ),
          if (isRing)
            IgnorePointer(
              child: Center(
                child: Text(
                  centerText ?? total.toStringAsFixed(0),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: colors.textPrimary,
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
            ),
        ],
      ),
    );

    if (!showLegend) return pie;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        pie,
        const SizedBox(height: 8),
        Wrap(
          spacing: 14,
          runSpacing: 8,
          children: List.generate(valid.length, (index) {
            final point = valid[index];
            final label = times != null && index < times!.length
                ? _labelFor(times![index])
                : 'Categoría ${index + 1}';
            final percentage = point.value / total * 100;
            return Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: palette[index % palette.length],
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$label (${percentage.toStringAsFixed(1)}%)',
                  style: TextStyle(
                    color: colors.textPrimary.withOpacity(0.8),
                    fontSize: axisTitleSize ?? 11,
                  ),
                ),
              ],
            );
          }),
        ),
      ],
    );
  }

  List<Color> _palette(dynamic colors) => [
        colors.primary as Color,
        colors.secondary as Color,
        colors.tertiary as Color,
        colors.onTertiary as Color,
        (colors.primary as Color).withOpacity(0.65),
        (colors.secondary as Color).withOpacity(0.65),
      ];

  // ------------------------------------------------------------
  // GRID / AXES (line & bar, conservados del gráfico original)
  // ------------------------------------------------------------

  Color _gridLineColor(dynamic colors) =>
      gridColor ?? colors.textPrimary.withOpacity(0.2);

  FlGridData _gridData(dynamic colors, double interval) {
    final lineColor = _gridLineColor(colors);
    if (_swap) {
      return FlGridData(
        show: grid,
        drawHorizontalLine: false,
        drawVerticalLine: true,
        verticalInterval: interval,
        getDrawingVerticalLine: (value) =>
            FlLine(color: lineColor, strokeWidth: 1, dashArray: [4, 4]),
      );
    }
    return FlGridData(
      show: grid,
      drawHorizontalLine: true,
      drawVerticalLine: false,
      horizontalInterval: interval,
      getDrawingHorizontalLine: (value) =>
          FlLine(color: lineColor, strokeWidth: 1, dashArray: [4, 4]),
    );
  }

  TextStyle _axisStyle(dynamic colors) => TextStyle(
        color: colors.textPrimary.withOpacity(0.75),
        fontSize: axisTitleSize,
      );

  String? _axisTitleText(String? custom, String fallback) {
    final text = (custom ?? fallback).trim();
    return text.isEmpty ? null : text;
  }

  Widget? _axisNameWidget(dynamic colors, String? name) {
    if (name == null) return null;
    return Text(
      name,
      style: TextStyle(
        color: colors.textPrimary.withOpacity(0.6),
        fontSize: axisTitleSize ?? 11,
        fontWeight: FontWeight.w600,
      ),
    );
  }

  FlTitlesData _titlesData(
    dynamic colors,
    List<_ChartPoint> data,
    double interval,
  ) {
    final axisStyle = _axisStyle(colors);
    final xName = _axisTitleText(xAxisTitle, _swap ? 'Valor' : 'Tiempo');
    final yName = _axisTitleText(yAxisTitle, _swap ? 'Tiempo' : 'Valor');
    final nameSize = (axisTitleSize ?? 11) + 11;

    AxisTitles valueAxis({double reserved = 36, String? name}) => AxisTitles(
          axisNameWidget: _axisNameWidget(colors, name),
          axisNameSize: name == null ? 0 : nameSize,
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: reserved,
            interval: interval,
            getTitlesWidget: (value, meta) {
              final remainder = value % interval;
              final isMultiple = remainder.abs() < 1e-6 ||
                  (interval - remainder).abs() < 1e-6;
              if (!isMultiple) return const SizedBox.shrink();
              // CAMBIO (UC-304): con fitToData el intervalo puede ser < 1.
              return Text(
                value.toStringAsFixed(fitToData ? _decimalsFor(interval) : 0),
                style: axisStyle,
              );
            },
          ),
        );

    AxisTitles categoryAxis({required double reserved, String? name}) =>
        AxisTitles(
          axisNameWidget: _axisNameWidget(colors, name),
          axisNameSize: name == null ? 0 : nameSize,
          sideTitles: SideTitles(
            showTitles: true,
            reservedSize: reserved,
            interval: 1,
            getTitlesWidget: (value, meta) =>
                _categoryLabel(colors, value.round(), data),
          ),
        );

    const off = AxisTitles(sideTitles: SideTitles(showTitles: false));
    if (!_swap) {
      return FlTitlesData(
        topTitles: off,
        rightTitles: off,
        leftTitles: valueAxis(name: yName),
        bottomTitles: categoryAxis(reserved: 28, name: xName),
      );
    }
    return FlTitlesData(
      topTitles: off,
      rightTitles: off,
      leftTitles: categoryAxis(reserved: 44, name: yName),
      bottomTitles: valueAxis(reserved: 28, name: xName),
    );
  }

  // ------------------------------------------------------------
  // DATA HELPERS
  // ------------------------------------------------------------

  List<_ChartPoint> _downsample(List<_ChartPoint> data, int limit) {
    if (data.length <= limit || limit <= 0) return data;
    final bucketSize = (data.length / limit).ceil();
    final result = <_ChartPoint>[];
    for (var i = 0; i < data.length; i += bucketSize) {
      final end = math.min(i + bucketSize, data.length).toInt();
      final bucket = data.sublist(i, end);
      final average = bucket.map((p) => p.value).reduce((a, b) => a + b) /
          bucket.length;
      result.add(
        _ChartPoint(
          value: average,
          time: bucket[bucket.length ~/ 2].time,
        ),
      );
    }
    return result;
  }

  // CAMBIO (UC-304): límites e intervalo del eje de valores cuando fitToData.
  // Los límites quedan en múltiplos del intervalo para que se puedan rotular.
  (double, double, double) _fittedRange(
    List<_ChartPoint> data, {
    required bool fromZero,
  }) {
    var low = data.map((p) => p.value).reduce((a, b) => math.min(a, b));
    var high = data.map((p) => p.value).reduce((a, b) => math.max(a, b));
    if (fromZero) {
      low = 0;
      if (high <= 0) high = 1;
    } else {
      final spread = high - low;
      // Valores iguales: un margen proporcional para centrar la línea.
      final padding = spread > 1e-9
          ? spread * 0.15
          : (high == 0 ? 1.0 : high.abs() * 0.05);
      low = math.max(0, low - padding);
      high += padding;
    }

    final interval = _calculateNiceInterval(high - low, allowFraction: true);
    return (
      (low / interval + 1e-9).floorToDouble() * interval,
      (high / interval - 1e-9).ceilToDouble() * interval,
      interval,
    );
  }

  int _decimalsFor(double interval) => interval >= 1
      ? 0
      : (-math.log(interval) / math.ln10 - 1e-9).ceil().clamp(0, 4);

  double _calculateNiceInterval(
    double maxY, {
    int targetSteps = 4,
    bool allowFraction = false,
  }) {
    if (maxY <= 0) return 1;
    final rawStep = maxY / targetSteps;
    final magnitude = math.pow(10, (math.log(rawStep) / math.ln10).floor());
    final residual = rawStep / magnitude;
    final niceResidual = residual > 5
        ? 10.0
        : residual > 2
            ? 5.0
            : residual > 1
                ? 2.0
                : 1.0;
    final interval = niceResidual * magnitude;
    return interval < 1 && !allowFraction ? 1 : interval.toDouble();
  }

  String _labelFor(dynamic time) {
    if (time is DateTime) return '${time.day}/${time.month}';
    if (time is Duration) {
      final totalSeconds = time.inSeconds;
      if (totalSeconds < 60) return '${totalSeconds}s';
      final hours = time.inHours;
      final minutes = time.inMinutes.remainder(60);
      if (hours > 0) return '${hours}h${minutes}m';
      return '${minutes}m';
    }
    return time.toString();
  }

  String _tooltipTextFor(num value, dynamic time) {
    if (tooltipLabelBuilder != null) return tooltipLabelBuilder!(value, time);
    return '${value.toStringAsFixed(1)}\n${_labelFor(time)}';
  }

  Widget _categoryLabel(dynamic colors, int index, List<_ChartPoint> data) {
    if (index < 0 || index >= data.length) return const SizedBox.shrink();
    final safeMaxLabels = math.max(1, maxLabels);
    final labelStep = math.max(1, (data.length / safeMaxLabels).ceil());
    final isFirst = index == 0;
    final isLast = index == data.length - 1;
    if (!isFirst && !isLast && index % labelStep != 0) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: _swap
          ? const EdgeInsets.only(right: 8)
          : const EdgeInsets.only(top: 10),
      child: Text(_labelFor(data[index].time), style: _axisStyle(colors)),
    );
  }

  // ------------------------------------------------------------
  // LINE CHART
  // ------------------------------------------------------------

  Widget _buildLineChart(
    dynamic colors,
    List<_ChartPoint> data,
    double maxY,
    double interval,
    double minY, // CAMBIO (UC-304): 0 salvo con fitToData
  ) {
    final last = math.max(1, data.length - 1).toDouble();
    final spots = data.asMap().entries.map((entry) {
      return _swap
          ? FlSpot(entry.value.value, entry.key.toDouble())
          : FlSpot(entry.key.toDouble(), entry.value.value);
    }).toList();

    return LineChart(
      LineChartData(
        minX: 0,
        maxX: _swap ? maxY : last,
        minY: _swap ? 0 : minY,
        maxY: _swap ? last : maxY,
        gridData: _gridData(colors, interval),
        borderData: FlBorderData(show: false),
        titlesData: _titlesData(colors, data, interval),
        lineTouchData: LineTouchData(
          touchTooltipData: LineTouchTooltipData(
            getTooltipColor: (touchedSpot) =>
                tooltipBackgroundColor ?? colors.surface,
            getTooltipItems: (touched) => touched.map((spot) {
              final index = _swap ? spot.y.round() : spot.x.toInt();
              final value = _swap ? spot.x : spot.y;
              if (index < 0 || index >= data.length) return null;
              return LineTooltipItem(
                _tooltipTextFor(value, data[index].time),
                TextStyle(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              );
            }).toList(),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: pointStyle.isCurved && !_swap,
            curveSmoothness: pointStyle.curveSmoothness,
            preventCurveOverShooting: !_swap,
            barWidth: pointStyle.lineWidth,
            isStrokeCapRound: true,
            gradient: LinearGradient(
              colors: [colors.primary, colors.secondary, colors.tertiary],
            ),
            dotData: FlDotData(
              show: pointStyle.showDots,
              getDotPainter: (spot, percent, bar, index) =>
                  FlDotCirclePainter(
                radius: pointStyle.dotRadius,
                color: pointStyle.dotColor ?? colors.primary,
                strokeWidth: 2,
                strokeColor: colors.surface,
              ),
            ),
            belowBarData: BarAreaData(
              show: fill,
              gradient: LinearGradient(
                begin: _swap ? Alignment.centerLeft : Alignment.topCenter,
                end: _swap ? Alignment.centerRight : Alignment.bottomCenter,
                colors: _swap
                    ? [
                        colors.primary.withOpacity(0),
                        colors.primary.withOpacity(0.25),
                      ]
                    : [
                        colors.secondary.withOpacity(0.35),
                        colors.tertiary.withOpacity(0.15),
                        colors.primary.withOpacity(0.05),
                      ],
              ),
            ),
          ),
        ],
      ),
      duration: animationDuration,
      curve: animationCurve,
    );
  }

  // ------------------------------------------------------------
  // BAR CHART
  // ------------------------------------------------------------

  Widget _buildBarChart(
    dynamic colors,
    List<_ChartPoint> data,
    double maxY,
    double interval,
  ) {
    return BarChart(
      BarChartData(
        minY: 0,
        maxY: maxY,
        gridData: _gridData(colors, interval),
        borderData: FlBorderData(show: false),
        titlesData: _titlesData(colors, data, interval),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (group) =>
                tooltipBackgroundColor ?? colors.surface,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              if (groupIndex < 0 || groupIndex >= data.length) return null;
              return BarTooltipItem(
                _tooltipTextFor(rod.toY, data[groupIndex].time),
                TextStyle(
                  color: colors.textPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: 12,
                ),
              );
            },
          ),
        ),
        barGroups: data.asMap().entries.map((entry) {
          return BarChartGroupData(
            x: entry.key,
            barRods: [
              BarChartRodData(
                toY: entry.value.value,
                width: pointStyle.barChartWidth,
                borderRadius: BorderRadius.circular(pointStyle.barBorderRadius),
                gradient: fill
                    ? LinearGradient(
                        begin: Alignment.bottomCenter,
                        end: Alignment.topCenter,
                        colors: [
                          colors.onTertiary,
                          colors.secondary,
                          colors.primary,
                        ],
                      )
                    : null,
                color: fill ? null : Colors.transparent,
                borderSide: fill
                    ? BorderSide.none
                    : BorderSide(color: colors.secondary, width: 2),
              ),
            ],
          );
        }).toList(),
      ),
      duration: animationDuration,
      curve: animationCurve,
    );
  }
}

// ============================================================
// CHART POINT STYLE
// ============================================================

/// Opciones visuales de línea, puntos y barras.
/// Se mantienen los campos y valores predeterminados del widget original.
class ChartPointStyle {
  final bool isCurved;
  final double curveSmoothness;
  final double lineWidth;
  final bool showDots;
  final double dotRadius;
  final Color? dotColor;
  final bool showBelowBarGradient;
  final double barChartWidth;
  final double barBorderRadius;

  const ChartPointStyle({
    this.isCurved = true,
    this.curveSmoothness = 0.3,
    this.lineWidth = 3,
    this.showDots = false,
    this.dotRadius = 4,
    this.dotColor,
    this.showBelowBarGradient = true,
    this.barChartWidth = 16,
    this.barBorderRadius = 6,
  });

  ChartPointStyle copyWith({
    bool? isCurved,
    double? curveSmoothness,
    double? lineWidth,
    bool? showDots,
    double? dotRadius,
    Color? dotColor,
    bool? showBelowBarGradient,
    double? barChartWidth,
    double? barBorderRadius,
  }) {
    return ChartPointStyle(
      isCurved: isCurved ?? this.isCurved,
      curveSmoothness: curveSmoothness ?? this.curveSmoothness,
      lineWidth: lineWidth ?? this.lineWidth,
      showDots: showDots ?? this.showDots,
      dotRadius: dotRadius ?? this.dotRadius,
      dotColor: dotColor ?? this.dotColor,
      showBelowBarGradient:
          showBelowBarGradient ?? this.showBelowBarGradient,
      barChartWidth: barChartWidth ?? this.barChartWidth,
      barBorderRadius: barBorderRadius ?? this.barBorderRadius,
    );
  }
}

class _ChartPoint {
  final double value;
  final dynamic time;

  const _ChartPoint({required this.value, required this.time});
}

// ============================================================
// CUSTOM STATISTICAL CHARTS
// Histogram, regression, Q-Q normality plot and box plot.
// ============================================================

class _ChartColors {
  final Color primary;
  final Color secondary;
  final Color tertiary;
  final Color onTertiary;
  final Color text;
  final Color surface;
  final Color grid;

  const _ChartColors({
    required this.primary,
    required this.secondary,
    required this.tertiary,
    required this.onTertiary,
    required this.text,
    required this.surface,
    required this.grid,
  });

  List<Color> get palette => [
        primary,
        secondary,
        tertiary,
        onTertiary,
        primary.withOpacity(0.68),
        secondary.withOpacity(0.68),
      ];
}

class _StatisticalChartPainter extends CustomPainter {
  final ChartType type;
  final List<double> values;
  final List<Offset> regressionPoints;
  final List<BoxPlotSeries> boxPlots;
  final _ChartColors colors;
  final bool grid;
  final bool fill;
  final int histogramBins;
  final bool histogramShowCurve;
  final bool showStatistics;
  final bool showRegressionLine;
  final bool showNormalityReferenceLine;
  final String? xAxisTitle;
  final String? yAxisTitle;
  final double axisTitleSize;
  final int maxLabels;
  final double boxWidth;
  final double lineWidth;
  final double dotRadius;
  final double progress;
  final bool fitToData; // CAMBIO (UC-304)

  _StatisticalChartPainter({
    required this.type,
    required this.values,
    required this.regressionPoints,
    required this.boxPlots,
    required this.colors,
    required this.grid,
    required this.fill,
    required this.histogramBins,
    required this.histogramShowCurve,
    required this.showStatistics,
    required this.showRegressionLine,
    required this.showNormalityReferenceLine,
    required this.xAxisTitle,
    required this.yAxisTitle,
    required this.axisTitleSize,
    required this.maxLabels,
    required this.boxWidth,
    required this.lineWidth,
    required this.dotRadius,
    required this.progress,
    this.fitToData = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final plot = Rect.fromLTRB(
      46,
      15,
      math.max(47, size.width - 12).toDouble(),
      math.max(16, size.height - 38).toDouble(),
    );
    if (plot.width <= 1 || plot.height <= 1) return;

    switch (type) {
      case ChartType.histogram:
        _paintHistogram(canvas, size, plot);
        break;
      case ChartType.regression:
        _paintRegression(canvas, size, plot);
        break;
      case ChartType.normality:
        _paintNormality(canvas, size, plot);
        break;
      case ChartType.boxPlot:
        _paintBoxPlot(canvas, size, plot);
        break;
      default:
        break;
    }
  }

  // ------------------------- HISTOGRAM -------------------------

  void _paintHistogram(Canvas canvas, Size size, Rect plot) {
    if (values.isEmpty) return;
    var minValue = values.reduce((a, b) => math.min(a, b).toDouble());
    var maxValue = values.reduce((a, b) => math.max(a, b).toDouble());
    if ((maxValue - minValue).abs() < 1e-12) {
      minValue -= 0.5;
      maxValue += 0.5;
    }

    final binsCount = _resolveBinCount(values, minValue, maxValue);
    final binWidth = (maxValue - minValue) / binsCount;
    final counts = List<int>.filled(binsCount, 0);
    for (final value in values) {
      final index = ((value - minValue) / binWidth).floor().clamp(0, binsCount - 1).toInt();
      counts[index]++;
    }

    final maxCount = math.max(1, counts.reduce((a, b) => math.max(a, b).toInt())).toDouble();
    // CAMBIO (UC-304): con fitToData las 4 marcas de frecuencia son enteras.
    final topCount = fitToData
        ? (maxCount / 4).ceil() * 4.0
        : maxCount * 1.12;
    _drawGridAndAxes(
      canvas,
      plot,
      minX: minValue,
      maxX: maxValue,
      minY: 0,
      maxY: topCount,
      xTitle: _axisName(xAxisTitle, 'Valor'),
      yTitle: _axisName(yAxisTitle, 'Frecuencia'),
      // CAMBIO (UC-304): sin repetir etiquetas cuando el rango es pequeño.
      xDecimals: fitToData && maxValue - minValue < 2 ? 2 : null,
    );

    final gap = binsCount > 16 ? 1.0 : 2.0;
    for (var i = 0; i < binsCount; i++) {
      final x0 = _mapX(minValue + i * binWidth, minValue, maxValue, plot);
      final x1 = _mapX(minValue + (i + 1) * binWidth, minValue, maxValue, plot);
      final top = _mapY(counts[i] * progress, 0, topCount, plot);
      final rect = Rect.fromLTRB(
        x0 + gap / 2,
        top,
        math.max(x0 + gap / 2 + 1, x1 - gap / 2).toDouble(),
        plot.bottom,
      );
      final rrect = RRect.fromRectAndCorners(
        rect,
        topLeft: const Radius.circular(4),
        topRight: const Radius.circular(4),
      );
      if (fill) {
        final paint = Paint()
          ..shader = LinearGradient(
            begin: Alignment.bottomCenter,
            end: Alignment.topCenter,
            colors: [colors.onTertiary, colors.secondary, colors.primary],
          ).createShader(rect);
        canvas.drawRRect(rrect, paint);
      } else {
        canvas.drawRRect(
          rrect,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8
            ..color = colors.secondary,
        );
      }
    }

    if (histogramShowCurve) {
      _drawHistogramNormalCurve(
        canvas,
        plot,
        minValue,
        maxValue,
        topCount,
        binWidth,
      );
    }
  }

  int _resolveBinCount(List<double> data, double minValue, double maxValue) {
    if (histogramBins > 0) return histogramBins.clamp(2, 60).toInt();
    if (data.length < 3) return 3;
    final sorted = [...data]..sort();
    final q1 = _percentile(sorted, 0.25);
    final q3 = _percentile(sorted, 0.75);
    final iqr = q3 - q1;
    final width = 2 * iqr / math.pow(data.length, 1 / 3);
    if (width <= 0 || !width.isFinite) {
      return math.sqrt(data.length).round().clamp(3, 30).toInt();
    }
    return ((maxValue - minValue) / width).round().clamp(3, 40).toInt();
  }

  void _drawHistogramNormalCurve(
    Canvas canvas,
    Rect plot,
    double minValue,
    double maxValue,
    double maxY,
    double binWidth,
  ) {
    if (values.length < 2) return;
    final mean = values.reduce((a, b) => a + b) / values.length;
    final variance = values
            .map((v) => math.pow(v - mean, 2).toDouble())
            .reduce((a, b) => a + b) /
        values.length;
    final standardDeviation = math.sqrt(variance);
    if (standardDeviation <= 0 || !standardDeviation.isFinite) return;

    final path = Path();
    const samples = 100;
    for (var i = 0; i <= samples; i++) {
      final x = minValue + (maxValue - minValue) * i / samples;
      final z = (x - mean) / standardDeviation;
      final density = math.exp(-0.5 * z * z) /
          (standardDeviation * math.sqrt(2 * math.pi));
      final expectedFrequency = density * values.length * binWidth * progress;
      final point = Offset(
        _mapX(x, minValue, maxValue, plot),
        _mapY(expectedFrequency, 0, maxY, plot),
      );
      if (i == 0) {
        path.moveTo(point.dx, point.dy);
      } else {
        path.lineTo(point.dx, point.dy);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = lineWidth.clamp(1.0, 5.0).toDouble()
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          colors: [colors.secondary, colors.primary],
        ).createShader(plot),
    );
  }

  // ---------------------- LINEAR REGRESSION --------------------

  void _paintRegression(Canvas canvas, Size size, Rect plot) {
    if (regressionPoints.length < 2) return;
    final model = _linearModel(regressionPoints);
    final xs = regressionPoints.map((point) => point.dx).toList();
    final ys = regressionPoints.map((point) => point.dy).toList();
    final xRange = _paddedRange(xs);
    final yRange = _paddedRange(ys);

    _drawGridAndAxes(
      canvas,
      plot,
      minX: xRange.$1,
      maxX: xRange.$2,
      minY: yRange.$1,
      maxY: yRange.$2,
      xTitle: _axisName(xAxisTitle, 'X'),
      yTitle: _axisName(yAxisTitle, 'Y'),
    );

    if (showRegressionLine) {
      final y1 = model.$1 * xRange.$1 + model.$2;
      final y2 = model.$1 * xRange.$2 + model.$2;
      final path = Path()
        ..moveTo(
          _mapX(xRange.$1, xRange.$1, xRange.$2, plot),
          _mapY(y1, yRange.$1, yRange.$2, plot),
        )
        ..lineTo(
          _mapX(xRange.$2, xRange.$1, xRange.$2, plot),
          _mapY(y2, yRange.$1, yRange.$2, plot),
        );
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = lineWidth.clamp(1.0, 5.0).toDouble()
          ..strokeCap = StrokeCap.round
          ..shader = LinearGradient(
            colors: [colors.secondary, colors.primary],
          ).createShader(plot),
      );
    }

    final pointPaint = Paint()..color = colors.primary;
    for (final point in regressionPoints) {
      final mapped = Offset(
        _mapX(point.dx, xRange.$1, xRange.$2, plot),
        _mapY(point.dy, yRange.$1, yRange.$2, plot),
      );
      canvas.drawCircle(mapped, dotRadius.clamp(2.0, 7.0).toDouble() * progress, pointPaint);
      canvas.drawCircle(
        mapped,
        (dotRadius.clamp(2.0, 7.0).toDouble() + 1.5) * progress,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = colors.surface,
      );
    }

    if (showStatistics) {
      _drawText(
        canvas,
        'y = ${model.$1.toStringAsFixed(3)}x ${model.$2 < 0 ? '-' : '+'} ${model.$2.abs().toStringAsFixed(3)}   R² = ${model.$3.toStringAsFixed(3)}',
        Offset(plot.left + 5, plot.top + 3),
        TextStyle(
          color: colors.text,
          fontSize: (axisTitleSize - 1).clamp(8, 11).toDouble(),
          fontWeight: FontWeight.w600,
          backgroundColor: colors.surface.withOpacity(0.72),
        ),
        align: TextAlign.left,
        maxWidth: plot.width - 10,
      );
    }
  }

  /// Returns (slope, intercept, rSquared).
  (double, double, double) _linearModel(List<Offset> points) {
    final n = points.length.toDouble();
    final meanX = points.fold<double>(0, (sum, p) => sum + p.dx) / n;
    final meanY = points.fold<double>(0, (sum, p) => sum + p.dy) / n;
    var numerator = 0.0;
    var denominator = 0.0;
    for (final point in points) {
      numerator += (point.dx - meanX) * (point.dy - meanY);
      denominator += math.pow(point.dx - meanX, 2).toDouble();
    }
    final slope = denominator == 0 ? 0.0 : numerator / denominator;
    final intercept = meanY - slope * meanX;
    final total = points.fold<double>(
      0,
      (sum, p) => sum + math.pow(p.dy - meanY, 2).toDouble(),
    );
    final residual = points.fold<double>(
      0,
      (sum, p) => sum + math.pow(p.dy - (slope * p.dx + intercept), 2).toDouble(),
    );
    final rSquared = total == 0 ? 1.0 : 1 - residual / total;
    return (slope, intercept, rSquared);
  }

  // ------------------------- NORMALITY Q-Q ---------------------

  void _paintNormality(Canvas canvas, Size size, Rect plot) {
    if (values.length < 3) return;
    final sorted = [...values]..sort();
    final mean = sorted.reduce((a, b) => a + b) / sorted.length;
    final variance = sorted
            .map((v) => math.pow(v - mean, 2).toDouble())
            .reduce((a, b) => a + b) /
        sorted.length;
    final sd = math.sqrt(variance);
    if (sd == 0 || !sd.isFinite) return;

    final theoretical = <double>[];
    for (var i = 0; i < sorted.length; i++) {
      final probability = (i + 0.5) / sorted.length;
      theoretical.add(_inverseNormalCdf(probability));
    }

    final xRange = _paddedRange(theoretical);
    final yRange = _paddedRange(sorted);
    _drawGridAndAxes(
      canvas,
      plot,
      minX: xRange.$1,
      maxX: xRange.$2,
      minY: yRange.$1,
      maxY: yRange.$2,
      xTitle: _axisName(xAxisTitle, 'Cuantiles teóricos'),
      yTitle: _axisName(yAxisTitle, 'Cuantiles observados'),
    );

    if (showNormalityReferenceLine) {
      final y1 = mean + sd * xRange.$1;
      final y2 = mean + sd * xRange.$2;
      canvas.drawLine(
        Offset(
          _mapX(xRange.$1, xRange.$1, xRange.$2, plot),
          _mapY(y1, yRange.$1, yRange.$2, plot),
        ),
        Offset(
          _mapX(xRange.$2, xRange.$1, xRange.$2, plot),
          _mapY(y2, yRange.$1, yRange.$2, plot),
        ),
        Paint()
          ..color = colors.secondary
          ..strokeWidth = lineWidth.clamp(1.0, 4.0).toDouble()
          ..strokeCap = StrokeCap.round,
      );
    }

    for (var i = 0; i < sorted.length; i++) {
      final point = Offset(
        _mapX(theoretical[i], xRange.$1, xRange.$2, plot),
        _mapY(sorted[i], yRange.$1, yRange.$2, plot),
      );
      canvas.drawCircle(
        point,
        dotRadius.clamp(2.0, 6.0).toDouble() * progress,
        Paint()..color = colors.primary,
      );
    }

    if (showStatistics) {
      _drawText(
        canvas,
        'n = ${sorted.length}   μ = ${mean.toStringAsFixed(2)}   σ = ${sd.toStringAsFixed(2)}',
        Offset(plot.left + 5, plot.top + 3),
        TextStyle(
          color: colors.text,
          fontSize: (axisTitleSize - 1).clamp(8, 11).toDouble(),
          fontWeight: FontWeight.w600,
          backgroundColor: colors.surface.withOpacity(0.72),
        ),
        align: TextAlign.left,
        maxWidth: plot.width - 10,
      );
    }
  }

  /// Aproximación de Acklam para la inversa de la CDF normal estándar.
  double _inverseNormalCdf(double p) {
    const a1 = -3.969683028665376e+01;
    const a2 = 2.209460984245205e+02;
    const a3 = -2.759285104469687e+02;
    const a4 = 1.383577518672690e+02;
    const a5 = -3.066479806614716e+01;
    const a6 = 2.506628277459239e+00;
    const b1 = -5.447609879822406e+01;
    const b2 = 1.615858368580409e+02;
    const b3 = -1.556989798598866e+02;
    const b4 = 6.680131188771972e+01;
    const b5 = -1.328068155288572e+01;
    const c1 = -7.784894002430293e-03;
    const c2 = -3.223964580411365e-01;
    const c3 = -2.400758277161838e+00;
    const c4 = -2.549732539343734e+00;
    const c5 = 4.374664141464968e+00;
    const c6 = 2.938163982698783e+00;
    const d1 = 7.784695709041462e-03;
    const d2 = 3.224671290700398e-01;
    const d3 = 2.445134137142996e+00;
    const d4 = 3.754408661907416e+00;
    const low = 0.02425;
    const high = 1 - low;

    if (p <= 0) return double.negativeInfinity;
    if (p >= 1) return double.infinity;

    if (p < low) {
      final q = math.sqrt(-2 * math.log(p));
      return (((((c1 * q + c2) * q + c3) * q + c4) * q + c5) * q + c6) /
          ((((d1 * q + d2) * q + d3) * q + d4) * q + 1);
    }
    if (p > high) {
      final q = math.sqrt(-2 * math.log(1 - p));
      return -(((((c1 * q + c2) * q + c3) * q + c4) * q + c5) * q + c6) /
          ((((d1 * q + d2) * q + d3) * q + d4) * q + 1);
    }
    final q = p - 0.5;
    final r = q * q;
    return (((((a1 * r + a2) * r + a3) * r + a4) * r + a5) * r + a6) * q /
        (((((b1 * r + b2) * r + b3) * r + b4) * r + b5) * r + 1);
  }

  // ---------------------------- BOX PLOT -----------------------

  void _paintBoxPlot(Canvas canvas, Size size, Rect plot) {
    final summaries = boxPlots
        .map((group) => _summarizeBox(group))
        .whereType<_BoxSummary>()
        .toList();
    if (summaries.isEmpty) return;

    final allValues = summaries.expand((s) => s.allValues).toList();
    final range = _paddedRange(allValues);
    _drawGridAndAxes(
      canvas,
      plot,
      minX: 0,
      maxX: 1,
      minY: range.$1,
      maxY: range.$2,
      xTitle: _axisName(xAxisTitle, 'Grupo'),
      yTitle: _axisName(yAxisTitle, 'Valor'),
      drawXLabels: false,
    );

    final groupWidth = plot.width / summaries.length;
    for (var i = 0; i < summaries.length; i++) {
      final summary = summaries[i];
      final centerX = plot.left + groupWidth * (i + 0.5);
      final width = math.min(boxWidth, groupWidth * 0.58).clamp(8.0, 44.0).toDouble();
      final boxRect = Rect.fromLTRB(
        centerX - width / 2,
        _mapY(summary.q3, range.$1, range.$2, plot),
        centerX + width / 2,
        _mapY(summary.q1, range.$1, range.$2, plot),
      );
      final color = summary.color ?? colors.palette[i % colors.palette.length];
      final whiskerPaint = Paint()
        ..color = color
        ..strokeWidth = 1.7;

      final topWhisker = _mapY(summary.whiskerHigh, range.$1, range.$2, plot);
      final q3Y = _mapY(summary.q3, range.$1, range.$2, plot);
      final q1Y = _mapY(summary.q1, range.$1, range.$2, plot);
      final bottomWhisker = _mapY(summary.whiskerLow, range.$1, range.$2, plot);

      canvas.drawLine(Offset(centerX, topWhisker), Offset(centerX, q3Y), whiskerPaint);
      canvas.drawLine(Offset(centerX, q1Y), Offset(centerX, bottomWhisker), whiskerPaint);
      canvas.drawLine(
        Offset(centerX - width * 0.28, topWhisker),
        Offset(centerX + width * 0.28, topWhisker),
        whiskerPaint,
      );
      canvas.drawLine(
        Offset(centerX - width * 0.28, bottomWhisker),
        Offset(centerX + width * 0.28, bottomWhisker),
        whiskerPaint,
      );

      final animatedRect = Rect.fromLTRB(
        boxRect.left,
        q1Y - (q1Y - q3Y) * progress,
        boxRect.right,
        q1Y,
      );
      final rrect = RRect.fromRectAndRadius(
        animatedRect,
        const Radius.circular(5),
      );
      if (fill) {
        canvas.drawRRect(
          rrect,
          Paint()..color = color.withOpacity(0.20),
        );
      }
      canvas.drawRRect(
        rrect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = color,
      );

      final medianY = _mapY(summary.median, range.$1, range.$2, plot);
      canvas.drawLine(
        Offset(boxRect.left, medianY),
        Offset(boxRect.right, medianY),
        Paint()
          ..color = color
          ..strokeWidth = 2.5,
      );

      for (final outlier in summary.outliers) {
        canvas.drawCircle(
          Offset(centerX, _mapY(outlier, range.$1, range.$2, plot)),
          3.0 * progress,
          Paint()..color = color,
        );
      }

      final safeMaxLabels = math.max(1, maxLabels);
      if (summaries.length <= safeMaxLabels ||
          i == 0 ||
          i == summaries.length - 1 ||
          i % math.max(1, (summaries.length / safeMaxLabels).ceil()) == 0) {
        _drawText(
          canvas,
          summary.label,
          Offset(centerX, plot.bottom + 6),
          TextStyle(
            color: colors.text.withOpacity(0.75),
            fontSize: (axisTitleSize - 1).clamp(8, 11).toDouble(),
          ),
          align: TextAlign.center,
          maxWidth: groupWidth,
        );
      }
    }
  }

  _BoxSummary? _summarizeBox(BoxPlotSeries group) {
    final sorted = group.values
        .map((value) => value.toDouble())
        .where((value) => value.isFinite)
        .toList()
      ..sort();
    if (sorted.isEmpty) return null;
    final q1 = _percentile(sorted, 0.25);
    final median = _percentile(sorted, 0.5);
    final q3 = _percentile(sorted, 0.75);
    final iqr = q3 - q1;
    final lowerFence = q1 - 1.5 * iqr;
    final upperFence = q3 + 1.5 * iqr;
    final inliers = sorted.where((v) => v >= lowerFence && v <= upperFence).toList();
    final outliers = sorted.where((v) => v < lowerFence || v > upperFence).toList();
    return _BoxSummary(
      label: group.label,
      q1: q1,
      median: median,
      q3: q3,
      whiskerLow: inliers.first,
      whiskerHigh: inliers.last,
      outliers: outliers,
      allValues: sorted,
      color: group.color,
    );
  }

  // ------------------------- SHARED DRAWING --------------------

  void _drawGridAndAxes(
    Canvas canvas,
    Rect plot, {
    required double minX,
    required double maxX,
    required double minY,
    required double maxY,
    required String xTitle,
    required String yTitle,
    bool drawXLabels = true,
    int? xDecimals, // CAMBIO (UC-304)
  }) {
    final yTicks = 4;
    final xTicks = 4;
    final gridPaint = Paint()
      ..color = colors.grid
      ..strokeWidth = 0.8;
    final axisStyle = TextStyle(
      color: colors.text.withOpacity(0.75),
      fontSize: axisTitleSize.clamp(8, 12).toDouble(),
    );

    if (grid) {
      for (var i = 0; i <= yTicks; i++) {
        final y = plot.bottom - plot.height * i / yTicks;
        _drawDashedLine(canvas, Offset(plot.left, y), Offset(plot.right, y), gridPaint);
      }
      for (var i = 0; i <= xTicks; i++) {
        final x = plot.left + plot.width * i / xTicks;
        _drawDashedLine(canvas, Offset(x, plot.top), Offset(x, plot.bottom), gridPaint);
      }
    }

    for (var i = 0; i <= yTicks; i++) {
      final value = minY + (maxY - minY) * i / yTicks;
      final y = plot.bottom - plot.height * i / yTicks - 7;
      _drawText(
        canvas,
        _formatAxis(value),
        Offset(plot.left - 7, y),
        axisStyle,
        align: TextAlign.right,
        maxWidth: plot.left - 7,
      );
    }

    if (drawXLabels) {
      for (var i = 0; i <= xTicks; i++) {
        final value = minX + (maxX - minX) * i / xTicks;
        final x = plot.left + plot.width * i / xTicks;
        _drawText(
          canvas,
          xDecimals == null
              ? _formatAxis(value)
              : value.toStringAsFixed(xDecimals),
          Offset(x, plot.bottom + 5),
          axisStyle,
          align: TextAlign.center,
          maxWidth: 52,
        );
      }
    }

    if (xTitle.isNotEmpty) {
      _drawText(
        canvas,
        xTitle,
        Offset(plot.center.dx, plot.bottom + 23),
        TextStyle(
          color: colors.text.withOpacity(0.65),
          fontSize: axisTitleSize,
          fontWeight: FontWeight.w600,
        ),
        align: TextAlign.center,
        maxWidth: plot.width,
      );
    }
    if (yTitle.isNotEmpty) {
      canvas.save();
      canvas.translate(10, plot.center.dy);
      canvas.rotate(-math.pi / 2);
      _drawText(
        canvas,
        yTitle,
        Offset.zero,
        TextStyle(
          color: colors.text.withOpacity(0.65),
          fontSize: axisTitleSize,
          fontWeight: FontWeight.w600,
        ),
        align: TextAlign.center,
        maxWidth: plot.height,
      );
      canvas.restore();
    }
  }

  String _axisName(String? custom, String fallback) {
    if (custom == null) return fallback;
    return custom.trim();
  }

  String _formatAxis(double value) {
    if (!value.isFinite) return '';
    // CAMBIO (UC-204): miles de pasos o calorías se escriben completos, no en
    // notación científica.
    if (value.abs() >= 100000 || value.abs() < 0.01 && value != 0) {
      return value.toStringAsExponential(1);
    }
    if ((value - value.round()).abs() < 0.0001) return value.toStringAsFixed(0);
    return value.toStringAsFixed(1);
  }

  void _drawText(
    Canvas canvas,
    String text,
    Offset position,
    TextStyle style, {
    TextAlign align = TextAlign.left,
    double maxWidth = 180,
  }) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textAlign: align,
      maxLines: 1,
      ellipsis: '…',
    )..layout(maxWidth: math.max(1, maxWidth).toDouble());
    final dx = align == TextAlign.center
        ? position.dx - painter.width / 2
        : align == TextAlign.right
            ? position.dx - painter.width
            : position.dx;
    painter.paint(canvas, Offset(dx, position.dy));
  }

  void _drawDashedLine(Canvas canvas, Offset start, Offset end, Paint paint) {
    final path = Path()..moveTo(start.dx, start.dy);
    final dx = end.dx - start.dx;
    final dy = end.dy - start.dy;
    final length = math.sqrt(dx * dx + dy * dy);
    if (length == 0) return;
    const dash = 4.0;
    const gap = 4.0;
    var distance = 0.0;
    while (distance < length) {
      final next = math.min(distance + dash, length).toDouble();
      path.lineTo(
        start.dx + dx * next / length,
        start.dy + dy * next / length,
      );
      distance = next + gap;
      if (distance < length) {
        path.moveTo(
          start.dx + dx * distance / length,
          start.dy + dy * distance / length,
        );
      }
    }
    canvas.drawPath(path, paint);
  }

  double _mapX(double value, double min, double max, Rect plot) {
    if ((max - min).abs() < 1e-12) return plot.center.dx;
    return plot.left + (value - min) / (max - min) * plot.width;
  }

  double _mapY(double value, double min, double max, Rect plot) {
    if ((max - min).abs() < 1e-12) return plot.center.dy;
    return plot.bottom - (value - min) / (max - min) * plot.height;
  }

  (double, double) _paddedRange(List<double> data) {
    if (data.isEmpty) return (0, 1);
    var minValue = data.reduce((a, b) => math.min(a, b).toDouble());
    var maxValue = data.reduce((a, b) => math.max(a, b).toDouble());
    var range = maxValue - minValue;
    if (range.abs() < 1e-12) {
      final padding = math.max(1.0, minValue.abs() * 0.1).toDouble();
      minValue -= padding;
      maxValue += padding;
    } else {
      final padding = range * 0.08;
      minValue -= padding;
      maxValue += padding;
    }
    return (minValue, maxValue);
  }

  double _percentile(List<double> sorted, double p) {
    if (sorted.length == 1) return sorted.first;
    final position = (sorted.length - 1) * p;
    final lower = position.floor();
    final upper = position.ceil();
    final fraction = position - lower;
    return sorted[lower] * (1 - fraction) + sorted[upper] * fraction;
  }

  @override
  bool shouldRepaint(covariant _StatisticalChartPainter oldDelegate) {
    return oldDelegate.progress != progress ||
        oldDelegate.type != type ||
        oldDelegate.values != values ||
        oldDelegate.regressionPoints != regressionPoints ||
        oldDelegate.boxPlots != boxPlots ||
        oldDelegate.grid != grid ||
        oldDelegate.fill != fill ||
        oldDelegate.histogramBins != histogramBins ||
        oldDelegate.histogramShowCurve != histogramShowCurve ||
        oldDelegate.showStatistics != showStatistics ||
        oldDelegate.showRegressionLine != showRegressionLine ||
        oldDelegate.showNormalityReferenceLine != showNormalityReferenceLine ||
        oldDelegate.colors.primary != colors.primary ||
        oldDelegate.colors.secondary != colors.secondary ||
        oldDelegate.colors.tertiary != colors.tertiary ||
        oldDelegate.colors.text != colors.text ||
        oldDelegate.colors.grid != colors.grid;
  }
}

class _BoxSummary {
  final String label;
  final double q1;
  final double median;
  final double q3;
  final double whiskerLow;
  final double whiskerHigh;
  final List<double> outliers;
  final List<double> allValues;
  final Color? color;

  const _BoxSummary({
    required this.label,
    required this.q1,
    required this.median,
    required this.q3,
    required this.whiskerLow,
    required this.whiskerHigh,
    required this.outliers,
    required this.allValues,
    required this.color,
  });
}








// import 'dart:math';

// import 'package:flutter/material.dart';
// import 'package:fl_chart/fl_chart.dart';

// import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
// import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
// import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';

// enum ChartType { line, bar }

// // ============================================================
// // MAIN WIDGET: CustomDataChart
// // ============================================================

// class CustomDataChart extends StatelessWidget {
//   final List<num> values;
//   final List<dynamic>? times;
//   final ChartType type;
//   final double height;

//   /// Ancho fijo opcional de toda la gráfica.
//   /// Si es null, se adapta al espacio disponible.
//   final double? width;

//   /// Ancho utilizado cuando el padre no proporciona
//   /// restricciones horizontales finitas.
//   ///
//   /// Es útil cuando el gráfico está dentro de un Row
//   /// o de un scroll horizontal.
//   final double unboundedWidth;

//   /// Duración de las animaciones del gráfico.
//   final Duration animationDuration;

//   /// Curva utilizada en las animaciones.
//   final Curve animationCurve;

//   // TITLE
//   final String? title;
//   final double? titleSize;

//   final String? valueData;
//   final double? valueDataSize;

//   // AXIS TITLES
//   final String? xAxisTitle;
//   final String? yAxisTitle;
//   final double? axisTitleSize;

//   // GRID
//   final bool grid;
//   final Color? gridColor;

//   // FILL
//   final bool fill;

//   // SWAP
//   final bool inverted;

//   // TOOLTIP
//   final String Function(num value, dynamic time)? tooltipLabelBuilder;
//   final Color? tooltipBackgroundColor;

//   // DATA
//   final int maxPoints;
//   final int maxLabels;

//   // STYLE
//   final ChartPointStyle pointStyle;

//   const CustomDataChart({
//     super.key,
//     required this.values,
//     this.times,
//     this.type = ChartType.line,
//     this.height = 150,
//     this.width,
//     this.unboundedWidth = 320,
//     this.animationDuration = const Duration(milliseconds: 600),
//     this.animationCurve = Curves.easeInOutCubic,
//     this.title,
//     this.titleSize,
//     this.valueData,
//     this.valueDataSize,
//     this.xAxisTitle,
//     this.yAxisTitle,
//     this.axisTitleSize = 12,
//     this.grid = true,
//     this.gridColor,
//     this.fill = true,
//     this.inverted = false,
//     this.tooltipLabelBuilder,
//     this.tooltipBackgroundColor,
//     this.maxPoints = 15,
//     this.maxLabels = 10,
//     this.pointStyle = const ChartPointStyle(),
//   });

//   /// Solo la gráfica de línea intercambia los ejes.
//   bool get _swap => inverted && type == ChartType.line;

//   // ============================================================
//   // BUILD
//   // ============================================================

//   @override
//   Widget build(BuildContext context) {
//     final colors = context.colors;

//     return LayoutBuilder(
//       builder: (context, constraints) {
//         final screenWidth = MediaQuery.sizeOf(context).width;

//         // ------------------------------------------------------
//         // RESPONSIVE WIDTH
//         // ------------------------------------------------------

//         double chartWidth;

//         if (width != null) {
//           chartWidth = width!;
//         } else if (constraints.hasBoundedWidth) {
//           chartWidth = constraints.maxWidth;
//         } else {
//           chartWidth = min(unboundedWidth, screenWidth);
//         }

//         // Evitar anchos infinitos o negativos.
//         if (!chartWidth.isFinite || chartWidth < 0) {
//           chartWidth = min(unboundedWidth, screenWidth);
//         }

//         // Si el padre tiene un ancho limitado, respetarlo.
//         if (constraints.hasBoundedWidth) {
//           chartWidth = min(chartWidth, constraints.maxWidth);
//         }

//         // ------------------------------------------------------
//         // CLEAN DATA
//         // ------------------------------------------------------

//         final rawData = <_ChartPoint>[];

//         for (int i = 0; i < values.length; i++) {
//           final value = values[i].toDouble();

//           if (!value.isFinite) continue;

//           rawData.add(
//             _ChartPoint(
//               value: value,
//               time: times != null && i < times!.length
//                   ? times![i]
//                   : i,
//             ),
//           );
//         }

//         // ------------------------------------------------------
//         // EMPTY STATE
//         // ------------------------------------------------------

//         if (rawData.isEmpty) {
//           return SizedBox(
//             width: chartWidth,
//             height: height,
//             child: Center(
//               child: Text(
//                 'Sin datos',
//                 style: TextStyle(
//                   color: colors.textPrimary,
//                 ),
//               ),
//             ),
//           );
//         }

//         // ------------------------------------------------------
//         // PROCESS DATA
//         // ------------------------------------------------------

//         final validData = _downsample(rawData, maxPoints);

//         final maxValue = validData
//             .map((p) => p.value)
//             .reduce(max);

//         final maxY = maxValue <= 0 ? 1.0 : maxValue;

//         final interval = _calculateNiceInterval(maxY);

//         // ------------------------------------------------------
//         // CHART
//         // ------------------------------------------------------

//         final chart = type == ChartType.line
//             ? _buildLineChart(
//                 colors,
//                 validData,
//                 maxY,
//                 interval,
//               )
//             : _buildBarChart(
//                 colors,
//                 validData,
//                 maxY,
//                 interval,
//               );

//         // ------------------------------------------------------
//         // CONTENT
//         // ------------------------------------------------------

//         return SizedBox(
//           width: chartWidth,
//           child: Column(
//             mainAxisSize: MainAxisSize.min,
//             crossAxisAlignment: CrossAxisAlignment.start,
//             children: [
//               if (title != null || valueData != null)
//                 _buildHeader(context),

//               SizedBox(
//                 width: chartWidth,
//                 height: height,
//                 child: chart,
//               ),
//             ],
//           ),
//         );
//       },
//     );
//   }

//   // ============================================================
//   // HEADER
//   // ============================================================

//   Widget _buildHeader(BuildContext context) {
//     final colors = context.colors;
//     final spacing = context.spacing;
//     final fontSize = context.fontsSize;

//     final titleText = title?.trim();
//     final valueText = valueData?.trim();

//     final hasTitle = titleText != null && titleText.isNotEmpty;
//     final hasValue = valueText != null && valueText.isNotEmpty;

//     if (!hasTitle && !hasValue) {
//       return const SizedBox();
//     }

//     return Padding(
//       padding: EdgeInsets.only(
//         bottom: spacing.lg,
//       ),
//       child: Row(
//         mainAxisSize: MainAxisSize.max,
//         crossAxisAlignment: CrossAxisAlignment.center,
//         children: [
//           if (hasTitle)
//             Expanded(
//               child: CustomTextWidget(
//                 label: titleText!,
//                 textAlign: TextAlign.left,
//                 color: colors.textPrimary,
//                 fontWeight: FontWeight.w700,
//                 fontSize: titleSize ?? fontSize.body,
//               ),
//             ),

//           if (!hasTitle && hasValue)
//             const Spacer(),

//           if (hasValue) ...[
//             if (hasTitle)
//               SizedBox(width: spacing.md),

//             Container(
//               padding: EdgeInsets.symmetric(
//                 horizontal: spacing.md,
//                 vertical: spacing.xs,
//               ),
//               decoration: BoxDecoration(
//                 color: colors.primary.withValues(alpha: 0.12),
//                 borderRadius: BorderRadius.circular(20),
//               ),
//               child: CustomTextWidget(
//                 label: valueText!,
//                 color: colors.secondary,
//                 fontWeight: FontWeight.w700,
//                 fontSize: valueDataSize ?? fontSize.body,
//               ),
//             ),
//           ],
//         ],
//       ),
//     );
//   }

//   // ============================================================
//   // GRID
//   // ============================================================

//   Color _gridLineColor(dynamic colors) {
//     return gridColor ??
//         colors.textPrimary.withValues(alpha: 0.2);
//   }

//   FlGridData _gridData(dynamic colors, double interval) {
//     final lineColor = _gridLineColor(colors);

//     if (_swap) {
//       return FlGridData(
//         show: grid,
//         drawHorizontalLine: false,
//         drawVerticalLine: true,
//         verticalInterval: interval,
//         getDrawingVerticalLine: (v) => FlLine(
//           color: lineColor,
//           strokeWidth: 1,
//           dashArray: [4, 4],
//         ),
//       );
//     }

//     return FlGridData(
//       show: grid,
//       drawHorizontalLine: true,
//       drawVerticalLine: false,
//       horizontalInterval: interval,
//       getDrawingHorizontalLine: (v) => FlLine(
//         color: lineColor,
//         strokeWidth: 1,
//         dashArray: [4, 4],
//       ),
//     );
//   }

//   // ============================================================
//   // AXIS TITLES
//   // ============================================================

//   TextStyle _axisStyle(dynamic colors) {
//     return TextStyle(
//       color: colors.textPrimary.withValues(alpha: 0.75),
//       fontSize: axisTitleSize,
//     );
//   }

//   String? _axisTitleText(String? custom, String fallback) {
//     final text = (custom ?? fallback).trim();

//     return text.isEmpty ? null : text;
//   }

//   Widget? _axisNameWidget(dynamic colors, String? name) {
//     if (name == null) return null;

//     return Text(
//       name,
//       style: TextStyle(
//         color: colors.textPrimary.withValues(alpha: 0.6),
//         fontSize: axisTitleSize ?? 11,
//         fontWeight: FontWeight.w600,
//       ),
//     );
//   }

//   FlTitlesData _titlesData(
//     dynamic colors,
//     List<_ChartPoint> data,
//     double interval,
//   ) {
//     final axisStyle = _axisStyle(colors);

//     final xName = _axisTitleText(
//       xAxisTitle,
//       _swap ? 'Valor' : 'Tiempo',
//     );

//     final yName = _axisTitleText(
//       yAxisTitle,
//       _swap ? 'Tiempo' : 'Valor',
//     );

//     final nameSize = (axisTitleSize ?? 11) + 11;

//     // ----------------------------------------------------------
//     // VALUE AXIS
//     // ----------------------------------------------------------

//     AxisTitles valueAxis({
//       double reserved = 36,
//       String? name,
//     }) {
//       return AxisTitles(
//         axisNameWidget: _axisNameWidget(colors, name),
//         axisNameSize: name == null ? 0 : nameSize,
//         sideTitles: SideTitles(
//           showTitles: true,
//           reservedSize: reserved,
//           interval: interval,
//           getTitlesWidget: (value, meta) {
//             final remainder = value % interval;

//             final isMultiple = remainder < 1e-6 ||
//                 (interval - remainder) < 1e-6;

//             if (!isMultiple) {
//               return const SizedBox.shrink();
//             }

//             return Text(
//               value.toStringAsFixed(0),
//               style: axisStyle,
//             );
//           },
//         ),
//       );
//     }

//     // ----------------------------------------------------------
//     // CATEGORY AXIS
//     // ----------------------------------------------------------

//     AxisTitles categoryAxis({
//       required double reserved,
//       String? name,
//     }) {
//       return AxisTitles(
//         axisNameWidget: _axisNameWidget(colors, name),
//         axisNameSize: name == null ? 0 : nameSize,
//         sideTitles: SideTitles(
//           showTitles: true,
//           reservedSize: reserved,
//           interval: 1,
//           getTitlesWidget: (value, meta) {
//             return _categoryLabel(
//               colors,
//               value.round(),
//               data,
//             );
//           },
//         ),
//       );
//     }

//     const off = AxisTitles(
//       sideTitles: SideTitles(
//         showTitles: false,
//       ),
//     );

//     // ----------------------------------------------------------
//     // NORMAL AXES
//     // ----------------------------------------------------------

//     if (!_swap) {
//       return FlTitlesData(
//         topTitles: off,
//         rightTitles: off,
//         leftTitles: valueAxis(
//           name: yName,
//         ),
//         bottomTitles: categoryAxis(
//           reserved: 28,
//           name: xName,
//         ),
//       );
//     }

//     // ----------------------------------------------------------
//     // SWAPPED AXES
//     // ----------------------------------------------------------

//     return FlTitlesData(
//       topTitles: off,
//       rightTitles: off,
//       leftTitles: categoryAxis(
//         reserved: 44,
//         name: yName,
//       ),
//       bottomTitles: valueAxis(
//         reserved: 28,
//         name: xName,
//       ),
//     );
//   }

//   // ============================================================
//   // DOWNSAMPLING
//   // ============================================================

//   List<_ChartPoint> _downsample(
//     List<_ChartPoint> data,
//     int maxPoints,
//   ) {
//     if (data.length <= maxPoints || maxPoints <= 0) {
//       return data;
//     }

//     final bucketSize = (data.length / maxPoints).ceil();

//     final result = <_ChartPoint>[];

//     for (int i = 0; i < data.length; i += bucketSize) {
//       final end = min(i + bucketSize, data.length);

//       final bucket = data.sublist(i, end);

//       final avgValue = bucket
//               .map((p) => p.value)
//               .reduce((a, b) => a + b) /
//           bucket.length;

//       final representativeTime =
//           bucket[bucket.length ~/ 2].time;

//       result.add(
//         _ChartPoint(
//           value: avgValue,
//           time: representativeTime,
//         ),
//       );
//     }

//     return result;
//   }

//   // ============================================================
//   // NICE INTERVAL
//   // ============================================================

//   double _calculateNiceInterval(
//     double maxY, {
//     int targetSteps = 4,
//   }) {
//     if (maxY <= 0) return 1;

//     final rawStep = maxY / targetSteps;

//     final magnitude = pow(
//       10,
//       (log(rawStep) / ln10).floor(),
//     ).toDouble();

//     final residual = rawStep / magnitude;

//     double niceResidual;

//     if (residual > 5) {
//       niceResidual = 10;
//     } else if (residual > 2) {
//       niceResidual = 5;
//     } else if (residual > 1) {
//       niceResidual = 2;
//     } else {
//       niceResidual = 1;
//     }

//     final interval = niceResidual * magnitude;

//     return interval < 1 ? 1 : interval;
//   }

//   // ============================================================
//   // LABELS
//   // ============================================================

//   String _labelFor(dynamic time) {
//     if (time is DateTime) {
//       return '${time.day}/${time.month}';
//     }

//     if (time is Duration) {
//       final totalSeconds = time.inSeconds;

//       if (totalSeconds < 60) {
//         return '${totalSeconds}s';
//       }

//       final hours = time.inHours;
//       final minutes = time.inMinutes.remainder(60);

//       if (hours > 0) {
//         return '${hours}h${minutes}m';
//       }

//       return '${minutes}m';
//     }

//     return time.toString();
//   }

//   // ============================================================
//   // TOOLTIP
//   // ============================================================

//   String _tooltipTextFor(num value, dynamic time) {
//     if (tooltipLabelBuilder != null) {
//       return tooltipLabelBuilder!(value, time);
//     }

//     return '${value.toStringAsFixed(1)}\n${_labelFor(time)}';
//   }

//   // ============================================================
//   // CATEGORY LABEL
//   // ============================================================

//   Widget _categoryLabel(
//     dynamic colors,
//     int index,
//     List<_ChartPoint> data,
//   ) {
//     if (index < 0 || index >= data.length) {
//       return const SizedBox.shrink();
//     }

//     final labelStep = max(
//       1,
//       (data.length / maxLabels).ceil(),
//     );

//     final isFirst = index == 0;
//     final isLast = index == data.length - 1;

//     if (!isFirst && !isLast && index % labelStep != 0) {
//       return const SizedBox.shrink();
//     }

//     return Padding(
//       padding: _swap
//           ? const EdgeInsets.only(right: 8)
//           : const EdgeInsets.only(top: 10),
//       child: Text(
//         _labelFor(data[index].time),
//         style: _axisStyle(colors),
//       ),
//     );
//   }

//   // ============================================================
//   // LINE CHART
//   // ============================================================

//   Widget _buildLineChart(
//     dynamic colors,
//     List<_ChartPoint> data,
//     double maxY,
//     double interval,
//   ) {
//     final last = max(1, data.length - 1).toDouble();

//     final spots = data.asMap().entries.map((e) {
//       return _swap
//           ? FlSpot(
//               e.value.value,
//               e.key.toDouble(),
//             )
//           : FlSpot(
//               e.key.toDouble(),
//               e.value.value,
//             );
//     }).toList();

//     return LineChart(
//       LineChartData(
//         // AXIS LIMITS
//         minX: 0,
//         maxX: _swap ? maxY : last,
//         minY: 0,
//         maxY: _swap ? last : maxY,

//         // GRID
//         gridData: _gridData(colors, interval),

//         // BORDER
//         borderData: FlBorderData(
//           show: false,
//         ),

//         // TITLES
//         titlesData: _titlesData(
//           colors,
//           data,
//           interval,
//         ),

//         // TOOLTIP
//         lineTouchData: LineTouchData(
//           touchTooltipData: LineTouchTooltipData(
//             getTooltipColor: (touchedSpot) {
//               return tooltipBackgroundColor ?? colors.surface;
//             },
//             getTooltipItems: (touched) {
//               return touched.map((spot) {
//                 final index = _swap
//                     ? spot.y.round()
//                     : spot.x.toInt();

//                 final value = _swap ? spot.x : spot.y;

//                 if (index < 0 || index >= data.length) {
//                   return null;
//                 }

//                 return LineTooltipItem(
//                   _tooltipTextFor(
//                     value,
//                     data[index].time,
//                   ),
//                   TextStyle(
//                     color: colors.textPrimary,
//                     fontWeight: FontWeight.bold,
//                     fontSize: 12,
//                   ),
//                 );
//               }).toList();
//             },
//           ),
//         ),

//         // LINE DATA
//         lineBarsData: [
//           LineChartBarData(
//             spots: spots,

//             // CURVE
//             isCurved: pointStyle.isCurved && !_swap,
//             curveSmoothness: pointStyle.curveSmoothness,
//             preventCurveOverShooting: !_swap,

//             // WIDTH
//             barWidth: pointStyle.lineWidth,
//             isStrokeCapRound: true,

//             // LINE COLOR
//             gradient: LinearGradient(
//               colors: [
//                 colors.primary,
//                 colors.secondary,
//                 colors.tertiary,
//               ],
//             ),

//             // DOTS
//             dotData: FlDotData(
//               show: pointStyle.showDots,
//               getDotPainter: (spot, percent, bar, index) {
//                 return FlDotCirclePainter(
//                   radius: pointStyle.dotRadius,
//                   color: pointStyle.dotColor ?? colors.primary,
//                   strokeWidth: 2,
//                   strokeColor: colors.surface,
//                 );
//               },
//             ),

//             // FILL
//             belowBarData: BarAreaData(
//               show: fill,
//               gradient: LinearGradient(
//                 begin: _swap
//                     ? Alignment.centerLeft
//                     : Alignment.topCenter,
//                 end: _swap
//                     ? Alignment.centerRight
//                     : Alignment.bottomCenter,
//                 colors: _swap
//                     ? [
//                         colors.primary.withValues(alpha: 0.0),
//                         colors.primary.withValues(alpha: 0.25),
//                       ]
//                     : [
//                         colors.secondary.withValues(alpha: 0.35),
//                         colors.tertiary.withValues(alpha: 0.15),
//                         colors.primary.withValues(alpha: 0.05),
//                       ],
//               ),
//             ),
//           ),
//         ],
//       ),

//       // ANIMATION
//       duration: animationDuration,
//       curve: animationCurve,
//     );
//   }

//   // ============================================================
//   // BAR CHART
//   // ============================================================

//   Widget _buildBarChart(
//     dynamic colors,
//     List<_ChartPoint> data,
//     double maxY,
//     double interval,
//   ) {
//     return BarChart(
//       BarChartData(
//         minY: 0,
//         maxY: maxY,

//         // GRID
//         gridData: _gridData(colors, interval),

//         // BORDER
//         borderData: FlBorderData(
//           show: false,
//         ),

//         // TITLES
//         titlesData: _titlesData(
//           colors,
//           data,
//           interval,
//         ),

//         // TOOLTIP
//         barTouchData: BarTouchData(
//           touchTooltipData: BarTouchTooltipData(
//             getTooltipColor: (group) {
//               return tooltipBackgroundColor ?? colors.surface;
//             },
//             getTooltipItem: (
//               group,
//               groupIndex,
//               rod,
//               rodIndex,
//             ) {
//               if (groupIndex < 0 || groupIndex >= data.length) {
//                 return null;
//               }

//               return BarTooltipItem(
//                 _tooltipTextFor(
//                   rod.toY,
//                   data[groupIndex].time,
//                 ),
//                 TextStyle(
//                   color: colors.textPrimary,
//                   fontWeight: FontWeight.bold,
//                   fontSize: 12,
//                 ),
//               );
//             },
//           ),
//         ),

//         // BAR GROUPS
//         barGroups: data.asMap().entries.map((entry) {
//           return BarChartGroupData(
//             x: entry.key,
//             barRods: [
//               BarChartRodData(
//                 toY: entry.value.value,
//                 width: pointStyle.barChartWidth,
//                 borderRadius: BorderRadius.circular(
//                   pointStyle.barBorderRadius,
//                 ),

//                 // FILL
//                 gradient: fill
//                     ? LinearGradient(
//                         begin: Alignment.bottomCenter,
//                         end: Alignment.topCenter,
//                         colors: [
//                           colors.onTertiary,
//                           colors.secondary,
//                           colors.primary,
//                         ],
//                       )
//                     : null,

//                 // TRANSPARENT WHEN FILL IS FALSE
//                 color: fill ? null : Colors.transparent,

//                 // OUTLINE
//                 borderSide: fill
//                     ? BorderSide.none
//                     : BorderSide(
//                         color: colors.secondary,
//                         width: 2,
//                       ),
//               ),
//             ],
//           );
//         }).toList(),
//       ),

//       // ANIMATION
//       duration: animationDuration,
//       curve: animationCurve,
//     );
//   }
// }

// // ============================================================
// // CHART POINT STYLE
// // ============================================================

// /// Configuración visual de los puntos de la línea
// /// y de las barras.

// class ChartPointStyle {
//   // LINE

//   /// Curva o línea recta.
//   final bool isCurved;

//   /// Suavidad de la curva.
//   final double curveSmoothness;

//   /// Grosor de la línea.
//   final double lineWidth;

//   /// Mostrar puntos sobre la línea.
//   final bool showDots;

//   /// Radio de los puntos.
//   final double dotRadius;

//   /// Color de los puntos.
//   final Color? dotColor;

//   /// Configuración de relleno inferior.
//   final bool showBelowBarGradient;

//   // BARS

//   /// Ancho de cada barra.
//   final double barChartWidth;

//   /// Radio de las esquinas de las barras.
//   final double barBorderRadius;

//   const ChartPointStyle({
//     this.isCurved = true,
//     this.curveSmoothness = 0.3,
//     this.lineWidth = 3,
//     this.showDots = false,
//     this.dotRadius = 4,
//     this.dotColor,
//     this.showBelowBarGradient = true,
//     this.barChartWidth = 16,
//     this.barBorderRadius = 6,
//   });

//   /// Copia modificando únicamente los valores indicados.
//   ChartPointStyle copyWith({
//     bool? isCurved,
//     double? curveSmoothness,
//     double? lineWidth,
//     bool? showDots,
//     double? dotRadius,
//     Color? dotColor,
//     bool? showBelowBarGradient,
//     double? barChartWidth,
//     double? barBorderRadius,
//   }) {
//     return ChartPointStyle(
//       isCurved: isCurved ?? this.isCurved,
//       curveSmoothness: curveSmoothness ?? this.curveSmoothness,
//       lineWidth: lineWidth ?? this.lineWidth,
//       showDots: showDots ?? this.showDots,
//       dotRadius: dotRadius ?? this.dotRadius,
//       dotColor: dotColor ?? this.dotColor,
//       showBelowBarGradient:
//           showBelowBarGradient ?? this.showBelowBarGradient,
//       barChartWidth: barChartWidth ?? this.barChartWidth,
//       barBorderRadius: barBorderRadius ?? this.barBorderRadius,
//     );
//   }
// }

// // ============================================================
// // INTERNAL DATA MODEL
// // ============================================================

// class _ChartPoint {
//   final double value;
//   final dynamic time;

//   const _ChartPoint({
//     required this.value,
//     required this.time,
//   });
// }
