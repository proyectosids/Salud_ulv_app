import 'package:salud_ulv_app/src/core/models/anthropometrics_comparison.dart';

// UC-303 · DTO
// Representación plana (serializable) del resultado de una comparación.
// Sigue el patrón de AnthropometricsDTO (fromDomain / toJson).
//
// Archivo NUEVO. Es de una sola vía a propósito: la comparación se calcula
// localmente a partir de dos registros ya guardados, por lo que no necesita
// reconstruirse desde JSON. Hoy ningún flujo lo consume; queda disponible
// para exportar o compartir el resultado.

class AnthroMetricComparisonDTO {
  final String key;
  final String unit;
  final double previousValue;
  final double currentValue;
  final double absoluteChange;
  final double? percentageChange;

  const AnthroMetricComparisonDTO({
    required this.key,
    required this.unit,
    required this.previousValue,
    required this.currentValue,
    required this.absoluteChange,
    required this.percentageChange,
  });

  factory AnthroMetricComparisonDTO.fromDomain(AnthroMetricComparison metric) =>
      AnthroMetricComparisonDTO(
        key: metric.key,
        unit: metric.unit,
        previousValue: metric.previousValue,
        currentValue: metric.currentValue,
        absoluteChange: metric.absoluteChange,
        percentageChange: metric.percentageChange,
      );

  Map<String, dynamic> toJson() => {
    'key': key,
    'unit': unit,
    'previousValue': previousValue,
    'currentValue': currentValue,
    'absoluteChange': absoluteChange,
    'percentageChange': percentageChange,
  };
}

class AnthroComparisonDTO {
  final String? previousAnthropometricID;
  final String? currentAnthropometricID;
  final DateTime? previousRegisteredAt;
  final DateTime? currentRegisteredAt;
  final int daysBetween;
  final List<AnthroMetricComparisonDTO> metrics;

  const AnthroComparisonDTO({
    required this.previousAnthropometricID,
    required this.currentAnthropometricID,
    required this.previousRegisteredAt,
    required this.currentRegisteredAt,
    required this.daysBetween,
    required this.metrics,
  });

  factory AnthroComparisonDTO.fromDomain(AnthroComparison comparison) =>
      AnthroComparisonDTO(
        previousAnthropometricID: comparison.previous.anthropometricID,
        currentAnthropometricID: comparison.current.anthropometricID,
        previousRegisteredAt: comparison.previous.registeredAt,
        currentRegisteredAt: comparison.current.registeredAt,
        daysBetween: comparison.daysBetween,
        metrics: comparison.allMetrics
            .map(AnthroMetricComparisonDTO.fromDomain)
            .toList(),
      );

  Map<String, dynamic> toJson() => {
    'previousAnthropometricID': previousAnthropometricID,
    'currentAnthropometricID': currentAnthropometricID,
    'previousRegisteredAt': previousRegisteredAt?.toUtc().toIso8601String(),
    'currentRegisteredAt': currentRegisteredAt?.toUtc().toIso8601String(),
    'daysBetween': daysBetween,
    'metrics': metrics.map((metric) => metric.toJson()).toList(),
  };
}
