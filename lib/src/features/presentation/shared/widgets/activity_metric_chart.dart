import 'package:flutter/material.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/fonts_size.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/graphs.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/info.dart';

// UC-203 · GRÁFICA CON SELECTOR DE DATO (archivo nuevo)
//
// Paso 6 del flujo: "El usuario puede elegir qué dato específico observar en
// la gráfica". Reemplaza las 4 gráficas apiladas de las pantallas de
// caminata, running y ciclismo por UNA gráfica + chips para cambiar el dato.
//
// Reutiliza CustomDataChart (no se modifica). Estilo tomado del mockup:
// chips tipo píldora (el seleccionado usa el color de acento `tertiary` con
// `textAlt` encima) y tarjetas de estadística sobre `surface`.

/// Un dato que se puede graficar (p. ej. ritmo, distancia, elevación).
class ActivityChartMetric {
  const ActivityChartMetric({
    required this.label,
    required this.unit,
    required this.icon,
    required this.values,
    required this.times,
    this.summaryValue,
    this.decimals = 1,
  });

  final String label;
  final String unit;
  final IconData icon;

  /// Una entrada por muestra; `null` si la muestra no trae ese dato.
  final List<double?> values;

  /// Tiempo de cada muestra (misma longitud que [values]).
  final List<Duration?> times;

  /// Valor que se resalta junto al título (p. ej. el ritmo promedio).
  final String? summaryValue;

  final int decimals;

  /// Solo muestras con dato (las que no lo traen no se grafican).
  List<({double value, Duration time})> get points {
    final result = <({double value, Duration time})>[];
    for (var i = 0; i < values.length; i++) {
      final value = values[i];
      if (value == null || !value.isFinite) continue;
      result.add((
        value: value,
        time: i < times.length ? (times[i] ?? Duration.zero) : Duration.zero,
      ));
    }
    return result;
  }

  /// Un dato es graficable si tiene muestras y no son todas 0 (un sensor que
  /// no registró nada devuelve 0, y una gráfica plana no informa).
  bool get hasData => points.any((point) => point.value != 0);
}

class ActivityMetricChart extends StatefulWidget {
  const ActivityMetricChart({super.key, required this.metrics});

  final List<ActivityChartMetric> metrics;

  @override
  State<ActivityMetricChart> createState() => _ActivityMetricChartState();
}

class _ActivityMetricChartState extends State<ActivityMetricChart> {
  /// Se guarda la etiqueta (no el índice) para conservar la selección al
  /// cambiar de registro aunque cambien los datos disponibles.
  String? _selectedLabel;

  @override
  Widget build(BuildContext context) {
    final spacing = context.spacing;
    final available = widget.metrics.where((m) => m.hasData).toList();

    if (available.isEmpty) {
      return Padding(
        padding: EdgeInsets.all(spacing.lg),
        child: CustomTextWidget(
          label: 'Esta actividad no tiene datos suficientes para graficar',
          fontSize: context.fontsSize.body,
          textAlign: TextAlign.center,
        ),
      );
    }

    final selected = available.firstWhere(
      (m) => m.label == _selectedLabel,
      orElse: () => available.first,
    );
    final points = selected.points;
    final values = points.map((p) => p.value).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Chips para elegir qué dato observar.
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final metric in available) ...[
                MetricChip(
                  label: metric.label,
                  icon: metric.icon,
                  selected: metric.label == selected.label,
                  onTap: () => setState(() => _selectedLabel = metric.label),
                ),
                SizedBox(width: spacing.sm),
              ],
            ],
          ),
        ),
        SizedBox(height: spacing.lg),

        // La llave por dato reinicia la animación al cambiar de gráfica.
        CustomDataChart(
          key: ValueKey(selected.label),
          grid: true,
          title: '${selected.label} (${selected.unit})',
          valueData: selected.summaryValue,
          values: values,
          times: points.map((p) => p.time).toList(),
        ),
        SizedBox(height: spacing.lg),

        // Mín / promedio / máx del dato elegido.
        Row(
          children: [
            Expanded(
              child: _StatBox(
                label: 'Mínimo',
                value: _format(
                  values.reduce((a, b) => a < b ? a : b),
                  selected,
                ),
              ),
            ),
            SizedBox(width: spacing.sm),
            Expanded(
              child: _StatBox(
                label: 'Promedio',
                value: _format(
                  values.reduce((a, b) => a + b) / values.length,
                  selected,
                ),
              ),
            ),
            SizedBox(width: spacing.sm),
            Expanded(
              child: _StatBox(
                label: 'Máximo',
                value: _format(
                  values.reduce((a, b) => a > b ? a : b),
                  selected,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: spacing.lg),
      ],
    );
  }

  String _format(double value, ActivityChartMetric metric) =>
      value.toStringAsFixed(metric.decimals);
}

// CAMBIO (UC-204): el chip es público para reutilizarlo en el historial
// completo; recibe la etiqueta y el icono en lugar del dato completo.
class MetricChip extends StatelessWidget {
  const MetricChip({
    super.key,
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
    this.dense = false,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  /// CAMBIO (tarjeta de progreso del grupo): píldora más chica. Sin él se ve
  /// como antes.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;
    final foreground = selected ? colors.textAlt : colors.textSecondary;

    return Semantics(
      button: true,
      selected: selected,
      label: 'Ver $label',
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(spacing.radiusLg * 2),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: EdgeInsets.symmetric(
              horizontal: dense ? spacing.sm + spacing.xxs : spacing.md,
              vertical: dense ? spacing.xs + spacing.xxs : spacing.sm,
            ),
            decoration: BoxDecoration(
              color: selected ? colors.tertiary : colors.surface,
              borderRadius: BorderRadius.circular(spacing.radiusLg * 2),
              border: Border.all(
                color: selected ? colors.tertiary : colors.border,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: context.iconSize.sm, color: foreground),
                SizedBox(width: spacing.xs + 2),
                Text(
                  label,
                  style: TextStyle(
                    color: foreground,
                    fontSize: dense
                        ? context.fontsSize.details
                        : context.fontsSize.caption,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  const _StatBox({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final spacing = context.spacing;

    return Container(
      padding: EdgeInsets.symmetric(
        vertical: spacing.md,
        horizontal: spacing.sm,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(spacing.radiusMd),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: CustomTextWidget(
              label: value,
              fontSize: context.fontsSize.title,
              fontWeight: FontWeight.w700,
              textAlign: TextAlign.center,
            ),
          ),
          SizedBox(height: spacing.xs),
          CustomTextWidget(
            label: label,
            fontSize: context.fontsSize.details,
            color: colors.textSecondary,
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
