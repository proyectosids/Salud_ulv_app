// CAMBIO (indicadores): archivo nuevo. Indicador de un dato antropométrico con
// el mismo formato para todos: título, estado, valor, barra Bajo / Normal /
// Alto, límites, descripción corta y rango de referencia.

import 'package:flutter/material.dart';

import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/themes/themes.dart';
import 'package:salud_ulv_app/src/features/presentation/shared/widgets/value_range.dart';

/// Lo que cambia de un indicador a otro. [scale] son los extremos de la barra:
/// los mismos límites que se aceptan al capturar el dato.
typedef _Details = ({String description, ({num min, num max}) scale, int decimals});

// Las llaves son las de [AnthroMetrics].
final Map<String, _Details> _details = {
  'IMC': (
    description:
        'El IMC relaciona tu peso con tu altura para orientarte sobre si estás en un rango de peso saludable.',
    scale: basicAnthroRanges['IMC']!,
    decimals: 1,
  ),
  'Masa Músculo Esquelética': (
    description:
        'Es el peso de los músculos que mueven tu cuerpo. Influye en tu fuerza, tu equilibrio y la energía que gastas.',
    scale: advancedAnthroRanges['SMM']!,
    decimals: 1,
  ),
  'Masa grasa': (
    description:
        'Son los kilos de tu cuerpo que corresponden a grasa. Una parte es necesaria; el exceso aumenta riesgos para la salud.',
    scale: advancedAnthroRanges['MasaGrasa']!,
    decimals: 1,
  ),
  'Porcentaje grasa': (
    description:
        'Es la parte de tu peso total que es grasa. Ayuda a conocer tu composición corporal más allá de lo que pesas.',
    scale: advancedAnthroRanges['PorcentajeGrasa']!,
    decimals: 1,
  ),
  'ICC': (
    description:
        'Compara la medida de tu cintura con la de tu cadera. Orienta sobre la grasa abdominal y el riesgo cardiovascular.',
    scale: advancedAnthroRanges['ICC']!,
    decimals: 2,
  ),
};

class AnthroRangeIndicator extends StatelessWidget {
  const AnthroRangeIndicator({
    super.key,
    required this.metricKey,
    required this.value,
    required this.range,
  });

  /// Llave del dato en [AnthroMetrics].
  final String metricKey;
  final double value;

  /// Rango normal según el sexo.
  final ({num min, num max}) range;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final details = _details[metricKey]!;
    // El título y la unidad son iguales para hombres y mujeres.
    final metric = AnthroMetrics.men[metricKey]!;
    final unit = metric.unit.isEmpty
        ? ''
        : (metric.unit == '%' ? '%' : ' ${metric.unit}');

    final (status, color, icon) = switch (anthroLevel(value, range)) {
      AnthroLevel.low => ('Bajo', colors.low, Icons.arrow_downward),
      AnthroLevel.normal => ('En rango', colors.success, Icons.check),
      AnthroLevel.high => ('Alto', colors.warning, Icons.arrow_upward),
    };

    return ValueRangeIndicator(
      title: metric.title,
      value: value,
      min: details.scale.min.toDouble(),
      max: details.scale.max.toDouble(),
      decimals: details.decimals,
      showMinMax: true,
      statusLabel: status,
      statusColor: color,
      statusIcon: icon,
      segments: [
        RangeSegment(label: 'Bajo', color: colors.low, end: range.min.toDouble()),
        RangeSegment(label: 'Normal', color: colors.success, end: range.max.toDouble()),
        RangeSegment(label: 'Alto', color: colors.warning),
      ],
      description:
          '${details.description}\nRango de referencia: **${range.min} a ${range.max}$unit**.',
    );
  }
}
