import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';

// UC-303 · GRÁFICAS DE COMPARACIÓN (archivo nuevo)
//
// Se crean aquí y no en graphs.dart porque CustomDataChart solo dibuja UNA
// serie por gráfica y tiene muchos usos; modificarlo arriesgaría esas
// pantallas. Estos widgets no dependen de modelos de dominio: reciben datos
// primitivos y solo usan los colores del tema.
//
// Colores: "anterior" = colors.low (azul) y "reciente" = colors.warning
// (ámbar). Azul/ámbar se distinguen bien en ambos temas y con daltonismo, y
// ninguno sugiere "bueno/malo".

/// Una categoría del gráfico agrupado: dos barras, anterior vs reciente.
class ComparisonBarGroup {
  const ComparisonBarGroup({
    required this.label,
    required this.previousValue,
    required this.currentValue,
  });

  final String label;
  final double previousValue;
  final double currentValue;
}

/// Una barra del gráfico de variación porcentual.
class PercentChangeBar {
  const PercentChangeBar({required this.label, required this.percentage});

  final String label;
  final double percentage;
}

/// Barras agrupadas: por cada categoría, el valor del registro anterior junto
/// al del reciente. Pensado para métricas con la misma unidad (p. ej. kg).
class ComparisonBarChart extends StatelessWidget {
  const ComparisonBarChart({
    super.key,
    required this.groups,
    required this.previousLabel,
    required this.currentLabel,
    this.unit = '',
    this.decimals = 1,
    this.height = 220,
  });

  final List<ComparisonBarGroup> groups;
  final String previousLabel;
  final String currentLabel;
  final String unit;
  final int decimals;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (groups.isEmpty) return const SizedBox.shrink();

    final colors = context.colors;
    final spacing = context.spacing;
    final previousColor = colors.low;
    final currentColor = colors.warning;
    final unitSuffix = unit.isEmpty ? '' : ' $unit';

    final maxValue = groups
        .expand((group) => [group.previousValue, group.currentValue])
        .reduce(math.max);
    final maxY = maxValue <= 0 ? 1.0 : maxValue * 1.15;
    final interval = _niceInterval(maxY);

    final axisStyle = TextStyle(
      color: colors.textSecondary,
      fontSize: context.fontsSize.details - 1,
    );

    return Semantics(
      label:
          'Gráfica de barras. ${groups.map((g) => '${g.label}: $previousLabel ${g.previousValue.toStringAsFixed(decimals)}$unitSuffix, $currentLabel ${g.currentValue.toStringAsFixed(decimals)}$unitSuffix').join('. ')}',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ChartLegend(
            items: [
              (color: previousColor, label: previousLabel),
              (color: currentColor, label: currentLabel),
            ],
          ),
          SizedBox(height: spacing.md),
          SizedBox(
            height: height,
            child: BarChart(
              BarChartData(
                minY: 0,
                maxY: maxY,
                alignment: BarChartAlignment.spaceAround,
                borderData: FlBorderData(show: false),
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  horizontalInterval: interval,
                  getDrawingHorizontalLine: (_) => FlLine(
                    color: colors.textPrimary.withValues(alpha: 0.12),
                    strokeWidth: 1,
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 36,
                      interval: interval,
                      getTitlesWidget: (value, meta) {
                        if (value > maxY) return const SizedBox.shrink();
                        return SideTitleWidget(
                          meta: meta,
                          child: Text(
                            value.toStringAsFixed(interval < 1 ? 1 : 0),
                            style: axisStyle,
                          ),
                        );
                      },
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      interval: 1,
                      getTitlesWidget: (value, meta) {
                        final index = value.round();
                        if (index < 0 || index >= groups.length) {
                          return const SizedBox.shrink();
                        }
                        return SideTitleWidget(
                          meta: meta,
                          child: Text(groups[index].label, style: axisStyle),
                        );
                      },
                    ),
                  ),
                ),
                barTouchData: BarTouchData(
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => colors.surface,
                    tooltipBorder: BorderSide(color: colors.border),
                    fitInsideHorizontally: true,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      if (groupIndex < 0 || groupIndex >= groups.length) {
                        return null;
                      }
                      final seriesLabel = rodIndex == 0
                          ? previousLabel
                          : currentLabel;
                      return BarTooltipItem(
                        '${groups[groupIndex].label}\n'
                        '$seriesLabel: ${rod.toY.toStringAsFixed(decimals)}$unitSuffix',
                        TextStyle(
                          color: colors.textPrimary,
                          fontWeight: FontWeight.w600,
                          fontSize: context.fontsSize.details,
                        ),
                      );
                    },
                  ),
                ),
                barGroups: [
                  for (var i = 0; i < groups.length; i++)
                    BarChartGroupData(
                      x: i,
                      barsSpace: 4,
                      barRods: [
                        BarChartRodData(
                          toY: groups[i].previousValue,
                          width: 14,
                          color: previousColor,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        BarChartRodData(
                          toY: groups[i].currentValue,
                          width: 14,
                          color: currentColor,
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ],
                    ),
                ],
              ),
              duration: const Duration(milliseconds: 400),
              curve: Curves.easeInOutCubic,
            ),
          ),
        ],
      ),
    );
  }
}

