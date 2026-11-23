import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';

// UC-303 · MODELO
// Resultado de comparar dos registros antropométricos.
//
// Archivo NUEVO: no se modificó anthropometrics.dart. Solo contiene datos y
// cálculos derivados (sin dependencias de Flutter), igual que el resto de
// los modelos de dominio.

/// Dirección del cambio de una métrica entre los dos registros.
///
/// Es neutral a propósito: indica si el valor subió o bajó, no si eso es
/// "bueno" o "malo" para la salud (eso depende del sexo y de los rangos de
/// evaluación, y queda fuera del alcance de UC-303).
enum AnthroTrend { increased, decreased, unchanged }

/// Error de negocio de la comparación. Su [message] está pensado para
/// mostrarse tal cual al usuario.
class AnthroComparisonException implements Exception {
  const AnthroComparisonException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Comparación de UNA métrica (p. ej. peso) entre el registro anterior y el
/// más reciente.
class AnthroMetricComparison {
  const AnthroMetricComparison({
    required this.key,
    required this.title,
    required this.shortTitle,
    required this.unit,
    required this.previousValue,
    required this.currentValue,
    this.decimals = 1,
  });

  /// Llave interna de la métrica (misma convención que [AnthroMetric.key]).
  final String key;
  final String title;

  /// Nombre corto para ejes de gráficas.
  final String shortTitle;
  final String unit;

  /// Valor en el registro más antiguo.
  final double previousValue;

  /// Valor en el registro más reciente.
  final double currentValue;

  /// Decimales con los que se muestra la métrica. También define cuándo un
  /// cambio es tan pequeño que se considera "sin cambio".
  final int decimals;

  /// Diferencia absoluta: reciente − anterior.
  double get absoluteChange => currentValue - previousValue;

  AnthroTrend get trend {
    // Un cambio menor a media unidad del último decimal mostrado se vería
    // como "0.0" en pantalla, por eso se trata como sin cambio.
    final threshold = 0.5 * _pow10Negative(decimals);
    if (absoluteChange.abs() < threshold) return AnthroTrend.unchanged;
    return absoluteChange > 0 ? AnthroTrend.increased : AnthroTrend.decreased;
  }

  /// Porcentaje de aumento (+) o disminución (−) respecto al registro
  /// anterior. Es `null` cuando no está definido (valor anterior igual a 0).
  double? get percentageChange {
    if (trend == AnthroTrend.unchanged) return 0;
    if (previousValue == 0) return null;
    return absoluteChange / previousValue.abs() * 100;
  }

  static double _pow10Negative(int exponent) {
    var result = 1.0;
    for (var i = 0; i < exponent; i++) {
      result /= 10;
    }
    return result;
  }
}

/// Comparación completa entre dos registros.
///
/// [previous] siempre es el registro más antiguo y [current] el más reciente,
/// sin importar el orden en que el usuario los eligió; así, los cambios se
/// leen como evolución en el tiempo.
class AnthroComparison {
  const AnthroComparison({
    required this.previous,
    required this.current,
    required this.basicMetrics,
    this.advancedMetrics = const [],
  });

  final Anthropometrics previous;
  final Anthropometrics current;

  /// Altura, peso e IMC. Siempre presentes en un registro válido.
  final List<AnthroMetricComparison> basicMetrics;

  /// SMM, masa grasa, % de grasa e ICC. Solo vienen cuando AMBOS registros
  /// tienen datos avanzados; si no, la lista está vacía.
  final List<AnthroMetricComparison> advancedMetrics;

  bool get hasAdvancedMetrics => advancedMetrics.isNotEmpty;

  List<AnthroMetricComparison> get allMetrics => [
    ...basicMetrics,
    ...advancedMetrics,
  ];

  /// Días completos entre ambos registros.
  int get daysBetween =>
      current.registeredAt!.difference(previous.registeredAt!).inDays;

  /// Cuántas métricas tuvieron la tendencia indicada.
  int countByTrend(AnthroTrend trend) =>
      allMetrics.where((metric) => metric.trend == trend).length;
}
