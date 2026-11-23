import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics_comparison.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/shadows.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';

// UC-303 · TARJETAS DE COMPARACIÓN (archivo nuevo)
//
// Estilo alineado con MetricSummaryCard / AnthroValueIndicator (superficie,
// borde y sombra del tema). Solo usan colores del tema.
//
// Convención de color: el cambio se muestra con flecha + signo + texto, en un
// color NEUTRO. No se pinta verde/rojo porque saber si subir o bajar es
// "bueno" depende del sexo y de los rangos de evaluación (fuera de UC-303).

/// Texto de un valor con su unidad, p. ej. "70.5 kg".
String formatMetricValue(double value, int decimals, String unit) {
  final text = value.toStringAsFixed(decimals);
  return unit.isEmpty ? text : '$text $unit';
}

/// Cambio con signo explícito y menos tipográfico, p. ej. "+1.5 kg" / "−1.5 kg".
/// Si no hubo cambio devuelve el valor sin signo.
String formatSignedChange({
  required double change,
  required int decimals,
  String unit = '',
  required AnthroTrend trend,
}) {
  final magnitude = trend == AnthroTrend.unchanged ? 0.0 : change.abs();
  final sign = switch (trend) {
    AnthroTrend.increased => '+',
    AnthroTrend.decreased => '−',
    AnthroTrend.unchanged => '',
  };
  final text = '$sign${magnitude.toStringAsFixed(decimals)}';
  return unit.isEmpty ? text : '$text $unit';
}

IconData _trendIcon(AnthroTrend trend) => switch (trend) {
  AnthroTrend.increased => Icons.arrow_upward_rounded,
  AnthroTrend.decreased => Icons.arrow_downward_rounded,
  AnthroTrend.unchanged => Icons.drag_handle_rounded,
};

String _trendDescription(AnthroTrend trend) => switch (trend) {
  AnthroTrend.increased => 'Aumento',
  AnthroTrend.decreased => 'Disminución',
  AnthroTrend.unchanged => 'Sin cambio',
};

/// Insignia con la flecha y el porcentaje de aumento/disminución.
class TrendBadge extends StatelessWidget {
  const TrendBadge({
    super.key,
    required this.trend,
    required this.percentageChange,
  });

  final AnthroTrend trend;

  /// `null` cuando el porcentaje no está definido (valor anterior en 0).
  final double? percentageChange;

  String get _text {
    if (trend == AnthroTrend.unchanged) return '0%';
    final percentage = percentageChange;
    if (percentage == null) return 'N/D';
    final sign = trend == AnthroTrend.increased ? '+' : '−';
    return '$sign${percentage.abs().toStringAsFixed(1)}%';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final isUnchanged = trend == AnthroTrend.unchanged;
    final foreground = isUnchanged ? colors.textSecondary : colors.textPrimary;

    return Semantics(
      label: percentageChange == null || isUnchanged
          ? _trendDescription(trend)
          : '${_trendDescription(trend)} de '
                '${percentageChange!.abs().toStringAsFixed(1)} por ciento',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: spacing.sm + 2,
          vertical: spacing.xs + 1,
        ),
        decoration: BoxDecoration(
          color: foreground.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(spacing.radiusLg),
          border: Border.all(color: foreground.withValues(alpha: 0.25)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(_trendIcon(trend), size: context.iconSize.sm, color: foreground),
            SizedBox(width: spacing.xs),
            CustomTextWidget(
              label: _text,
              fontSize: context.fontsSize.caption,
              fontWeight: FontWeight.w700,
              color: foreground,
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta de una métrica: valor anterior, valor reciente, cambio absoluto
/// y porcentaje (en dos columnas, sin scroll horizontal).
class AnthroMetricComparisonCard extends StatelessWidget {
  const AnthroMetricComparisonCard({
    super.key,
    required this.metric,
    this.previousLabel = 'Anterior',
    this.currentLabel = 'Reciente',
  });

  final AnthroMetricComparison metric;
  final String previousLabel;
  final String currentLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final fonts = context.fontsSize;

    final changeText = formatSignedChange(
      change: metric.absoluteChange,
      decimals: metric.decimals,
      unit: metric.unit,
      trend: metric.trend,
    );

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(spacing.md),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(spacing.radiusMd),
        border: Border.all(color: colors.border),
        boxShadow: context.shadows.sm(),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: CustomTextWidget(
                  label: metric.title,
                  fontSize: fonts.body,
                  fontWeight: FontWeight.w700,
                ),
              ),
              SizedBox(width: spacing.sm),
              TrendBadge(
                trend: metric.trend,
                percentageChange: metric.percentageChange,
              ),
            ],
          ),
          SizedBox(height: spacing.md),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: _ValueColumn(
                  caption: previousLabel,
                  value: formatMetricValue(
                    metric.previousValue,
                    metric.decimals,
                    metric.unit,
                  ),
                  emphasized: false,
                ),
              ),
              Icon(
                Icons.arrow_forward_rounded,
                size: context.iconSize.md,
                color: colors.textSecondary,
              ),
              Expanded(
                child: _ValueColumn(
                  caption: currentLabel,
                  value: formatMetricValue(
                    metric.currentValue,
                    metric.decimals,
                    metric.unit,
                  ),
                  emphasized: true,
                ),
              ),
            ],
          ),
          SizedBox(height: spacing.sm),
          CustomTextWidget(
            labelPrefix: 'Cambio',
            prefixFontSize: fonts.caption,
            prefixFontWeight: FontWeight.w500,
            label: ' $changeText',
            fontSize: fonts.caption,
            fontWeight: FontWeight.w700,
          ),
        ],
      ),
    );
  }
}

