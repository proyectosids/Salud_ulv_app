import 'package:salud_ulv_app/src/core/models/anthropometrics.dart';
import 'package:salud_ulv_app/src/core/models/anthropometrics_comparison.dart';

// UC-304 · MODELO DEL HISTORIAL COMPLETO (archivo nuevo)
//
// Solo datos y cálculos derivados, sin dependencias de Flutter. Reutiliza
// AnthroMetricComparison (UC-303) para el porcentaje de aumento o disminución.

/// Periodo que muestran las gráficas. No filtra el listado.
enum AnthroHistoryPeriod { month, year, all }

/// Un dato antropométrico que se puede graficar a través del tiempo.
class AnthroAttribute {
  const AnthroAttribute({
    required this.key,
    required this.title,
    required this.shortTitle,
    required this.unit,
    required this.isAdvanced,
    required this.valueOf,
    this.decimals = 1,
  });

  /// Misma convención de llaves que AnthroMetric y UC-303.
  final String key;
  final String title;
  final String shortTitle;
  final String unit;

  /// false: dato básico; true: dato avanzado.
  final bool isAdvanced;
  final int decimals;

  /// Valor del dato en un registro, o null si ese registro no lo tiene.
  final double? Function(Anthropometrics record) valueOf;
}

// Un 0 en los datos básicos significa "sin dato".
double? _positive(double? value) => (value ?? 0) > 0 ? value : null;

// Los avanzados solo cuentan en registros que los tienen (la masa grasa sí
// puede ser 0, por eso no se filtra por valor).
double? _advanced(Anthropometrics record, double? value) =>
    record.hasAdvancedData ? value : null;

double? _height(Anthropometrics r) => _positive(r.height);
double? _weight(Anthropometrics r) => _positive(r.weight);
double? _bmi(Anthropometrics r) => _positive(r.bmi);
double? _smm(Anthropometrics r) => _advanced(r, r.smm);
double? _fatMass(Anthropometrics r) => _advanced(r, r.fatMass);
double? _bodyFat(Anthropometrics r) => _advanced(r, r.bodyFatPercentage);
double? _whr(Anthropometrics r) => _advanced(r, r.whr);

/// Todos los datos de un registro, básicos primero, en el orden en que se
/// muestran.
const List<AnthroAttribute> anthroAttributes = [
  AnthroAttribute(
    key: 'Peso',
    title: 'Peso',
    shortTitle: 'Peso',
    unit: 'kg',
    isAdvanced: false,
    valueOf: _weight,
  ),
  AnthroAttribute(
    key: 'IMC',
    title: 'Índice de masa corporal',
    shortTitle: 'IMC',
    unit: 'kg/m²',
    isAdvanced: false,
    valueOf: _bmi,
  ),
  AnthroAttribute(
    key: 'Altura',
    title: 'Altura',
    shortTitle: 'Altura',
    unit: 'cm',
    isAdvanced: false,
    valueOf: _height,
  ),
  AnthroAttribute(
    key: 'Masa Músculo Esquelética',
    title: 'Masa músculo esquelética',
    shortTitle: 'Músculo',
    unit: 'kg',
    isAdvanced: true,
    valueOf: _smm,
  ),
  AnthroAttribute(
    key: 'Masa grasa',
    title: 'Masa grasa',
    shortTitle: 'Masa grasa',
    unit: 'kg',
    isAdvanced: true,
    valueOf: _fatMass,
  ),
  AnthroAttribute(
    key: 'Porcentaje grasa',
    title: 'Grasa corporal',
    shortTitle: '% grasa',
    unit: '%',
    isAdvanced: true,
    valueOf: _bodyFat,
  ),
  AnthroAttribute(
    key: 'ICC',
    title: 'Índice cintura-cadera',
    shortTitle: 'ICC',
    unit: '',
    isAdvanced: true,
    decimals: 2,
    valueOf: _whr,
  ),
];

typedef AnthroPoint = ({DateTime date, double value});

/// Evolución de un dato en el periodo.
class AnthroSeries {
  const AnthroSeries({required this.attribute, required this.points});

  final AnthroAttribute attribute;

  /// Del más antiguo al más reciente; nunca vacía.
  final List<AnthroPoint> points;

  List<double> get values => [for (final point in points) point.value];

  double get last => points.last.value;
  double get min => values.reduce((a, b) => a < b ? a : b);
  double get max => values.reduce((a, b) => a > b ? a : b);
  double get average => values.reduce((a, b) => a + b) / points.length;

  /// Cambio entre el primer y el último registro del periodo. null si solo hay
  /// un registro (no hay con qué comparar).
  AnthroMetricComparison? get change => points.length < 2
      ? null
      : AnthroMetricComparison(
          key: attribute.key,
          title: attribute.title,
          shortTitle: attribute.shortTitle,
          unit: attribute.unit,
          decimals: attribute.decimals,
          previousValue: points.first.value,
          currentValue: points.last.value,
        );
}

class AnthroHistory {
  const AnthroHistory({
    required this.period,
    required this.records,
    required this.periodRecordCount,
    required this.startDate,
    required this.endDate,
    required this.series,
  });

  final AnthroHistoryPeriod period;

  /// TODOS los registros válidos, del más reciente al más antiguo.
  final List<Anthropometrics> records;

  final int periodRecordCount;

  /// Primer y último día del periodo (ambos incluidos).
  final DateTime startDate;
  final DateTime endDate;

  /// Solo los datos con al menos un valor en el periodo.
  final List<AnthroSeries> series;
}