/// Barras de variación porcentual: hacia arriba si el valor aumentó, hacia
/// abajo si disminuyó, con una línea en 0. Al usar porcentajes, métricas de
/// escalas muy distintas (altura, ICC, peso…) caben en la misma gráfica.
class PercentChangeBarChart extends StatelessWidget {
  const PercentChangeBarChart({
    super.key,
    required this.bars,
    this.height = 220,
  });

  final List<PercentChangeBar> bars;
  final double height;

  @override
  Widget build(BuildContext context) {
    if (bars.isEmpty) return const SizedBox.shrink();

    final colors = context.colors;
    final barColor = colors.low;

    final maxAbs = bars.map((bar) => bar.percentage.abs()).reduce(math.max);
    // Margen para que las barras más largas no toquen el borde.
    final limit = maxAbs < 1 ? 1.0 : maxAbs * 1.2;
    final interval = _niceInterval(limit * 2);

    final axisStyle = TextStyle(
      color: colors.textSecondary,
      fontSize: context.fontsSize.details - 1,
    );

    return Semantics(
      label:
          'Gráfica de variación porcentual. ${bars.map((b) => '${b.label}: ${b.percentage >= 0 ? 'aumento' : 'disminución'} de ${b.percentage.abs().toStringAsFixed(1)} por ciento').join('. ')}',
      excludeSemantics: true,
      child: SizedBox(
        height: height,
        child: BarChart(
          BarChartData(
            minY: -limit,
            maxY: limit,
            alignment: BarChartAlignment.spaceAround,
            borderData: FlBorderData(show: false),
            gridData: FlGridData(
              show: true,
              drawVerticalLine: false,
              horizontalInterval: interval,
              getDrawingHorizontalLine: (_) => FlLine(
                color: colors.textPrimary.withValues(alpha: 0.12),
                strokeWidth: 1,
              ),
            ),
            // Línea de referencia en 0 %: separa aumentos de disminuciones.
            extraLinesData: ExtraLinesData(
              horizontalLines: [
                HorizontalLine(
                  y: 0,
                  color: colors.textSecondary,
                  strokeWidth: 1.5,
                ),
              ],
            ),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              rightTitles: const AxisTitles(
                sideTitles: SideTitles(showTitles: false),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 40,
                  interval: interval,
                  getTitlesWidget: (value, meta) {
                    if (value > limit || value < -limit) {
                      return const SizedBox.shrink();
                    }
                    return SideTitleWidget(
                      meta: meta,
                      child: Text(
                        '${value.toStringAsFixed(interval < 1 ? 1 : 0)}%',
                        style: axisStyle,
                      ),
                    );
                  },
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 28,
                  interval: 1,
                  getTitlesWidget: (value, meta) {
                    final index = value.round();
                    if (index < 0 || index >= bars.length) {
                      return const SizedBox.shrink();
                    }
                    return SideTitleWidget(
                      meta: meta,
                      child: Text(bars[index].label, style: axisStyle),
                    );
                  },
                ),
              ),
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => colors.surface,
                tooltipBorder: BorderSide(color: colors.border),
                fitInsideHorizontally: true,
                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                  if (groupIndex < 0 || groupIndex >= bars.length) return null;
                  final percentage = bars[groupIndex].percentage;
                  final sign = percentage > 0 ? '+' : '';
                  return BarTooltipItem(
                    '${bars[groupIndex].label}\n'
                    '$sign${percentage.toStringAsFixed(1)}%',
                    TextStyle(
                      color: colors.textPrimary,
                      fontWeight: FontWeight.w600,
                      fontSize: context.fontsSize.details,
                    ),
                  );
                },
              ),
            ),
            barGroups: [
              for (var i = 0; i < bars.length; i++)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: bars[i].percentage,
                      width: 18,
                      color: barColor,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ],
                ),
            ],
          ),
          duration: const Duration(milliseconds: 400),
          curve: Curves.easeInOutCubic,
        ),
      ),
    );
  }
}

/// Leyenda de colores de una gráfica (punto + texto).
class ChartLegend extends StatelessWidget {
  const ChartLegend({super.key, required this.items});

  final List<({Color color, String label})> items;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;

    return Wrap(
      spacing: spacing.md,
      runSpacing: spacing.xs,
      children: [
        for (final item in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: item.color,
                  shape: BoxShape.circle,
                ),
              ),
              SizedBox(width: spacing.xs + 2),
              CustomTextWidget(
                label: item.label,
                fontSize: context.fontsSize.details,
                color: context.colors.textSecondary,
              ),
            ],
          ),
      ],
    );
  }
}

/// Intervalo "redondo" (1, 2, 5, 10, 20…) para que el eje tenga ~4-5 marcas.
double _niceInterval(double range) {
  if (range <= 0) return 1;
  final rough = range / 4;
  final magnitude = math
      .pow(10, (math.log(rough) / math.ln10).floor())
      .toDouble();
  final residual = rough / magnitude;
  final niceResidual = residual <= 1
      ? 1
      : residual <= 2
      ? 2
      : residual <= 5
      ? 5
      : 10;
  return niceResidual * magnitude;
}