class _ValueColumn extends StatelessWidget {
  const _ValueColumn({
    required this.caption,
    required this.value,
    required this.emphasized,
  });

  final String caption;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;

    return Column(
      children: [
        CustomTextWidget(
          label: caption,
          fontSize: context.fontsSize.details,
          color: colors.textSecondary,
          textAlign: TextAlign.center,
        ),
        SizedBox(height: context.spacing.xs),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: CustomTextWidget(
            label: value,
            fontSize: context.fontsSize.title,
            fontWeight: emphasized ? FontWeight.w700 : FontWeight.w500,
            color: emphasized ? colors.textPrimary : colors.textSecondary,
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}

/// Resumen: cuántas métricas aumentaron, disminuyeron o no cambiaron.
class TrendSummaryRow extends StatelessWidget {
  const TrendSummaryRow({
    super.key,
    required this.increased,
    required this.decreased,
    required this.unchanged,
  });

  final int increased;
  final int decreased;
  final int unchanged;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;

    return Row(
      children: [
        Expanded(
          child: _SummaryTile(
            trend: AnthroTrend.increased,
            count: increased,
            label: 'Aumentaron',
          ),
        ),
        SizedBox(width: spacing.sm),
        Expanded(
          child: _SummaryTile(
            trend: AnthroTrend.decreased,
            count: decreased,
            label: 'Disminuyeron',
          ),
        ),
        SizedBox(width: spacing.sm),
        Expanded(
          child: _SummaryTile(
            trend: AnthroTrend.unchanged,
            count: unchanged,
            label: 'Sin cambio',
          ),
        ),
      ],
    );
  }
}

class _SummaryTile extends StatelessWidget {
  const _SummaryTile({
    required this.trend,
    required this.count,
    required this.label,
  });

  final AnthroTrend trend;
  final int count;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    return Semantics(
      label: '$count $label',
      excludeSemantics: true,
      child: Container(
        padding: EdgeInsets.symmetric(
          vertical: spacing.md,
          horizontal: spacing.sm,
        ),
        decoration: BoxDecoration(
          color: colors.surface,
          borderRadius: BorderRadius.circular(spacing.radiusMd),
          border: Border.all(color: colors.border),
          boxShadow: context.shadows.sm(),
        ),
        child: Column(
          children: [
            Icon(
              _trendIcon(trend),
              size: context.iconSize.md,
              color: colors.textSecondary,
            ),
            SizedBox(height: spacing.xs),
            CustomTextWidget(
              label: '$count',
              fontSize: context.fontsSize.headline,
              fontWeight: FontWeight.w700,
              textAlign: TextAlign.center,
            ),
            SizedBox(height: spacing.xxs),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: CustomTextWidget(
                label: label,
                fontSize: context.fontsSize.details,
                color: colors.textSecondary,
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
